"""KLENZ End-to-End 10-Scenario Verification Test Suite."""

import io
import json
from pathlib import Path

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)
SAMPLES = Path(__file__).resolve().parent.parent / "sample_docs"


def _reg_or_login(email: str, name: str = "Hassaan Hanif", password: str = "StrongPass1") -> tuple[dict, dict]:
    reg = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": name,
            "email": email,
            "password": password,
            "confirm_password": password,
            "phone": "03001234567",
            "policy_holder_id": "JLI-2026-1001",
            "insurance_provider": "Jubilee Life Insurance",
            "terms_accepted": True,
        },
    )
    if reg.status_code == 409:
        login = client.post("/api/v1/auth/login", json={"email": email, "password": password})
        assert login.status_code == 200, login.text
        data = login.json()
    else:
        assert reg.status_code == 201, reg.text
        data = reg.json()
    return {"Authorization": f"Bearer {data['access_token']}"}, data


def _create_claim(headers: dict, insurer: str = "Jubilee Life Insurance", product_id=None, product_name="", amount: float = 42000) -> str:
    resp = client.post(
        "/api/v1/claims",
        headers=headers,
        json={
            "patient_name": "Hassaan Hanif",
            "hospital_name": "City General Hospital",
            "claim_type": "hospital",
            "insurance_provider": insurer,
            "policy_product_id": product_id,
            "policy_product_name": product_name,
            "claimed_amount": amount,
        },
    )
    assert resp.status_code == 201, resp.text
    return resp.json()["id"]


def test_pakistan_policy_kb_seeded():
    provs = client.get("/api/v1/policies/providers")
    assert provs.status_code == 200
    names = {p["name"] for p in provs.json()}
    assert "Jubilee Life Insurance" in names
    assert "Jubilee General Insurance" in names
    assert "EFU Life Assurance" in names
    assert "State Life Insurance Corporation of Pakistan" in names


def test_1_no_documents_blocks_audit():
    headers, _ = _reg_or_login("t1_empty@klenz.health")
    cid = _create_claim(headers)
    readiness = client.get(f"/api/v1/claims/{cid}/audit-readiness", headers=headers)
    assert readiness.status_code == 200
    assert readiness.json()["ready"] is False

    # Audit MUST be blocked with HTTP 422
    audit = client.post(f"/api/v1/claims/{cid}/audits", headers=headers)
    assert audit.status_code == 422
    assert "not ready for auditing" in audit.json()["detail"].lower()
    client.delete(f"/api/v1/claims/{cid}", headers=headers)


def test_2_medical_docs_no_policy_marks_unverified():
    headers, _ = _reg_or_login("t2_nopol@klenz.health")
    cid = _create_claim(headers)
    bill = (SAMPLES / "sample_hospital_bill_with_issues.txt").read_bytes()
    client.post(
        f"/api/v1/claims/{cid}/documents",
        headers=headers,
        files={"file": ("bill.txt", io.BytesIO(bill), "text/plain")},
        data={"category": "hospital_bill"},
    )
    audit = client.post(f"/api/v1/claims/{cid}/audits", headers=headers)
    assert audit.status_code == 201, audit.text
    res = audit.json()["result"]
    assert res["policy_verification_status"] == "unverified_policy_missing"
    assert any("unverified" in x.lower() for x in res["limitations"])
    client.delete(f"/api/v1/claims/{cid}", headers=headers)


