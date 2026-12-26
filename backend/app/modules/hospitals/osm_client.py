"""OpenStreetMap Overpass API client with TTL caching, classification & deduplication."""

from __future__ import annotations

import math
import time
from typing import Any, Dict, List, Optional, Tuple

import httpx

from ...config import settings

# Bounded in-memory cache (avoids hammering public Overpass API during map pans)
_CACHE: Dict[str, Tuple[float, List[Dict[str, Any]]]] = {}
_CACHE_TTL_SECONDS = 300  # 5 minutes
_MAX_CACHE_ENTRIES = 64


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    r = 6371.0
    p1 = math.radians(lat1)
    p2 = math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def classify_facility(tags: Dict[str, Any]) -> str:
    """Classify OSM healthcare facility tags accurately."""
    amenity = str(tags.get("amenity", "")).lower()
    healthcare = str(tags.get("healthcare", "")).lower()

    if amenity == "hospital" or healthcare == "hospital":
        return "hospital"
    if healthcare in {"centre", "center"}:
        return "medical_centre"
    if amenity == "clinic" or healthcare == "clinic":
        return "clinic"
    if amenity == "doctors" or healthcare == "doctor":
        return "doctor"
    return "clinic"


def _build_address(tags: Dict[str, Any]) -> str:
    parts = [
        tags.get("addr:housenumber"),
        tags.get("addr:street"),
        tags.get("addr:suburb") or tags.get("addr:neighbourhood"),
        tags.get("addr:city") or tags.get("addr:town"),
    ]
    cleaned = [str(p).strip() for p in parts if p and str(p).strip()]
    if cleaned:
        return ", ".join(cleaned)
    full = tags.get("addr:full")
    return str(full).strip() if full else ""


def parse_overpass_elements(
    elements: List[Dict[str, Any]],
    origin_lat: float,
    origin_lon: float,
    facility_filter: str = "all",
    limit: int = 80,
) -> List[Dict[str, Any]]:
    """Parse, deduplicate, classify, calculate distance & sort OSM elements."""
    results: List[Dict[str, Any]] = []
    seen_keys: set[Tuple[str, int, int]] = set()
    filt = facility_filter.lower().strip()

    for el in elements:
        tags = el.get("tags") or {}
        name = str(tags.get("name") or tags.get("name:en") or "").strip()
        if not name:
            continue

        lat = el.get("lat")
        lon = el.get("lon")
        if lat is None or lon is None:
            center = el.get("center") or {}
            lat = center.get("lat")
            lon = center.get("lon")
        if lat is None or lon is None:
            continue

        lat_f = float(lat)
        lon_f = float(lon)
        ftype = classify_facility(tags)

        if filt not in {"", "all", "network"}:
            if filt == "hospitals" and ftype != "hospital":
                continue
            if filt == "clinics" and ftype != "clinic":
                continue
            if filt == "medical_centres" and ftype != "medical_centre":
                continue
            if filt == "doctors" and ftype != "doctor":
                continue
            if filt in {"hospital", "clinic", "medical_centre", "doctor"} and ftype != filt:
                continue

        # Deduplicate facilities with same normalized name within ~100m grid
        dedup_key = (" ".join(name.lower().split()), round(lat_f * 1000), round(lon_f * 1000))
        if dedup_key in seen_keys:
            continue
        seen_keys.add(dedup_key)

        dist_km = round(haversine_km(origin_lat, origin_lon, lat_f, lon_f), 2)
        emergency_raw = str(tags.get("emergency", "")).lower().strip()
        emergency: Optional[bool] = (
            True if emergency_raw == "yes" else (False if emergency_raw == "no" else None)
        )

        phone = str(tags.get("phone") or tags.get("contact:phone") or "").strip() or None
        website = str(tags.get("website") or tags.get("contact:website") or "").strip() or None
        opening_hours = str(tags.get("opening_hours") or "").strip() or None
        city = str(tags.get("addr:city") or tags.get("addr:town") or "").strip() or None
        address = _build_address(tags) or None

        osm_type = str(el.get("type", "node"))
        osm_id = int(el.get("id", 0))

        results.append(
            {
                "id": f"osm_{osm_type}_{osm_id}",
                "osm_id": osm_id,
                "osm_type": osm_type,
                "name": name,
                "facility_type": ftype,
                "latitude": lat_f,
                "longitude": lon_f,
                "address": address,
                "city": city,
                "phone": phone,
                "website": website,
                "opening_hours": opening_hours,
                "emergency": emergency,
                "distance_km": dist_km,
                "insurance_network_status": "unverified",
                "verified_providers": [],
                "verification_sources": [],
                "data_source": "OpenStreetMap",
                "last_updated": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            }
        )

    results.sort(key=lambda h: h["distance_km"])
    return results[:limit]


