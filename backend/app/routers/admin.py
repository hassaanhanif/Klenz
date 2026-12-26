from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session

from ..ai.llm_provider import llm_provider
from ..database import get_db
from ..models.db_models import (
    AuditRun,
    Claim,
    ClaimDocument,
    InsuranceProvider,
    User,
)
from ..security import get_current_user

router = APIRouter(prefix="/admin", tags=["Admin Panel"])


def require_admin(current_user: User = Depends(get_current_user)) -> User:
    if not getattr(current_user, "is_admin", False):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin access required.",
        )
    return current_user


@router.get("/overview")
def admin_overview(
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    claims = db.query(Claim).all()
    status_counts: dict[str, int] = {}
    for c in claims:
        status_counts[c.status] = status_counts.get(c.status, 0) + 1

    return {
        "total_users": db.query(User).count(),
        "total_claims": len(claims),
        "total_audits": db.query(AuditRun).count(),
        "total_documents": db.query(ClaimDocument).count(),
        "total_issues": sum(c.issues_count for c in claims),
        "total_claimed_amount": round(sum(c.claimed_amount for c in claims), 2),
        "total_insurers": db.query(InsuranceProvider).count(),
        "claims_by_status": status_counts,
        "ai_provider": llm_provider.get_status(),
    }


@router.get("/users")
def admin_list_users(
    search: Optional[str] = Query(default=None),
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    users = db.query(User).order_by(User.created_at.desc()).all()
    if search:
        q = search.lower().strip()
        users = [
            u
            for u in users
            if q in u.full_name.lower()
            or q in u.email.lower()
            or q in (u.insurance_provider or "").lower()
        ]

    out = []
    for u in users:
        claim_count = db.query(Claim).filter(Claim.owner_id == u.id).count()
        audit_count = (
            db.query(AuditRun)
            .join(Claim, AuditRun.claim_id == Claim.id)
            .filter(Claim.owner_id == u.id)
            .count()
        )
        out.append(
            {
                "id": u.id,
                "full_name": u.full_name,
                "email": u.email,
                "phone": u.phone or "",
                "insurance_provider": u.insurance_provider or "",
                "policy_holder_id": u.policy_holder_id or "",
                "is_admin": bool(u.is_admin),
                "claim_count": claim_count,
                "audit_count": audit_count,
                "created_at": u.created_at.isoformat() if u.created_at else "",
            }
        )
    return out


@router.delete("/users/{user_id}", status_code=status.HTTP_204_NO_CONTENT)
def admin_delete_user(
    user_id: str,
    admin: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    if user_id == admin.id:
        raise HTTPException(
            status_code=400,
            detail="You cannot delete your own active admin account.",
        )
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found.")
    db.delete(user)
    db.commit()
    return None


@router.get("/claims")
def admin_list_claims(
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    claims = db.query(Claim).order_by(Claim.updated_at.desc()).limit(100).all()
    out = []
    for c in claims:
        owner = db.query(User).filter(User.id == c.owner_id).first()
        doc_count = db.query(ClaimDocument).filter(ClaimDocument.claim_id == c.id).count()
        out.append(
            {
                "id": c.id,
                "hospital_name": c.hospital_name,
                "patient_name": c.patient_name,
                "owner_email": owner.email if owner else "unknown",
                "insurance_provider": c.insurance_provider,
                "claim_type": c.claim_type,
                "claimed_amount": c.claimed_amount,
                "status": c.status,
                "readiness_score": c.readiness_score,
                "issues_count": c.issues_count,
                "document_count": doc_count,
            }
        )
    return out


@router.delete("/claims/{claim_id}", status_code=status.HTTP_204_NO_CONTENT)
def admin_delete_claim(
    claim_id: str,
    _: User = Depends(require_admin),
    db: Session = Depends(get_db),
):
    claim = db.query(Claim).filter(Claim.id == claim_id).first()
    if not claim:
        raise HTTPException(status_code=404, detail="Claim not found.")
    db.delete(claim)
    db.commit()
    return None