def test_3_4_5_6_7_complete_jubilee_policy_audit_and_exports():
    headers, _ = _reg_or_login("t3_jubilee@klenz.health")
    prods = client.get("/api/v1/policies/products?provider_name=Jubilee").json()
    assert len(prods) >= 1
    jubilee_gold = next(p for p in prods if "Gold" in p["name"])

    cid = _create_claim(
        headers,
        insurer="Jubilee Life Insurance",
        product_id=jubilee_gold["id"],
        product_name=jubilee_gold["name"],
    )
    bill = (SAMPLES / "sample_hospital_bill_with_issues.txt").read_bytes()
    client.post(
        f"/api/v1/claims/{cid}/documents",
        headers=headers,
        files={"file": ("bill.txt", io.BytesIO(bill), "text/plain")},
        data={"category": "hospital_bill"},
    )
    audit = client.post(f"/api/v1/claims/{cid}/audits", headers=headers)
    assert audit.status_code == 201, audit.text
    res = audit.json()["result"]
    cats = {f["category"] for f in res["critical_issues"] + res["warnings"]}

    # Jubilee KB baseline matched & JLI clauses retrieved
    assert res["policy_verification_status"] == "verified_kb_baseline"
    assert any("JLI-" in c["clause_id"] for c in res["retrieved_policy_clauses"])
    # Scenarios 5, 6, 7 + Duplicate + Exclusion
    assert "room_rent_violation" in cats
    assert "missing_document" in cats
    assert "invoice_math" in cats
    assert "duplicate_billing" in cats
    assert "policy_exclusion" in cats

    # Exports
    aid = audit.json()["id"]
    assert client.get(f"/api/v1/audits/{aid}/report/pdf", headers=headers).content.startswith(b"%PDF")
    assert json.loads(client.get(f"/api/v1/audits/{aid}/report/json", headers=headers).text)["audit"]["version"] == 1
    client.delete(f"/api/v1/claims/{cid}", headers=headers)


def test_8_wrong_insurer_policy_mismatch():
    headers, _ = _reg_or_login("t8_mismatch@klenz.health")
    cid = _create_claim(headers, insurer="EFU Life Assurance")
    bill = (SAMPLES / "sample_hospital_bill_with_issues.txt").read_bytes()
    jubilee_policy = b"Jubilee Life Insurance Policy Schedule\nClause 1.1: Room Rent Limit\nMaximum Room Rent: PKR 10,000 per day.\n"

    client.post(
        f"/api/v1/claims/{cid}/documents",
        headers=headers,
        files={"file": ("bill.txt", io.BytesIO(bill), "text/plain")},
        data={"category": "hospital_bill"},
    )
    client.post(
        f"/api/v1/claims/{cid}/documents",
        headers=headers,
        files={"file": ("jubilee_policy.txt", io.BytesIO(jubilee_policy), "text/plain")},
        data={"category": "insurance_policy"},
    )

    audit = client.post(f"/api/v1/claims/{cid}/audits", headers=headers)
    assert audit.status_code == 201, audit.text
    res = audit.json()["result"]
    assert res["policy_verification_status"] == "policy_mismatch"
    assert any(f["category"] == "policy_mismatch" for f in res["critical_issues"])
    client.delete(f"/api/v1/claims/{cid}", headers=headers)


def test_9_low_quality_scan_requests_human_review():
    headers, _ = _reg_or_login("t9_lowocr@klenz.health")
    cid = _create_claim(headers)
    tiny_scan = b"blurry"
    client.post(
        f"/api/v1/claims/{cid}/documents",
        headers=headers,
        files={"file": ("blurry_scan.txt", io.BytesIO(tiny_scan), "text/plain")},
        data={"category": "hospital_bill"},
    )
    audit = client.post(f"/api/v1/claims/{cid}/audits", headers=headers)
    assert audit.status_code == 201, audit.text
    res = audit.json()["result"]
    assert res["audit_status"] == "human_review_required"
    assert any(f["category"] == "low_confidence_scan" for f in res["critical_issues"])
    client.delete(f"/api/v1/claims/{cid}", headers=headers)


def test_10_auth_security_validation_and_refresh():
    # Reject weak password
    weak = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Test Weak",
            "email": "weak@klenz.health",
            "password": "short",
            "terms_accepted": True,
        },
    )
    assert weak.status_code == 422 or weak.status_code == 400

    # Reject missing terms acceptance
    noterms = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "No Terms",
            "email": "noterms@klenz.health",
            "password": "StrongPass1",
            "terms_accepted": False,
        },
    )
    assert noterms.status_code == 400

    # Register A & B and verify refresh token + isolation
    headers_a, data_a = _reg_or_login("sec_a@klenz.health", "User A")
    headers_b, _ = _reg_or_login("sec_b@klenz.health", "User B")

    refreshed = client.post("/api/v1/auth/refresh", json={"refresh_token": data_a["refresh_token"]})
    assert refreshed.status_code == 200
    assert refreshed.json()["access_token"]

    cid_a = _create_claim(headers_a)
    assert client.get(f"/api/v1/claims/{cid_a}", headers=headers_b).status_code == 404
    assert client.delete(f"/api/v1/claims/{cid_a}", headers=headers_b).status_code == 404
    client.delete(f"/api/v1/claims/{cid_a}", headers=headers_a)
