import json
import uuid
from pathlib import Path
from typing import List

from fastapi import (
    APIRouter,
    Depends,
    File,
    Form,
    HTTPException,
    UploadFile,
    status,
)
from fastapi.responses import FileResponse
from sqlalchemy.orm import Session

from ..ai.document_intelligence import (
    classify_document,
    extract_text_from_file,
    parse_structured_fields,
)
from ..config import settings
from ..database import get_db
from ..models.db_models import ClaimDocument, User
from ..schemas.schemas import DocumentResponse
from ..security import get_current_user
from .billing import is_pro_active
from .claims import get_owned_claim

router = APIRouter(tags=["Documents"])

ALLOWED_EXTENSIONS = {
    ".pdf",
    ".txt",
    ".md",
    ".json",
    ".csv",
    ".png",
    ".jpg",
    ".jpeg",
    ".webp",
}
MAX_FILE_BYTES = 15 * 1024 * 1024  # 15 MB


def _to_doc_response(doc: ClaimDocument) -> DocumentResponse:
    preview = (doc.extracted_text or "")[:350]
    return DocumentResponse(
        id=doc.id,
        claim_id=doc.claim_id,
        filename=doc.filename,
        content_type=doc.content_type,
        file_size=doc.file_size,
        category=doc.category,
        processing_status=doc.processing_status,
        ocr_confidence=doc.ocr_confidence if doc.ocr_confidence is not None else 1.0,
        ocr_engine_used=doc.ocr_engine_used,
        error_detail=doc.error_detail or "",
        extracted_preview=preview,
        created_at=doc.created_at,
    )


@router.get("/claims/{claim_id}/documents", response_model=List[DocumentResponse])
def list_claim_documents(
    claim_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    get_owned_claim(claim_id, current_user, db)
    docs = (
        db.query(ClaimDocument)
        .filter(ClaimDocument.claim_id == claim_id)
        .order_by(ClaimDocument.created_at.desc())
        .all()
    )
    return [_to_doc_response(d) for d in docs]


@router.post(
    "/claims/{claim_id}/documents",
    response_model=DocumentResponse,
    status_code=status.HTTP_201_CREATED,
)
async def upload_claim_document(
    claim_id: str,
    file: UploadFile = File(...),
    category: str = Form("other"),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    get_owned_claim(claim_id, current_user, db)

    # Freemium Scan Quota Enforcement: 5 free scans, then KLENZ Pro (PKR 200/month)
    if not is_pro_active(current_user):
        used = int(current_user.scans_used or 0)
        if used >= settings.free_scans_limit:
            raise HTTPException(
                status_code=status.HTTP_402_PAYMENT_REQUIRED,
                detail=(
                    f"Free limit reached ({used}/{settings.free_scans_limit} document scans used). "
                    f"Upgrade to KLENZ Pro (PKR {settings.pro_monthly_price_pkr}/month) via Safepay for unlimited scans."
                ),
            )

    original_name = file.filename or "document.txt"
    ext = Path(original_name).suffix.lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported file type '{ext}'. Allowed: {', '.join(sorted(ALLOWED_EXTENSIONS))}",
        )

    raw_bytes = await file.read()
    if len(raw_bytes) == 0:
        raise HTTPException(status_code=400, detail="Uploaded file is empty")
    if len(raw_bytes) > MAX_FILE_BYTES:
        raise HTTPException(status_code=400, detail="File exceeds 15 MB limit")

    upload_root = settings.ensure_dirs()
    stored_name = f"{claim_id}_{uuid.uuid4().hex[:10]}{ext}"
    stored_path = upload_root / stored_name
    stored_path.write_bytes(raw_bytes)

    # Run immediate document intelligence extraction
    text, engine = extract_text_from_file(str(stored_path), file.content_type or "")
    resolved_category = classify_document(original_name, text, category)
    structured = parse_structured_fields(text, resolved_category)
    char_len = len(text.strip())
    if engine.startswith("ocr_unavailable") or engine.startswith("text_error"):
        confidence, proc_status, err = 0.0, "failed", f"OCR engine unavailable ({engine})"
    elif char_len == 0:
        confidence, proc_status, err = 0.15, "low_confidence", "No readable text extracted from file."
    elif char_len < 35:
        confidence, proc_status, err = 0.45, "low_confidence", "Very short extracted text; manual review recommended."
    else:
        confidence, proc_status, err = 0.94, "processed", ""

    doc = ClaimDocument(
        claim_id=claim_id,
        filename=original_name,
        stored_path=str(stored_path),
        content_type=file.content_type or "application/octet-stream",
        file_size=len(raw_bytes),
        category=resolved_category,
        processing_status=proc_status,
        ocr_confidence=confidence,
        extracted_text=text,
        extracted_json=json.dumps(structured),
        ocr_engine_used=engine,
        error_detail=err,
    )
    db.add(doc)
    if not is_pro_active(current_user):
        current_user.scans_used = int(current_user.scans_used or 0) + 1
    claim = get_owned_claim(claim_id, current_user, db)
    if resolved_category != "insurance_policy" and claim.status in {"draft", "awaiting_documents"}:
        claim.status = "ready_for_audit"
    db.commit()
    db.refresh(doc)
    return _to_doc_response(doc)


@router.get("/documents", response_model=List[DocumentResponse])
def list_all_user_documents(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    from ..models.db_models import Claim

    docs = (
        db.query(ClaimDocument)
        .join(Claim, ClaimDocument.claim_id == Claim.id)
        .filter(Claim.owner_id == current_user.id)
        .order_by(ClaimDocument.created_at.desc())
        .all()
    )
    return [_to_doc_response(d) for d in docs]


@router.get("/documents/{doc_id}/download")
def download_document(
    doc_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    doc = db.query(ClaimDocument).filter(ClaimDocument.id == doc_id).first()
    if not doc:
        raise HTTPException(status_code=404, detail="Document not found")
    get_owned_claim(doc.claim_id, current_user, db)
    p = Path(doc.stored_path)
    if not p.exists():
        raise HTTPException(status_code=404, detail="File not found on disk")
    return FileResponse(path=str(p), filename=doc.filename, media_type=doc.content_type)


@router.put("/documents/{doc_id}/category", response_model=DocumentResponse)
def update_document_category(
    doc_id: str,
    category: str = Form(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    doc = db.query(ClaimDocument).filter(ClaimDocument.id == doc_id).first()
    if not doc:
        raise HTTPException(status_code=404, detail="Document not found")
    get_owned_claim(doc.claim_id, current_user, db)
    doc.category = category
    db.commit()
    db.refresh(doc)
    return _to_doc_response(doc)


@router.delete("/documents/{doc_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_document(
    doc_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    doc = db.query(ClaimDocument).filter(ClaimDocument.id == doc_id).first()
    if not doc:
        raise HTTPException(status_code=404, detail="Document not found")
    get_owned_claim(doc.claim_id, current_user, db)
    try:
        p = Path(doc.stored_path)
        if p.exists():
            p.unlink()
    except Exception:
        pass
    db.delete(doc)
    db.commit()
    return None
