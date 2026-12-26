"""Verified Insurance Network Hospital Matching & Import Service.

STRICT VERIFICATION RULE:
A hospital from OpenStreetMap is ONLY marked as "verified" when a verified
record exists in `insurance_network_hospitals` for the SAME insurer AND matches
both normalized hospital name AND geographic proximity (<= 0.35 km) — or exact
normalized name + exact city when coordinates are absent.
Approximate matches are NEVER labelled as verified.
"""

from __future__ import annotations

import csv
import io
import json
import re
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from sqlalchemy.orm import Session

from ...models.db_models import InsuranceNetworkHospital
from .osm_client import haversine_km


def normalize_hospital_name(name: str) -> str:
    s = name.lower().strip()
    s = re.sub(r"[^a-z0-9\s]", " ", s)
    s = re.sub(r"\b(the|hospital|medical|centre|center|international|intl|clinic|pvt|ltd)\b", " ", s)
    s = " ".join(s.split())
    return s or " ".join(re.sub(r"[^a-z0-9\s]", " ", name.lower()).split())


def enrich_with_network_status(
    hospitals: List[Dict[str, Any]],
    db: Session,
    insurer_filter: Optional[str] = None,
) -> tuple[List[Dict[str, Any]], Dict[str, Any]]:
    """Attach verified insurer network affiliations without ever inventing matches."""
    q = db.query(InsuranceNetworkHospital).filter(
        InsuranceNetworkHospital.verification_status == "verified"
    )
    ins_clean = (insurer_filter or "").strip()
    if ins_clean and ins_clean.lower() not in {"all", "all providers"}:
        q = q.filter(InsuranceNetworkHospital.insurer_name.ilike(f"%{ins_clean}%"))

    verified_rows = q.all()
    meta = {
        "has_verified_network_data": len(verified_rows) > 0,
        "verified_records_checked": len(verified_rows),
        "insurer_filter": ins_clean or "All Providers",
        "message": (
            ""
            if verified_rows or not ins_clean or ins_clean.lower() in {"all", "all providers"}
            else f"We don't currently have verified network hospital data for {ins_clean}."
        ),
    }

    if not verified_rows:
        return hospitals, meta

    by_norm: Dict[str, List[InsuranceNetworkHospital]] = {}
    for row in verified_rows:
        by_norm.setdefault(row.normalized_hospital_name, []).append(row)

    for h in hospitals:
        norm = normalize_hospital_name(h["name"])
        candidates = by_norm.get(norm, [])
        matched_providers: List[str] = []
        sources: List[Dict[str, Any]] = []

        for row in candidates:
            # Verify geographic proximity when coordinates are available
            if row.latitude is not None and row.longitude is not None:
                dist = haversine_km(h["latitude"], h["longitude"], row.latitude, row.longitude)
                if dist > 0.35:
                    continue
            elif row.city and h.get("city"):
                if row.city.strip().lower() != str(h["city"]).strip().lower():
                    continue
            else:
                # Uncertain match (no coords & no city confirmation) -> keep unverified!
                continue

            if row.insurer_name not in matched_providers:
                matched_providers.append(row.insurer_name)
                sources.append(
                    {
                        "insurer": row.insurer_name,
                        "product": row.insurance_product,
                        "network_status": row.network_status,
                        "source_url": row.source_url,
                        "verified_at": row.verified_at.isoformat() if row.verified_at else "",
                    }
                )

        if matched_providers:
            h["insurance_network_status"] = "verified"
            h["verified_providers"] = matched_providers
            h["verification_sources"] = sources

    return hospitals, meta


def import_network_records(
    db: Session,
    records: List[Dict[str, Any]],
) -> int:
    """Import verified insurer network hospital records."""
    count = 0
    now = datetime.now(timezone.utc)
    for r in records:
        name = str(r.get("hospital_name") or "").strip()
        insurer = str(r.get("insurer_name") or "").strip()
        if not name or not insurer:
            continue

        norm = normalize_hospital_name(name)
        lat = float(r["latitude"]) if r.get("latitude") not in (None, "") else None
        lon = float(r["longitude"]) if r.get("longitude") not in (None, "") else None

        existing = (
            db.query(InsuranceNetworkHospital)
            .filter(
                InsuranceNetworkHospital.normalized_hospital_name == norm,
                InsuranceNetworkHospital.insurer_name == insurer,
                InsuranceNetworkHospital.city == str(r.get("city") or "").strip(),
            )
            .first()
        )
        if existing:
            existing.address = str(r.get("address") or existing.address).strip()
            existing.latitude = lat if lat is not None else existing.latitude
            existing.longitude = lon if lon is not None else existing.longitude
            existing.insurance_product = str(r.get("insurance_product") or existing.insurance_product).strip()
            existing.network_status = str(r.get("network_status") or existing.network_status).strip()
            existing.source_url = str(r.get("source_url") or existing.source_url).strip()
            existing.verification_status = str(r.get("verification_status") or "verified").strip()
            existing.last_checked_at = now
        else:
            db.add(
                InsuranceNetworkHospital(
                    hospital_name=name,
                    normalized_hospital_name=norm,
                    address=str(r.get("address") or "").strip(),
                    city=str(r.get("city") or "").strip(),
                    latitude=lat,
                    longitude=lon,
                    insurer_name=insurer,
                    insurance_product=str(r.get("insurance_product") or "").strip(),
                    network_status=str(r.get("network_status") or "in_network").strip(),
                    source_url=str(r.get("source_url") or "").strip(),
                    verification_status=str(r.get("verification_status") or "verified").strip(),
                    verified_at=now,
                    last_checked_at=now,
                )
            )
        count += 1
    db.commit()
    return count


def parse_csv_bytes(raw: bytes) -> List[Dict[str, Any]]:
    text = raw.decode("utf-8", errors="replace")
    reader = csv.DictReader(io.StringIO(text))
    return [dict(row) for row in reader]


def parse_json_bytes(raw: bytes) -> List[Dict[str, Any]]:
    data = json.loads(raw.decode("utf-8", errors="replace"))
    if isinstance(data, list):
        return data
    if isinstance(data, dict) and isinstance(data.get("hospitals"), list):
        return data["hospitals"]
    raise ValueError("JSON must be a list of hospital objects or {\"hospitals\": [...]}.")
