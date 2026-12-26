"""OSRM Public Driving Routing Client with TTL Cache."""

from __future__ import annotations

import time
from typing import Any, Dict, Tuple

import httpx

from ...config import settings

_ROUTE_CACHE: Dict[str, Tuple[float, Dict[str, Any]]] = {}
_TTL = 300  # 5 minutes


async def get_driving_route(
    origin_lat: float,
    origin_lon: float,
    dest_lat: float,
    dest_lon: float,
) -> Dict[str, Any]:
    key = f"{round(origin_lat, 4)},{round(origin_lon, 4)}->{round(dest_lat, 4)},{round(dest_lon, 4)}"
    now = time.time()
    if key in _ROUTE_CACHE and now - _ROUTE_CACHE[key][0] < _TTL:
        return _ROUTE_CACHE[key][1]

    url = (
        f"{settings.osrm_url.rstrip('/')}/route/v1/driving/"
        f"{origin_lon},{origin_lat};{dest_lon},{dest_lat}"
    )
    async with httpx.AsyncClient(timeout=15.0) as client:
        resp = await client.get(
            url,
            params={"overview": "full", "geometries": "geojson"},
            headers={"User-Agent": settings.osm_user_agent},
        )
        resp.raise_for_status()
        payload = resp.json()

    if payload.get("code") != "Ok" or not payload.get("routes"):
        raise ValueError("No driving route found between the selected points.")

    route = payload["routes"][0]
    coords_lon_lat = (route.get("geometry") or {}).get("coordinates") or []
    # Return as [lat, lon] pairs for flutter_map LatLng
    polyline = [[float(c[1]), float(c[0])] for c in coords_lon_lat if len(c) >= 2]

    result = {
        "distance_meters": float(route.get("distance", 0.0)),
        "distance_km": round(float(route.get("distance", 0.0)) / 1000.0, 2),
        "duration_seconds": float(route.get("duration", 0.0)),
        "duration_minutes": max(1, round(float(route.get("duration", 0.0)) / 60.0)),
        "polyline": polyline,
        "provider": "OSRM",
        "attribution": "© OpenStreetMap contributors / OSRM",
    }
    _ROUTE_CACHE[key] = (now, result)
    return result
