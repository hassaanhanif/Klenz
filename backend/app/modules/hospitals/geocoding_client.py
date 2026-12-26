"""Nominatim Geocoding & Reverse-Geocoding Client with TTL Cache."""

from __future__ import annotations

import time
from typing import Any, Dict, List, Optional, Tuple

import httpx

from ...config import settings

_FWD_CACHE: Dict[str, Tuple[float, List[Dict[str, Any]]]] = {}
_REV_CACHE: Dict[str, Tuple[float, Dict[str, Any]]] = {}
_TTL = 600  # 10 minutes


async def geocode_search(query: str, limit: int = 6) -> List[Dict[str, Any]]:
    q = query.strip()
    if not q:
        return []
    key = f"{q.lower()}:{limit}"
    now = time.time()
    if key in _FWD_CACHE and now - _FWD_CACHE[key][0] < _TTL:
        return _FWD_CACHE[key][1]

    params = {
        "q": q,
        "format": "jsonv2",
        "addressdetails": 1,
        "limit": limit,
        "countrycodes": "pk",
    }
    async with httpx.AsyncClient(timeout=12.0) as client:
        resp = await client.get(
            f"{settings.nominatim_url.rstrip('/')}/search",
            params=params,
            headers={"User-Agent": settings.osm_user_agent},
        )
        resp.raise_for_status()
        data = resp.json()

    # Fallback globally if nothing matched inside PK
    if not data:
        params.pop("countrycodes", None)
        async with httpx.AsyncClient(timeout=12.0) as client:
            resp = await client.get(
                f"{settings.nominatim_url.rstrip('/')}/search",
                params=params,
                headers={"User-Agent": settings.osm_user_agent},
            )
            resp.raise_for_status()
            data = resp.json()

    results = [
        {
            "display_name": str(item.get("display_name", "")),
            "latitude": float(item["lat"]),
            "longitude": float(item["lon"]),
            "city": str(
                (item.get("address") or {}).get("city")
                or (item.get("address") or {}).get("town")
                or (item.get("address") or {}).get("state")
                or ""
            ),
            "type": str(item.get("type", "")),
        }
        for item in data
        if "lat" in item and "lon" in item
    ]
    _FWD_CACHE[key] = (now, results)
    return results


async def reverse_geocode(latitude: float, longitude: float) -> Optional[Dict[str, Any]]:
    key = f"{round(latitude, 3)}:{round(longitude, 3)}"
    now = time.time()
    if key in _REV_CACHE and now - _REV_CACHE[key][0] < _TTL:
        return _REV_CACHE[key][1]

    async with httpx.AsyncClient(timeout=12.0) as client:
        resp = await client.get(
            f"{settings.nominatim_url.rstrip('/')}/reverse",
            params={"lat": latitude, "lon": longitude, "format": "jsonv2"},
            headers={"User-Agent": settings.osm_user_agent},
        )
        resp.raise_for_status()
        data = resp.json()

    addr = data.get("address") or {}
    res = {
        "display_name": str(data.get("display_name", "")),
        "city": str(addr.get("city") or addr.get("town") or addr.get("county") or addr.get("state") or ""),
        "suburb": str(addr.get("suburb") or addr.get("neighbourhood") or ""),
    }
    _REV_CACHE[key] = (now, res)
    return res
