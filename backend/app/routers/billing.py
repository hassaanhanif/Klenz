"""KLENZ Freemium Quota & Safepay Payment Gateway Router."""

from __future__ import annotations

import hashlib
import hmac
import uuid
from datetime import datetime, timedelta, timezone
from typing import Optional

import httpx
from fastapi import APIRouter, Depends, Header, HTTPException, Request, status
from fastapi.responses import HTMLResponse
from pydantic import BaseModel
from sqlalchemy.orm import Session

from ..config import settings
from ..database import get_db
from ..models.db_models import Notification, PaymentRecord, User
from ..security import get_current_user

router = APIRouter(prefix="/billing", tags=["Billing & Safepay"])


def _safepay_api_base() -> str:
    if settings.safepay_environment.lower() == "production":
        return "https://api.getsafepay.com"
    return "https://sandbox.api.getsafepay.com"


def _safepay_checkout_base() -> str:
    if settings.safepay_environment.lower() == "production":
        return "https://getsafepay.com/checkout/pay"
    return "https://sandbox.api.getsafepay.com/checkout/pay"


def is_pro_active(user: User) -> bool:
    if getattr(user, "is_admin", False):
        return True
    if (user.plan or "free") != "pro":
        return False
    exp = user.subscription_expires_at
    if exp is None:
        return True
    if exp.tzinfo is None:
        exp = exp.replace(tzinfo=timezone.utc)
    return exp > datetime.now(timezone.utc)


def get_billing_summary(user: User) -> dict:
    pro = is_pro_active(user)
    used = int(user.scans_used or 0)
    limit = settings.free_scans_limit
    remaining = None if pro else max(0, limit - used)
    configured = bool(settings.safepay_api_key.strip() and settings.safepay_secret_key.strip())
    return {
        "plan": "pro" if pro else "free",
        "is_pro_active": pro,
        "scans_used": used,
        "scans_limit": limit,
        "scans_remaining": remaining,
        "price_pkr": settings.pro_monthly_price_pkr,
        "billing_period": "monthly",
        "subscription_expires_at": (
            user.subscription_expires_at.isoformat() if user.subscription_expires_at else None
        ),
        "safepay_configured": configured,
        "safepay_environment": settings.safepay_environment,
        "setup_note": (
            "Safepay payment gateway is connected."
            if configured
            else "Safepay API keys are not yet configured on the server. Add SAFEPAY_API_KEY, SAFEPAY_SECRET_KEY, and SAFEPAY_WEBHOOK_SECRET in Railway Variables (or backend/.env) to enable live checkout."
        ),
    }


def _activate_pro(user: User, payment: PaymentRecord, db: Session) -> None:
    now = datetime.now(timezone.utc)
    base = now
    if user.subscription_expires_at is not None:
        cur = user.subscription_expires_at
        if cur.tzinfo is None:
            cur = cur.replace(tzinfo=timezone.utc)
        if cur > now:
            base = cur
    user.plan = "pro"
    user.subscription_expires_at = base + timedelta(days=30)
    payment.status = "paid"
    payment.verified_at = now
    db.add(
        Notification(
            user_id=user.id,
            title="KLENZ Pro Activated",
            message=f"Payment of PKR {payment.amount_pkr} verified via Safepay. Unlimited document scans enabled for 30 days.",
            kind="success",
        )
    )
    db.commit()


@router.get("/status")
def billing_status(current_user: User = Depends(get_current_user)):
    return get_billing_summary(current_user)


