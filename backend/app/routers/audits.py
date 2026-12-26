import json
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy.orm import Session

from ..ai.audit_engine import run_claim_audit
from ..database import get_db
from ..models.db_models import (
    AuditFindingRecord,
    AuditRun,
    ClaimDocument,
    InsuranceProduct,
    Notification,
    PolicyClauseRecord,
    PolicyVersion,
    User,
)
from ..schemas.schemas import AuditResultPayload, AuditRunResponse, AuditStage
from ..security import get_current_user
from ..services.report_pdf import generate_audit_pdf_bytes
from .claims import get_owned_claim

router = APIRouter(tags=["AI Audits & Reports"])


def _load_kb_policy(claim_product_id: Optional[str], db: Session) -> Optional[Dict[str, Any]]:
    if not claim_product_id:
        return None
    prod = db.query(InsuranceProduct).filter(InsuranceProduct.id == claim_product_id).first()
    if not prod:
        return None
    ver = (
        db.query(PolicyVersion)
        .filter(PolicyVersion.product_id == prod.id)
        .order_by(PolicyVersion.ingested_at.desc())
        .first()
    )
    if not ver:
        return None
    clauses = (
        db.query(PolicyClauseRecord)
        .filter(PolicyClauseRecord.policy_version_id == ver.id)
        .order_by(PolicyClauseRecord.page_number.asc())
        .all()
    )
    return {
        "provider_name": prod.provider.name,
        "product_name": prod.name,
        "version_label": ver.version_label,
        "max_room_rent_per_day": ver.max_room_rent_per_day,
        "annual_limit": ver.annual_limit,
        "exclusions": json.loads(ver.exclusions_json or "[]"),
        "clauses": [
            {
                "clause_id": c.clause_id,
                "heading": c.heading,
                "text": c.text,
                "page_number": c.page_number,
            }
            for c in clauses
        ],
    }


def _to_audit_response(run: AuditRun) -> AuditRunResponse:
    stages = []
    try:
        stages = [AuditStage(**s) for s in json.loads(run.stages_json or "[]")]
    except Exception:
        stages = []

    result_obj = None
    if run.result_json and run.result_json not in ("{}", ""):
        try:
            result_obj = AuditResultPayload(**json.loads(run.result_json))
        except Exception:
            result_obj = None

    return AuditRunResponse(
        id=run.id,
        claim_id=run.claim_id,
        version=run.version,
        status=run.status,
        policy_verification_status=run.policy_verification_status or "unverified_policy_missing",
        current_stage=run.current_stage,
        progress_percent=run.progress_percent,
        stages=stages,
        ai_provider_used=run.ai_provider_used,
        readiness_label=run.readiness_label,
        readiness_score=run.readiness_score,
        claimed_amount=run.claimed_amount,
        estimated_approved_amount=run.estimated_approved_amount,
        summary=run.summary,
        error_message=run.error_message,
        result=result_obj,
        started_at=run.started_at,
        completed_at=run.completed_at,
    )


