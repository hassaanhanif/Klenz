from typing import List, Optional
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Session

from ..database import get_db
from ..models.db_models import AuditRun, Claim, ClaimDocument, User
from ..schemas.schemas import ClaimCreateRequest, ClaimResponse, ClaimUpdateRequest
from ..security import get_current_user

router = APIRouter(prefix="/claims", tags=["Claims"])


def to_claim_response(claim: Claim, db: Session) -> ClaimResponse:
    doc_count = (
        db.query(ClaimDocument).filter(ClaimDocument.claim_id == claim.id).count()
    )
    latest_audit = (
        db.query(AuditRun)
        .filter(AuditRun.claim_id == claim.id)
        .order_by(AuditRun.version.desc())
        .first()
    )
    return ClaimResponse(
        id=claim.id,
        patient_name=claim.patient_name,
        hospital_name=claim.hospital_name,
        claim_type=claim.claim_type,
        insurance_provider=claim.insurance_provider,
        policy_product_id=claim.policy_product_id,
        policy_product_name=claim.policy_product_name or "",
        policy_number=claim.policy_number,
        admission_date=claim.admission_date,
        discharge_date=claim.discharge_date,
        claimed_amount=claim.claimed_amount,
        approved_amount=claim.approved_amount,
        status=claim.status,
        readiness_score=claim.readiness_score,
        issues_count=claim.issues_count,
        notes=claim.notes,
        document_count=doc_count,
        latest_audit_id=latest_audit.id if latest_audit else None,
        created_at=claim.created_at,
        updated_at=claim.updated_at,
    )


def get_owned_claim(claim_id: str, user: User, db: Session) -> Claim:
    claim = (
        db.query(Claim)
        .filter(Claim.id == claim_id, Claim.owner_id == user.id)
        .first()
    )
    if not claim:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Claim not found",
        )
    return claim


@router.get("", response_model=List[ClaimResponse])
def list_claims(
    status_filter: Optional[str] = Query(default=None, alias="status"),
    claim_type: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = db.query(Claim).filter(Claim.owner_id == current_user.id)
    if status_filter and status_filter != "all":
        q = q.filter(Claim.status == status_filter)
    if claim_type and claim_type != "all":
        q = q.filter(Claim.claim_type == claim_type)
    items = q.order_by(Claim.updated_at.desc()).all()
    if search:
        s = search.lower().strip()
        items = [
            c
            for c in items
            if s in c.hospital_name.lower()
            or s in c.patient_name.lower()
            or s in c.policy_number.lower()
        ]
    return [to_claim_response(c, db) for c in items]


@router.post("", response_model=ClaimResponse, status_code=status.HTTP_201_CREATED)
def create_claim(
    payload: ClaimCreateRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    claim = Claim(
        owner_id=current_user.id,
        patient_name=payload.patient_name.strip(),
        hospital_name=payload.hospital_name.strip(),
        claim_type=payload.claim_type.lower().strip() or "hospital",
        insurance_provider=payload.insurance_provider.strip()
        or current_user.insurance_provider,
        policy_product_id=payload.policy_product_id,
        policy_product_name=payload.policy_product_name.strip(),
        policy_number=payload.policy_number.strip() or current_user.policy_holder_id,
        admission_date=payload.admission_date.strip(),
        discharge_date=payload.discharge_date.strip(),
        claimed_amount=payload.claimed_amount,
        notes=payload.notes.strip(),
        status="awaiting_documents",
    )
    db.add(claim)
    db.commit()
    db.refresh(claim)
    return to_claim_response(claim, db)


@router.get("/{claim_id}", response_model=ClaimResponse)
def get_claim(
    claim_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    claim = get_owned_claim(claim_id, current_user, db)
    return to_claim_response(claim, db)


@router.put("/{claim_id}", response_model=ClaimResponse)
def update_claim(
    claim_id: str,
    payload: ClaimUpdateRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    claim = get_owned_claim(claim_id, current_user, db)
    for field in [
        "patient_name",
        "hospital_name",
        "claim_type",
        "insurance_provider",
        "policy_product_id",
        "policy_product_name",
        "policy_number",
        "admission_date",
        "discharge_date",
        "claimed_amount",
        "notes",
        "status",
    ]:
        val = getattr(payload, field)
        if val is not None:
            setattr(claim, field, val)
    db.commit()
    db.refresh(claim)
    return to_claim_response(claim, db)


@router.delete("/{claim_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_claim(
    claim_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    claim = get_owned_claim(claim_id, current_user, db)
    db.delete(claim)
    db.commit()
    return None
