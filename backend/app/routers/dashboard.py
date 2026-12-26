from typing import List
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from ..ai.llm_provider import llm_provider
from ..database import get_db
from ..models.db_models import AuditRun, Claim, Notification, User
from ..schemas.schemas import (
    ClaimResponse,
    DashboardStatsResponse,
    NotificationResponse,
)
from ..security import get_current_user
from .claims import to_claim_response

router = APIRouter(tags=["Dashboard & Notifications"])


@router.get("/dashboard/stats", response_model=DashboardStatsResponse)
def get_dashboard_stats(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    claims = (
        db.query(Claim)
        .filter(Claim.owner_id == current_user.id)
        .order_by(Claim.updated_at.desc())
        .all()
    )

    total_audits = (
        db.query(AuditRun)
        .join(Claim, AuditRun.claim_id == Claim.id)
        .filter(Claim.owner_id == current_user.id)
        .count()
    )

    active_claims = sum(
        1 for c in claims if c.status in {"draft", "processing", "review"}
    )
    ready_claims = sum(1 for c in claims if c.status == "ready")
    issues_detected = sum(c.issues_count for c in claims)
    total_claimed = sum(c.claimed_amount for c in claims)
    total_approved = sum(c.approved_amount for c in claims)
    total_discrepancy = max(0.0, total_claimed - total_approved) if total_approved > 0 else 0.0

    scored = [c.readiness_score for c in claims if c.readiness_score > 0]
    avg_score = round(sum(scored) / len(scored)) if scored else 0

    by_type = {"hospital": 0, "opd": 0, "dental": 0}
    for c in claims:
        k = (c.claim_type or "hospital").lower()
        by_type[k] = by_type.get(k, 0) + 1

    recent = [to_claim_response(c, db) for c in claims[:5]]

    return DashboardStatsResponse(
        total_audits=total_audits,
        active_claims=active_claims,
        ready_claims=ready_claims,
        issues_detected=issues_detected,
        total_claimed_amount=round(total_claimed, 2),
        total_approved_amount=round(total_approved, 2),
        total_discrepancy_amount=round(total_discrepancy, 2),
        average_readiness_score=avg_score,
        claims_by_type=by_type,
        recent_claims=recent,
        ai_provider_status=llm_provider.get_status(),
    )


@router.get("/notifications", response_model=List[NotificationResponse])
def list_notifications(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    items = (
        db.query(Notification)
        .filter(Notification.user_id == current_user.id)
        .order_by(Notification.created_at.desc())
        .limit(40)
        .all()
    )
    return [NotificationResponse.model_validate(n) for n in items]


@router.post("/notifications/{notif_id}/read")
def mark_notification_read(
    notif_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    notif = (
        db.query(Notification)
        .filter(Notification.id == notif_id, Notification.user_id == current_user.id)
        .first()
    )
    if not notif:
        raise HTTPException(status_code=404, detail="Notification not found")
    notif.is_read = True
    db.commit()
    return {"ok": True}