@router.get("/claims/{claim_id}/audit-readiness")
def check_audit_readiness(
    claim_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Pre-flight prerequisite check before starting an AI audit."""
    claim = get_owned_claim(claim_id, current_user, db)
    docs = db.query(ClaimDocument).filter(ClaimDocument.claim_id == claim_id).all()
    medical_docs = [d for d in docs if d.category != "insurance_policy"]
    policy_docs = [d for d in docs if d.category == "insurance_policy"]
    has_kb_policy = bool(claim.policy_product_id)

    missing = []
    warnings = []
    if not medical_docs:
        missing.append("At least one medical document (e.g., Hospital Bill or Discharge Summary).")
    if not policy_docs and not has_kb_policy:
        warnings.append("No insurance policy uploaded or matched — policy compliance checks will remain unverified.")
    if claim.claim_type == "hospital" and not any(d.category == "discharge_summary" for d in medical_docs):
        warnings.append("Discharge Summary is missing for this hospital claim (will be flagged during audit).")

    return {
        "claim_id": claim.id,
        "ready": len(medical_docs) > 0,
        "medical_documents_count": len(medical_docs),
        "policy_documents_count": len(policy_docs),
        "has_kb_policy_selected": has_kb_policy,
        "missing_requirements": missing,
        "warnings": warnings,
    }


@router.post(
    "/claims/{claim_id}/audits",
    response_model=AuditRunResponse,
    status_code=status.HTTP_201_CREATED,
)
def start_claim_audit(
    claim_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    claim = get_owned_claim(claim_id, current_user, db)
    docs = db.query(ClaimDocument).filter(ClaimDocument.claim_id == claim_id).all()
    medical_docs = [d for d in docs if d.category != "insurance_policy"]

    # MANDATORY PREREQUISITE GATE: NEVER RUN AN AUDIT WITHOUT MEDICAL DOCUMENTS!
    if not medical_docs:
        claim.status = "awaiting_documents"
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=(
                "Your claim is not ready for auditing. Please upload at least one "
                "medical document (hospital bill, discharge summary, prescription, or report) "
                "and your applicable insurance policy before starting an audit."
            ),
        )

    prev_count = db.query(AuditRun).filter(AuditRun.claim_id == claim_id).count()
    version = prev_count + 1

    stage_defs = [
        {"key": "doc_intelligence", "label": "Document Intelligence & OCR", "status": "pending", "detail": ""},
        {"key": "policy_rag", "label": "Policy Matching & RAG Indexing", "status": "pending", "detail": ""},
        {"key": "rule_checking", "label": "Rule Checking & Billing Math", "status": "pending", "detail": ""},
        {"key": "cross_document", "label": "Cross-Document Verification", "status": "pending", "detail": ""},
        {"key": "report_generation", "label": "Audit Report Generation", "status": "pending", "detail": ""},
    ]

    run = AuditRun(
        claim_id=claim_id,
        version=version,
        status="running",
        current_stage="Starting AI Audit...",
        progress_percent=5,
        stages_json=json.dumps(stage_defs),
    )
    claim.status = "auditing"
    db.add(run)
    db.commit()
    db.refresh(run)

    def on_stage(key: str, pct: int, detail: str) -> None:
        for s in stage_defs:
            if s["key"] == key:
                s["status"] = "completed"
                s["detail"] = detail
            elif pct >= 100 and s["status"] != "completed":
                s["status"] = "completed"
        run.progress_percent = pct
        run.current_stage = detail
        run.stages_json = json.dumps(stage_defs)

    try:
        kb_policy = _load_kb_policy(claim.policy_product_id, db)

        result, updated_docs = run_claim_audit(
            claim_data={
                "id": claim.id,
                "patient_name": claim.patient_name,
                "hospital_name": claim.hospital_name,
                "claim_type": claim.claim_type,
                "insurance_provider": claim.insurance_provider,
                "policy_number": claim.policy_number,
                "admission_date": claim.admission_date,
                "discharge_date": claim.discharge_date,
                "claimed_amount": claim.claimed_amount,
            },
            documents=[
                {
                    "id": d.id,
                    "filename": d.filename,
                    "stored_path": d.stored_path,
                    "content_type": d.content_type,
                    "category": d.category,
                    "extracted_text": d.extracted_text,
                    "ocr_engine_used": d.ocr_engine_used,
                }
                for d in docs
            ],
            audit_id=run.id,
            version=version,
            kb_policy=kb_policy,
            on_stage=on_stage,
        )

        # Persist updated document extractions & confidence scores
        doc_map = {d.id: d for d in docs}
        for u in updated_docs:
            target = doc_map.get(u["id"])
            if target:
                target.category = u["category"]
                target.ocr_engine_used = u["ocr_engine_used"]
                target.ocr_confidence = u["ocr_confidence"]
                target.extracted_text = u["extracted_text"]
                target.extracted_json = json.dumps(u["fields"])
                target.processing_status = u["processing_status"]
                target.error_detail = u["error_detail"]

        # Persist individual findings in audit_findings table
        for f in result.critical_issues + result.warnings + result.passed_checks:
            db.add(
                AuditFindingRecord(
                    audit_run_id=run.id,
                    severity=f.severity,
                    category=f.category,
                    title=f.title,
                    explanation=f.explanation,
                    evidence=f.evidence,
                    document_reference=f.document_reference,
                    policy_clause=f.policy_clause,
                    financial_impact=f.financial_impact,
                    recommendation=f.recommendation,
                )
            )

        run.status = result.audit_status
        run.policy_verification_status = result.policy_verification_status
        run.progress_percent = 100
        run.current_stage = "Audit complete"
        run.ai_provider_used = result.ai_provider_used
        run.readiness_label = result.readiness_label
        run.readiness_score = result.readiness_score
        run.claimed_amount = result.claimed_amount
        run.estimated_approved_amount = result.estimated_approved_amount
        run.summary = result.summary
        run.result_json = json.dumps(result.model_dump())
        run.stages_json = json.dumps([dict(s, status="completed") for s in stage_defs])
        run.completed_at = datetime.now(timezone.utc)

        claim.readiness_score = result.readiness_score
        claim.issues_count = len(result.critical_issues) + len(result.warnings)
        claim.approved_amount = result.estimated_approved_amount
        if result.claimed_amount > 0 and claim.claimed_amount == 0:
            claim.claimed_amount = result.claimed_amount
        claim.status = (
            "ready"
            if result.audit_status == "completed" and result.readiness_label == "Ready"
            else ("flagged" if len(result.critical_issues) >= 2 else "needs_attention")
        )

        db.add(
            Notification(
                user_id=current_user.id,
                title=f"Audit v{version}: {claim.hospital_name}",
                message=f"{result.readiness_label} ({result.readiness_score}/100) — {len(result.critical_issues)} critical, {len(result.warnings)} warning(s).",
                kind="success" if result.readiness_label == "Ready" else "warning",
                claim_id=claim.id,
            )
        )

        db.commit()
        db.refresh(run)
        return _to_audit_response(run)
    except Exception as exc:
        run.status = "failed"
        run.error_message = str(exc)
        claim.status = "failed"
        db.commit()
        raise HTTPException(status_code=500, detail=f"Audit failed: {exc}")


@router.get("/claims/{claim_id}/audits", response_model=List[AuditRunResponse])
def list_claim_audits(
    claim_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    get_owned_claim(claim_id, current_user, db)
    runs = (
        db.query(AuditRun)
        .filter(AuditRun.claim_id == claim_id)
        .order_by(AuditRun.version.desc())
        .all()
    )
    return [_to_audit_response(r) for r in runs]


@router.get("/audits/{audit_id}", response_model=AuditRunResponse)
def get_audit(
    audit_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    run = db.query(AuditRun).filter(AuditRun.id == audit_id).first()
    if not run:
        raise HTTPException(status_code=404, detail="Audit run not found")
    get_owned_claim(run.claim_id, current_user, db)
    return _to_audit_response(run)


@router.get("/audits/{audit_id}/report/json")
def export_audit_json(
    audit_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    run = db.query(AuditRun).filter(AuditRun.id == audit_id).first()
    if not run:
        raise HTTPException(status_code=404, detail="Audit run not found")
    claim = get_owned_claim(run.claim_id, current_user, db)
    result = json.loads(run.result_json or "{}")
    return Response(
        content=json.dumps(
            {
                "claim": {
                    "id": claim.id,
                    "patient_name": claim.patient_name,
                    "hospital_name": claim.hospital_name,
                    "claim_type": claim.claim_type,
                    "policy_number": claim.policy_number,
                    "insurance_provider": claim.insurance_provider,
                    "policy_product_name": claim.policy_product_name,
                },
                "audit": result,
            },
            indent=2,
        ),
        media_type="application/json",
        headers={
            "Content-Disposition": f'attachment; filename="klenz_audit_{claim.id[:8]}_v{run.version}.json"'
        },
    )


@router.get("/audits/{audit_id}/report/pdf")
def export_audit_pdf(
    audit_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    run = db.query(AuditRun).filter(AuditRun.id == audit_id).first()
    if not run:
        raise HTTPException(status_code=404, detail="Audit run not found")
    claim = get_owned_claim(run.claim_id, current_user, db)
    result = json.loads(run.result_json or "{}")
    pdf_bytes = generate_audit_pdf_bytes(
        claim={
            "id": claim.id,
            "patient_name": claim.patient_name,
            "hospital_name": claim.hospital_name,
            "claim_type": claim.claim_type,
            "policy_number": claim.policy_number,
            "insurance_provider": claim.insurance_provider,
        },
        result=result,
    )
    return Response(
        content=pdf_bytes,
        media_type="application/pdf",
        headers={
            "Content-Disposition": f'attachment; filename="klenz_audit_{claim.id[:8]}_v{run.version}.pdf"'
        },
    )
