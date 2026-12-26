import json
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from ..database import get_db
from ..models.db_models import (
    InsuranceProduct,
    InsuranceProvider,
    PolicyClauseRecord,
    PolicyVersion,
)

router = APIRouter(prefix="/policies", tags=["Pakistan Insurance Knowledge Base"])


@router.get("/providers")
def list_providers(db: Session = Depends(get_db)):
    providers = (
        db.query(InsuranceProvider)
        .order_by(InsuranceProvider.is_priority.desc(), InsuranceProvider.name.asc())
        .all()
    )
    out = []
    for p in providers:
        prod_count = (
            db.query(InsuranceProduct)
            .filter(InsuranceProduct.provider_id == p.id)
            .count()
        )
        out.append(
            {
                "id": p.id,
                "code": p.code,
                "name": p.name,
                "country": p.country,
                "provider_type": p.provider_type,
                "official_website": p.official_website,
                "is_priority": p.is_priority,
                "product_count": prod_count,
            }
        )
    return out


@router.get("/products")
def list_products(
    provider_id: Optional[str] = Query(default=None),
    provider_name: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
):
    q = db.query(InsuranceProduct).join(
        InsuranceProvider, InsuranceProduct.provider_id == InsuranceProvider.id
    )
    if provider_id:
        q = q.filter(InsuranceProduct.provider_id == provider_id)
    if provider_name:
        q = q.filter(InsuranceProvider.name.ilike(f"%{provider_name.strip()}%"))

    products = q.all()
    out = []
    for prod in products:
        latest_ver = (
            db.query(PolicyVersion)
            .filter(PolicyVersion.product_id == prod.id)
            .order_by(PolicyVersion.ingested_at.desc())
            .first()
        )
        out.append(
            {
                "id": prod.id,
                "provider_id": prod.provider_id,
                "provider_name": prod.provider.name,
                "name": prod.name,
                "plan_tier": prod.plan_tier,
                "claim_types_supported": prod.claim_types_supported.split(","),
                "source_status": prod.source_status,
                "source_url": prod.source_url,
                "notes": prod.notes,
                "latest_version": (
                    {
                        "id": latest_ver.id,
                        "version_label": latest_ver.version_label,
                        "effective_date": latest_ver.effective_date,
                        "max_room_rent_per_day": latest_ver.max_room_rent_per_day,
                        "annual_limit": latest_ver.annual_limit,
                        "required_documents": json.loads(
                            latest_ver.required_documents_json or "[]"
                        ),
                        "exclusions": json.loads(latest_ver.exclusions_json or "[]"),
                        "is_verified_official": latest_ver.is_verified_official,
                    }
                    if latest_ver
                    else None
                ),
            }
        )
    return out


@router.get("/products/{product_id}/clauses")
def get_product_clauses(product_id: str, db: Session = Depends(get_db)):
    prod = db.query(InsuranceProduct).filter(InsuranceProduct.id == product_id).first()
    if not prod:
        raise HTTPException(status_code=404, detail="Insurance product not found")

    ver = (
        db.query(PolicyVersion)
        .filter(PolicyVersion.product_id == product_id)
        .order_by(PolicyVersion.ingested_at.desc())
        .first()
    )
    if not ver:
        return {"product": prod.name, "clauses": []}

    clauses = (
        db.query(PolicyClauseRecord)
        .filter(PolicyClauseRecord.policy_version_id == ver.id)
        .order_by(PolicyClauseRecord.page_number.asc(), PolicyClauseRecord.clause_id.asc())
        .all()
    )
    return {
        "provider_name": prod.provider.name,
        "product_name": prod.name,
        "version_label": ver.version_label,
        "is_verified_official": ver.is_verified_official,
        "source_status": prod.source_status,
        "max_room_rent_per_day": ver.max_room_rent_per_day,
        "annual_limit": ver.annual_limit,
        "exclusions": json.loads(ver.exclusions_json or "[]"),
        "clauses": [
            {
                "id": c.id,
                "clause_id": c.clause_id,
                "heading": c.heading,
                "text": c.text,
                "page_number": c.page_number,
                "category": c.category,
            }
            for c in clauses
        ],
    }