@router.get("/history")
def billing_history(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = (
        db.query(PaymentRecord)
        .filter(PaymentRecord.user_id == current_user.id)
        .order_by(PaymentRecord.created_at.desc())
        .limit(30)
        .all()
    )
    return [
        {
            "id": r.id,
            "order_id": r.order_id,
            "amount_pkr": r.amount_pkr,
            "currency": r.currency,
            "plan": r.plan,
            "provider": r.provider,
            "status": r.status,
            "tracker_token": r.tracker_token,
            "created_at": r.created_at.isoformat() if r.created_at else None,
            "verified_at": r.verified_at.isoformat() if r.verified_at else None,
        }
        for r in rows
    ]


@router.post("/safepay/checkout")
async def create_safepay_checkout(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Initialize a real Safepay hosted checkout session for KLENZ Pro (PKR 200/month)."""
    if not settings.safepay_api_key.strip() or not settings.safepay_secret_key.strip():
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=(
                "Safepay is not configured on the server yet. "
                "Add SAFEPAY_API_KEY and SAFEPAY_SECRET_KEY in Railway Variables (or backend/.env) "
                "to activate PKR 200/month checkout."
            ),
        )

    order_id = f"KLZ-PRO-{uuid.uuid4().hex[:10].upper()}"
    amount = settings.pro_monthly_price_pkr
    amount_paisas = amount * 100  # Safepay Payments 2.0 expects lowest currency unit (paisas)
    env = settings.safepay_environment.lower()
    api_base = _safepay_api_base()

    try:
        async with httpx.AsyncClient(timeout=18.0) as client:
            # 1. Create Payments 2.0 order tracker (trailing slash required!)
            init_resp = await client.post(
                f"{api_base}/order/payments/v3/",
                json={
                    "merchant_api_key": settings.safepay_api_key.strip(),
                    "intent": "CYBERSOURCE",
                    "mode": "payment",
                    "currency": "PKR",
                    "amount": amount_paisas,
                },
                headers={
                    "Content-Type": "application/json",
                    "X-SFPY-MERCHANT-SECRET": settings.safepay_secret_key.strip(),
                },
            )
            init_resp.raise_for_status()
            body = init_resp.json()

            # 2. Fetch short-lived passport token (tbt) for hosted checkout
            tbt_resp = await client.post(
                f"{api_base}/client/passport/v1/token",
                json={},
                headers={"X-SFPY-MERCHANT-SECRET": settings.safepay_secret_key.strip()},
            )
            tbt = tbt_resp.json().get("data", "") if tbt_resp.status_code == 200 else ""
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=f"Could not initialize Safepay checkout session: {exc}",
        )

    tracker = (
        body.get("data", {}).get("tracker", {}).get("token")
        or body.get("data", {}).get("token")
        or ""
    )
    if not tracker:
        raise HTTPException(
            status_code=502,
            detail="Safepay did not return a valid payment tracker token.",
        )

    embedded_host = "https://getsafepay.com/embedded/" if env == "production" else "https://sandbox.api.getsafepay.com/embedded/"
    checkout_url = (
        f"{embedded_host}"
        f"?environment={env}"
        f"&tracker={tracker}"
        f"&tbt={tbt}"
        f"&order_id={order_id}"
        f"&source=hosted"
        f"&redirect_url={settings.safepay_redirect_url}"
        f"&cancel_url={settings.safepay_cancel_url}"
    )

    payment = PaymentRecord(
        user_id=current_user.id,
        provider="safepay",
        plan="pro",
        amount_pkr=amount,
        currency="PKR",
        order_id=order_id,
        tracker_token=tracker,
        checkout_url=checkout_url,
        status="pending",
    )
    db.add(payment)
    db.commit()
    db.refresh(payment)

    return {
        "payment_id": payment.id,
        "order_id": order_id,
        "tracker_token": tracker,
        "amount_pkr": amount,
        "currency": "PKR",
        "checkout_url": checkout_url,
        "environment": settings.safepay_environment,
    }


class VerifyPaymentRequest(BaseModel):
    tracker_token: str


@router.post("/safepay/verify")
async def verify_safepay_payment(
    payload: VerifyPaymentRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Verify a Safepay tracker status directly against Safepay API before granting Pro."""
    payment = (
        db.query(PaymentRecord)
        .filter(
            PaymentRecord.tracker_token == payload.tracker_token.strip(),
            PaymentRecord.user_id == current_user.id,
        )
        .first()
    )
    if not payment:
        raise HTTPException(status_code=404, detail="Payment record not found.")

    if payment.status == "paid":
        return {"verified": True, "billing": get_billing_summary(current_user)}

    if not settings.safepay_api_key.strip():
        raise HTTPException(status_code=503, detail="Safepay is not configured on the server.")

    try:
        async with httpx.AsyncClient(timeout=15.0) as client:
            resp = await client.get(
                f"{_safepay_api_base()}/order/payments/v3/{payment.tracker_token}",
                headers={"X-SFPY-MERCHANT-SECRET": settings.safepay_secret_key.strip()},
            )
            if resp.status_code != 200:
                resp = await client.get(
                    f"{_safepay_api_base()}/reporter/api/v1/payments/{payment.tracker_token}",
                    headers={"X-SFPY-MERCHANT-SECRET": settings.safepay_secret_key.strip()},
                )
            if resp.status_code != 200:
                return {
                    "verified": False,
                    "status": "pending",
                    "message": "Payment is not confirmed yet. Complete checkout in Safepay and tap Verify again.",
                }
            data = resp.json()
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Safepay verification error: {exc}")

    state = str(
        data.get("data", {}).get("tracker", {}).get("state")
        or data.get("data", {}).get("state", "")
    ).upper()
    if state in {"TRACKER_ENDED", "PAID", "SETTLED", "COMPLETED"}:
        _activate_pro(current_user, payment, db)
        return {"verified": True, "billing": get_billing_summary(current_user)}

    return {
        "verified": False,
        "status": state or "pending",
        "message": "Payment not completed yet.",
    }


@router.post("/safepay/webhook")
async def safepay_webhook(
    request: Request,
    x_sfpy_signature: Optional[str] = Header(default=None),
    db: Session = Depends(get_db),
):
    """Server-to-server Safepay webhook with HMAC-SHA256 signature verification."""
    raw = await request.body()
    secret = settings.safepay_webhook_secret.strip()
    if not secret:
        raise HTTPException(status_code=503, detail="Webhook secret not configured.")

    expected = hmac.new(secret.encode("utf-8"), raw, hashlib.sha512).hexdigest()
    if not x_sfpy_signature or not hmac.compare_digest(expected, x_sfpy_signature.strip()):
        raise HTTPException(status_code=401, detail="Invalid Safepay webhook signature.")

    payload = await request.json()
    tracker = str(payload.get("data", {}).get("tracker", "")).strip()
    event_type = str(payload.get("type", "")).lower()
    if tracker and "paid" in event_type:
        payment = db.query(PaymentRecord).filter(PaymentRecord.tracker_token == tracker).first()
        if payment and payment.status != "paid":
            user = db.query(User).filter(User.id == payment.user_id).first()
            if user:
                _activate_pro(user, payment, db)
    return {"ok": True}


@router.get("/safepay/callback", response_class=HTMLResponse)
def safepay_callback():
    return (
        "<html><body style='font-family:sans-serif;text-align:center;padding:48px;background:#F3F5FF;color:#0B1230;'>"
        "<h2>Payment Submitted</h2>"
        "<p>Return to the <b>KLENZ</b> app and tap <b>I've Paid — Verify</b> to activate your Pro plan.</p>"
        "</body></html>"
    )


@router.get("/safepay/cancel", response_class=HTMLResponse)
def safepay_cancel():
    return (
        "<html><body style='font-family:sans-serif;text-align:center;padding:48px;background:#F3F5FF;color:#0B1230;'>"
        "<h2>Payment Cancelled</h2>"
        "<p>You can return to the <b>KLENZ</b> app anytime to upgrade later.</p>"
        "</body></html>"
    )
