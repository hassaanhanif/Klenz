"""Tests for KLENZ 5-free-scan quota and Safepay billing endpoints."""

import io
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


def _fresh_user(email: str) -> dict:
    r = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Quota Tester",
            "email": email,
            "password": "Password1",
            "confirm_password": "Password1",
            "terms_accepted": True,
        },
    )
    if r.status_code == 409:
        r = client.post("/api/v1/auth/login", json={"email": email, "password": "Password1"})
    assert r.status_code in (200, 201), r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def test_5_free_scans_quota_enforced():
    headers = _fresh_user("quota_test@klenz.health")
    st = client.get("/api/v1/billing/status", headers=headers).json()
    assert st["plan"] == "free"
    assert st["scans_limit"] == 5
    assert st["price_pkr"] == 200

    claim = client.post(
        "/api/v1/claims",
        headers=headers,
        json={
            "patient_name": "Quota Tester",
            "hospital_name": "Shifa Hospital",
            "claim_type": "hospital",
            "claimed_amount": 10000,
        },
    )
    assert claim.status_code == 201
    cid = claim.json()["id"]

    # First 5 uploads succeed
    for i in range(5):
        up = client.post(
            f"/api/v1/claims/{cid}/documents",
            headers=headers,
            files={"file": (f"doc_{i}.txt", io.BytesIO(b"Hospital Bill\nPatient: Quota Tester\nTotal: 5000"), "text/plain")},
            data={"category": "hospital_bill"},
        )
        assert up.status_code == 201, f"Upload {i+1} failed: {up.text}"

    # 6th upload MUST return 402 Payment Required
    blocked = client.post(
        f"/api/v1/claims/{cid}/documents",
        headers=headers,
        files={"file": ("doc_6.txt", io.BytesIO(b"Extra bill"), "text/plain")},
        data={"category": "hospital_bill"},
    )
    assert blocked.status_code == 402
    assert "200" in blocked.json()["detail"]

    # Without Safepay API keys configured, checkout must honestly return 503
    chk = client.post("/api/v1/billing/safepay/checkout", headers=headers)
    assert chk.status_code in (200, 503)

    # Cleanup
    client.delete(f"/api/v1/claims/{cid}", headers=headers)