async def _fallback_nominatim_hospitals(
    latitude: float,
    longitude: float,
    radius_km: float,
) -> List[Dict[str, Any]]:
    """Real OpenStreetMap Nominatim fallback when all Overpass mirrors are busy."""
    delta_lat = radius_km / 111.0
    delta_lon = radius_km / (111.0 * max(0.2, math.cos(math.radians(latitude))))
    viewbox = f"{longitude - delta_lon},{latitude + delta_lat},{longitude + delta_lon},{latitude - delta_lat}"

    elements: List[Dict[str, Any]] = []
    async with httpx.AsyncClient(timeout=12.0) as client:
        for term, amenity in [("hospital", "hospital"), ("clinic", "clinic")]:
            try:
                resp = await client.get(
                    f"{settings.nominatim_url.rstrip('/')}/search",
                    params={
                        "q": term,
                        "format": "jsonv2",
                        "addressdetails": 1,
                        "limit": 25,
                        "bounded": 1,
                        "viewbox": viewbox,
                    },
                    headers={"User-Agent": settings.osm_user_agent},
                )
                if resp.status_code != 200:
                    continue
                for item in resp.json():
                    name = item.get("name") or (item.get("display_name") or "").split(",")[0].strip()
                    if not name or "lat" not in item or "lon" not in item:
                        continue
                    addr = item.get("address") or {}
                    elements.append(
                        {
                            "type": str(item.get("osm_type", "node")),
                            "id": int(item.get("osm_id", 0)),
                            "lat": float(item["lat"]),
                            "lon": float(item["lon"]),
                            "tags": {
                                "name": name,
                                "amenity": amenity,
                                "addr:street": addr.get("road") or "",
                                "addr:suburb": addr.get("suburb") or addr.get("neighbourhood") or "",
                                "addr:city": addr.get("city") or addr.get("town") or "",
                            },
                        }
                    )
            except Exception:
                continue
    return elements


async def query_nearby_osm_facilities(
    latitude: float,
    longitude: float,
    radius_km: float = 5.0,
    facility_type: str = "all",
    limit: int = 80,
) -> List[Dict[str, Any]]:
    radius_km = max(0.5, min(50.0, radius_km))
    radius_m = int(radius_km * 1000)

    # Round coordinates to ~100m for cache sharing
    cache_key = f"{round(latitude, 3)}:{round(longitude, 3)}:{radius_m}"
    now = time.time()

    raw_elements: Optional[List[Dict[str, Any]]] = None
    if cache_key in _CACHE:
        ts, cached_els = _CACHE[cache_key]
        if now - ts < _CACHE_TTL_SECONDS:
            raw_elements = cached_els

    if raw_elements is None:
        overpass_query = f"""
[out:json][timeout:14];
(
  nwr["amenity"="hospital"](around:{radius_m},{latitude},{longitude});
  nwr["amenity"="clinic"](around:{radius_m},{latitude},{longitude});
  nwr["amenity"="doctors"](around:{radius_m},{latitude},{longitude});
  nwr["healthcare"="hospital"](around:{radius_m},{latitude},{longitude});
  nwr["healthcare"="clinic"](around:{radius_m},{latitude},{longitude});
  nwr["healthcare"="centre"](around:{radius_m},{latitude},{longitude});
  nwr["healthcare"="doctor"](around:{radius_m},{latitude},{longitude});
);
out center tags 120;
""".strip()

        mirrors = [
            "https://overpass.kumi.systems/api/interpreter",
            "https://lz4.overpass-api.de/api/interpreter",
            settings.overpass_url,
            "https://overpass.openstreetmap.ru/api/interpreter",
        ]
        # Deduplicate mirror list preserving order
        unique_mirrors: List[str] = []
        for m in mirrors:
            if m and m not in unique_mirrors:
                unique_mirrors.append(m)

        last_err: Optional[Exception] = None
        async with httpx.AsyncClient(timeout=8.0) as client:
            for endpoint in unique_mirrors:
                try:
                    resp = await client.post(
                        endpoint,
                        data={"data": overpass_query},
                        headers={"User-Agent": settings.osm_user_agent},
                    )
                    if resp.status_code == 200:
                        raw_elements = resp.json().get("elements", [])
                        break
                    last_err = RuntimeError(f"Mirror returned HTTP {resp.status_code}")
                except Exception as exc:
                    last_err = exc
                    continue

        # Real OpenStreetMap Nominatim fallback if all Overpass mirrors fail
        if raw_elements is None:
            nom_elements = await _fallback_nominatim_hospitals(latitude, longitude, radius_km)
            if nom_elements:
                raw_elements = nom_elements
            else:
                raise RuntimeError(
                    "OpenStreetMap hospital servers are temporarily busy. Please try again in a moment."
                ) from last_err

        if len(_CACHE) >= _MAX_CACHE_ENTRIES:
            oldest_key = min(_CACHE, key=lambda k: _CACHE[k][0])
            _CACHE.pop(oldest_key, None)
        _CACHE[cache_key] = (now, raw_elements)

    return parse_overpass_elements(
        raw_elements,
        origin_lat=latitude,
        origin_lon=longitude,
        facility_filter=facility_type,
        limit=limit,
    )
