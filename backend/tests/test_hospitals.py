"""Tests for KLENZ OpenStreetMap Healthcare Maps & Hospital Intelligence."""

import io
import json

from fastapi.testclient import TestClient

from app.main import app
from app.modules.hospitals.network_service import normalize_hospital_name
from app.modules.hospitals.osm_client import (
    classify_facility,
    haversine_km,
    parse_overpass_elements,
)

client = TestClient(app)


def _login(email: str, password: str) -> dict:
    r = client.post("/api/v1/auth/login", json={"email": email, "password": password})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def test_osm_config_no_api_key_required():
    r = client.get("/api/v1/hospitals/config")
    assert r.status_code == 200
    data = r.json()
    assert "openstreetmap.org" in data["tile_url"]
    assert "OpenStreetMap" in data["attribution"]


def test_haversine_and_classification():
    # Islamabad Zero Point to F-8 approx ~3.5-4.5 km
    dist = haversine_km(33.6938, 73.0652, 33.7104, 73.0389)
    assert 2.5 < dist < 5.0

    assert classify_facility({"amenity": "hospital"}) == "hospital"
    assert classify_facility({"healthcare": "centre"}) == "medical_centre"
    assert classify_facility({"amenity": "clinic"}) == "clinic"
    assert classify_facility({"amenity": "doctors"}) == "doctor"


def test_overpass_parsing_dedup_sort_and_safe_nulls():
    raw = [
        {
            "type": "node",
            "id": 1,
            "lat": 33.7100,
            "lon": 73.0500,
            "tags": {"name": "Far Hospital", "amenity": "hospital"},
        },
        {
            "type": "node",
            "id": 2,
            "lat": 33.6950,
            "lon": 73.0650,
            "tags": {"name": "Near Clinic", "amenity": "clinic", "phone": "+92-51-111"},
        },
        # Duplicate of Near Clinic
        {
            "type": "way",
            "id": 3,
            "center": {"lat": 33.6951, "lon": 73.0651},
            "tags": {"name": "Near Clinic", "healthcare": "clinic"},
        },
    ]
    parsed = parse_overpass_elements(raw, origin_lat=33.6938, origin_lon=73.0652)
    assert len(parsed) == 2
    assert parsed[0]["name"] == "Near Clinic"
    assert parsed[0]["phone"] == "+92-51-111"
    # Optional fields on Far Hospital must stay None (never invented)
    assert parsed[1]["phone"] is None
    assert parsed[1]["opening_hours"] is None
    assert parsed[1]["emergency"] is None
    assert parsed[1]["insurance_network_status"] == "unverified"


def test_network_hospital_import_rbac_and_matching():
    # Ensure non-admin gets 403
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Regular User",
            "email": "net_user@klenz.health",
            "password": "Password1",
            "confirm_password": "Password1",
            "terms_accepted": True,
        },
    )
    user_hdr = (
        {"Authorization": f"Bearer {reg.json()['access_token']}"}
        if reg.status_code == 201
        else _login("net_user@klenz.health", "Password1")
    )

    sample_json = json.dumps(
        [
            {
                "hospital_name": "Shifa International Hospital",
                "city": "Islamabad",
                "latitude": 33.6754,
                "longitude": 73.0655,
                "insurer_name": "Jubilee Life Insurance",
                "insurance_product": "Gold",
                "network_status": "cashless",
                "source_url": "https://www.jubileelife.com",
                "verification_status": "verified",
            }
        ]
    ).encode("utf-8")

    # Non-admin blocked
    blocked = client.post(
        "/api/v1/admin/network-hospitals/import",
        headers=user_hdr,
        files={"file": ("network.json", io.BytesIO(sample_json), "application/json")},
    )
    assert blocked.status_code == 403

    # Admin succeeds
    admin_hdr = _login("admin@klenz.health", "Admin1234")
    ok = client.post(
        "/api/v1/admin/network-hospitals/import",
        headers=admin_hdr,
        files={"file": ("network.json", io.BytesIO(sample_json), "application/json")},
    )
    assert ok.status_code == 200, ok.text
    assert ok.json()["imported_count"] == 1

    # Query Jubilee -> finds verified record
    jub = client.get("/api/v1/insurance/network-hospitals?insurer=Jubilee")
    assert jub.status_code == 200
    assert jub.json()["has_verified_network_data"] is True
    assert jub.json()["count"] >= 1

    # Query Adamjee (none imported) -> honest empty message
    adm = client.get("/api/v1/insurance/network-hospitals?insurer=Adamjee")
    assert adm.status_code == 200
    assert adm.json()["has_verified_network_data"] is False
    assert "don't currently have verified" in adm.json()["message"].lower()

    # Normalization check
    assert normalize_hospital_name("Shifa International Hospital") == normalize_hospital_name("Shifa Hospital")
