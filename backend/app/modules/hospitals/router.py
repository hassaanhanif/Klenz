from typing import Optional

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile
from sqlalchemy.orm import Session

from ...config import settings
from ...database import get_db
from ...models.db_models import InsuranceNetworkHospital, User
from ...routers.admin import require_admin
from .geocoding_client import geocode_search, reverse_geocode
from .network_service import (
    enrich_with_network_status,
    import_network_records,
    parse_csv_bytes,
    parse_json_bytes,
)
from .osm_client import query_nearby_osm_facilities
from .routing_client import get_driving_route

router = APIRouter(tags=["Hospital Intelligence (OpenStreetMap)"])


@router.get("/hospitals/config")
def hospitals_provider_config():
    """Return configurable OpenStreetMap provider URLs (no API keys required)."""
    return {
        "tile_url": settings.osm_tile_url,
        "attribution": "© OpenStreetMap contributors",
        "overpass_configured": bool(settings.overpass_url),
        "nominatim_configured": bool(settings.nominatim_url),
        "osrm_configured": bool(settings.osrm_url),
    }


@router.get("/hospitals/nearby")
async def nearby_hospitals(
    latitude: float = Query(..., ge=-90, le=90),
    longitude: float = Query(..., ge=-180, le=180),
    radius: float = Query(default=5.0, ge=0.5, le=50.0),
    facility_type: str = Query(default="all"),
    insurer: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
):
    try:
        items = await query_nearby_osm_facilities(
            latitude=latitude,
            longitude=longitude,
            radius_km=radius,
            facility_type=facility_type,
        )
    except Exception as exc:
        raise HTTPException(
            status_code=503,
            detail=f"OpenStreetMap Overpass API is temporarily unavailable: {exc}",
        )

    enriched, network_meta = enrich_with_network_status(items, db, insurer_filter=insurer)

    if facility_type.lower() == "network":
        enriched = [h for h in enriched if h["insurance_network_status"] == "verified"]

    return {
        "count": len(enriched),
        "origin": {"latitude": latitude, "longitude": longitude},
        "radius_km": radius,
        "network_meta": network_meta,
        "attribution": "© OpenStreetMap contributors",
        "hospitals": enriched,
    }


@router.get("/hospitals/search")
async def search_hospitals(
    query: str = Query(..., min_length=2),
    city: Optional[str] = Query(default=None),
    insurer: Optional[str] = Query(default=None),
    radius: float = Query(default=10.0, ge=0.5, le=50.0),
    db: Session = Depends(get_db),
):
    full_query = f"{query.strip()} {city.strip()}".strip() if city else query.strip()
    try:
        places = await geocode_search(full_query, limit=5)
    except Exception as exc:
        raise HTTPException(
            status_code=503,
            detail=f"Nominatim geocoding service unavailable: {exc}",
        )

    if not places:
        return {
            "count": 0,
            "query": query,
            "places": [],
            "hospitals": [],
            "network_meta": {
                "has_verified_network_data": False,
                "message": "No matching locations found.",
            },
        }

    top = places[0]
    try:
        items = await query_nearby_osm_facilities(
            latitude=top["latitude"],
            longitude=top["longitude"],
            radius_km=radius,
            facility_type="all",
        )
    except Exception as exc:
        raise HTTPException(
            status_code=503,
            detail=f"OpenStreetMap Overpass API unavailable: {exc}",
        )

    enriched, network_meta = enrich_with_network_status(items, db, insurer_filter=insurer)
    # Prioritize name matches for the user's query
    q_low = query.strip().lower()
    enriched.sort(
        key=lambda h: (0 if q_low in h["name"].lower() else 1, h["distance_km"])
    )

    return {
        "count": len(enriched),
        "query": query,
        "origin": {"latitude": top["latitude"], "longitude": top["longitude"], "label": top["display_name"]},
        "places": places,
        "network_meta": network_meta,
        "attribution": "© OpenStreetMap contributors",
        "hospitals": enriched,
    }


@router.get("/hospitals/reverse-geocode")
async def reverse_geocode_endpoint(
    latitude: float = Query(..., ge=-90, le=90),
    longitude: float = Query(..., ge=-180, le=180),
):
    try:
        res = await reverse_geocode(latitude, longitude)
        return res or {"display_name": "", "city": "", "suburb": ""}
    except Exception as exc:
        raise HTTPException(
            status_code=503,
            detail=f"Nominatim reverse geocoding unavailable: {exc}",
        )


@router.get("/hospitals/directions")
async def hospital_directions(
    origin_latitude: float = Query(..., ge=-90, le=90),
    origin_longitude: float = Query(..., ge=-180, le=180),
    dest_latitude: float = Query(..., ge=-90, le=90),
    dest_longitude: float = Query(..., ge=-180, le=180),
):
    try:
        return await get_driving_route(
            origin_lat=origin_latitude,
            origin_lon=origin_longitude,
            dest_lat=dest_latitude,
            dest_lon=dest_longitude,
        )
    except ValueError as exc:
        raise HTTPException(status_code=404, detail=str(exc))
    except Exception as exc:
        raise HTTPException(
            status_code=503,
            detail=f"OSRM routing service unavailable: {exc}",
        )


@router.get("/insurance/network-hospitals")
def list_network_hospitals(
    insurer: Optional[str] = Query(default=None),
    city: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
):
    q = db.query(InsuranceNetworkHospital)
    if insurer and insurer.lower() not in {"all", "all providers"}:
        q = q.filter(InsuranceNetworkHospital.insurer_name.ilike(f"%{insurer.strip()}%"))
    if city:
        q = q.filter(InsuranceNetworkHospital.city.ilike(f"%{city.strip()}%"))
    rows = q.order_by(InsuranceNetworkHospital.hospital_name.asc()).all()
    return {
        "count": len(rows),
        "has_verified_network_data": len(rows) > 0,
        "message": (
            ""
            if rows
            else "We don't currently have verified network hospital data for this provider."
        ),
        "hospitals": [
            {
                "id": r.id,
                "hospital_name": r.hospital_name,
                "address": r.address,
                "city": r.city,
                "latitude": r.latitude,
                "longitude": r.longitude,
                "insurer_name": r.insurer_name,
                "insurance_product": r.insurance_product,
                "network_status": r.network_status,
                "source_url": r.source_url,
                "verification_status": r.verification_status,
                "verified_at": r.verified_at.isoformat() if r.verified_at else "",
            }
            for r in rows
        ],
    }


@router.post("/admin/network-hospitals/import")
async def admin_import_network_hospitals(
    file: UploadFile = File(...),
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    """Admin-only import of verified insurer network hospital lists (CSV or JSON)."""
    raw = await file.read()
    name = (file.filename or "").lower()
    try:
        if name.endswith(".csv"):
            records = parse_csv_bytes(raw)
        elif name.endswith(".json"):
            records = parse_json_bytes(raw)
        else:
            raise HTTPException(
                status_code=400,
                detail="Only .csv or .json network hospital files are supported.",
            )
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=400, detail=f"Invalid import file: {exc}")

    imported = import_network_records(db, records)
    return {
        "ok": True,
        "imported_count": imported,
        "message": f"Imported {imported} verified network hospital record(s).",
    }
