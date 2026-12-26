"""Pakistan-First Insurance Policy Knowledge Base Seeder.

Seeds the 7 major Pakistani health insurance providers with clearly labeled
reference baseline plans (prioritizing Jubilee Life & Jubilee General).

IMPORTANT HONESTY RULE:
These seeded baseline templates are marked `is_verified_official = False` and
`source_status = "template_verify_with_official_pdf"`. They are NEVER treated
as official signed policy wording PDFs, and users can upload their own
official policy PDFs to override/verify exact clauses for their plan.
"""

from __future__ import annotations

import json
from sqlalchemy.orm import Session

from ..models.db_models import (
    InsuranceProduct,
    InsuranceProvider,
    PolicyClauseRecord,
    PolicyVersion,
)


SEED_PROVIDERS = [
    {
        "code": "jubilee_life",
        "name": "Jubilee Life Insurance",
        "provider_type": "Life & Health Takaful/Insurance",
        "official_website": "https://www.jubileelife.com",
        "is_priority": True,
        "products": [
            {
                "name": "Jubilee Family Health Shield (Gold)",
                "plan_tier": "Gold",
                "claim_types_supported": "hospital,opd,dental",
                "notes": "Baseline reference template for Jubilee Life Gold inpatient/OPD coverage. Upload official policy wording PDF for binding clause verification.",
                "version_label": "2026.1-ref",
                "effective_date": "2026-01-01",
                "max_room_rent_per_day": 10000.0,
                "annual_limit": 500000.0,
                "required_documents": ["hospital_bill", "discharge_summary"],
                "exclusions": ["cosmetic surgery", "comfort kit", "attendant meals", "vitamin supplements", "experimental treatment"],
                "clauses": [
                    (
                        "JLI-1.1",
                        "Room Rent & Board Limit",
                        "Maximum eligible room rent under the Jubilee Family Health Shield (Gold) baseline template is PKR 10,000 per day for a semi-private room. Excess room rent charges are payable by the policyholder.",
                        1,
                        "room_rent",
                    ),
                    (
                        "JLI-2.1",
                        "Required Claim Documentation",
                        "In-patient hospitalization claims must include an itemized Hospital Bill and a signed Discharge Summary stating admission date, discharge date, diagnosis, and treatment performed.",
                        2,
                        "documentation",
                    ),
                    (
                        "JLI-3.1",
                        "Standard Exclusions",
                        "Excluded expenses include cosmetic surgery, personal comfort kits, attendant meals, non-prescribed vitamin supplements, and experimental treatments.",
                        3,
                        "exclusions",
                    ),
                ],
            },
            {
                "name": "Jubilee Individual Health Care (Silver)",
                "plan_tier": "Silver",
                "claim_types_supported": "hospital,opd",
                "notes": "Baseline reference template for Jubilee Individual Silver coverage.",
                "version_label": "2026.1-ref",
                "effective_date": "2026-01-01",
                "max_room_rent_per_day": 8000.0,
                "annual_limit": 300000.0,
                "required_documents": ["hospital_bill", "discharge_summary"],
                "exclusions": ["cosmetic surgery", "dental implants", "comfort kit", "vitamin supplements"],
                "clauses": [
                    (
                        "JLI-S-1.1",
                        "Room Rent Limit (Silver)",
                        "Maximum eligible room rent is PKR 8,000 per day for standard/general ward accommodation.",
                        1,
                        "room_rent",
                    ),
                    (
                        "JLI-S-2.1",
                        "Required Claim Documents",
                        "Itemized Hospital Bill and Discharge Summary are required for all inpatient reimbursements.",
                        2,
                        "documentation",
                    ),
                ],
            },
        ],
    },
    {
        "code": "jubilee_general",
        "name": "Jubilee General Insurance",
        "provider_type": "General & Health Insurance",
        "official_website": "https://www.jubileegeneral.com.pk",
        "is_priority": True,
        "products": [
            {
                "name": "Jubilee General Group Health Plan",
                "plan_tier": "Corporate",
                "claim_types_supported": "hospital,opd,dental",
                "notes": "Baseline template for corporate health insurance plans. Upload employer policy schedule PDF to confirm exact limits.",
                "version_label": "2026.1-ref",
                "effective_date": "2026-01-01",
                "max_room_rent_per_day": 12000.0,
                "annual_limit": 600000.0,
                "required_documents": ["hospital_bill", "discharge_summary"],
                "exclusions": ["cosmetic surgery", "comfort kit", "attendant meals"],
                "clauses": [
                    (
                        "JGI-1.1",
                        "Corporate Room Entitlement",
                        "Semi-private room entitlement capped at PKR 12,000 per day unless upgraded on employer schedule.",
                        1,
                        "room_rent",
                    ),
                    (
                        "JGI-2.1",
                        "Discharge Summary Requirement",
                        "All inpatient claims require a signed hospital discharge summary and itemized final invoice.",
                        2,
                        "documentation",
                    ),
                ],
            },
        ],
    },
    {
        "code": "efu_life",
        "name": "EFU Life Assurance",
        "provider_type": "Life & Health Assurance",
        "official_website": "https://www.efulife.com",
        "is_priority": False,
        "products": [
            {
                "name": "EFU Life Hemayah Health Plan",
                "plan_tier": "Standard",
                "claim_types_supported": "hospital,opd",
                "notes": "Baseline reference template for EFU Life. Verify against your official policy wording.",
                "version_label": "2026.1-ref",
                "effective_date": "2026-01-01",
                "max_room_rent_per_day": 10000.0,
                "annual_limit": 450000.0,
                "required_documents": ["hospital_bill", "discharge_summary"],
                "exclusions": ["cosmetic surgery", "comfort kit", "non-medical consumables"],
                "clauses": [
                    (
                        "EFU-L-1.1",
                        "Room Rent Sub-limit",
                        "In-patient room charges are capped at PKR 10,000 per day under the baseline EFU Life template.",
                        1,
                        "room_rent",
                    ),
                    (
                        "EFU-L-2.1",
                        "Supporting Evidence",
                        "Hospital bill and signed discharge summary are required prior to claim assessment.",
                        2,
                        "documentation",
                    ),
                ],
            },
        ],
    },
    {
        "code": "efu_general",
        "name": "EFU General Insurance",
        "provider_type": "General & Health Insurance",
        "official_website": "https://www.efuinsurance.com",
        "is_priority": False,
        "products": [
            {
                "name": "EFU General Comprehensive Health",
                "plan_tier": "Comprehensive",
                "claim_types_supported": "hospital,opd,dental",
                "notes": "Baseline reference template for EFU General.",
                "version_label": "2026.1-ref",
                "effective_date": "2026-01-01",
                "max_room_rent_per_day": 12000.0,
                "annual_limit": 500000.0,
                "required_documents": ["hospital_bill", "discharge_summary"],
                "exclusions": ["cosmetic surgery", "attendant meals", "comfort kit"],
                "clauses": [
                    (
                        "EFU-G-1.1",
                        "Room Rent Limit",
                        "Room and board capped at PKR 12,000 per day under the EFU General baseline template.",
                        1,
                        "room_rent",
                    ),
                ],
            },
        ],
    },
    {
        "code": "adamjee",
        "name": "Adamjee Insurance",
        "provider_type": "General & Health Insurance",
        "official_website": "https://www.adamjeeinsurance.com",
        "is_priority": False,
        "products": [
            {
                "name": "Adamjee Sehat Shield",
                "plan_tier": "Standard",
                "claim_types_supported": "hospital,opd",
                "notes": "Baseline reference template for Adamjee Insurance.",
                "version_label": "2026.1-ref",
                "effective_date": "2026-01-01",
                "max_room_rent_per_day": 10000.0,
                "annual_limit": 400000.0,
                "required_documents": ["hospital_bill", "discharge_summary"],
                "exclusions": ["cosmetic surgery", "comfort kit"],
                "clauses": [
                    (
                        "ADM-1.1",
                        "Room Rent Cap",
                        "Standard room rent capped at PKR 10,000 per day.",
                        1,
                        "room_rent",
                    ),
                ],
            },
        ],
    },
    {
        "code": "igi_general",
        "name": "IGI General Insurance",
        "provider_type": "General & Health Insurance",
        "official_website": "https://www.igiinsurance.com.pk",
        "is_priority": False,
        "products": [
            {
                "name": "IGI Health Sure",
                "plan_tier": "Standard",
                "claim_types_supported": "hospital,opd,dental",
                "notes": "Baseline reference template for IGI General Insurance.",
                "version_label": "2026.1-ref",
                "effective_date": "2026-01-01",
                "max_room_rent_per_day": 10000.0,
                "annual_limit": 450000.0,
                "required_documents": ["hospital_bill", "discharge_summary"],
                "exclusions": ["cosmetic surgery", "comfort kit", "vitamin supplements"],
                "clauses": [
                    (
                        "IGI-1.1",
                        "Room Rent Limit",
                        "Eligible room rent capped at PKR 10,000 per day.",
                        1,
                        "room_rent",
                    ),
                ],
            },
        ],
    },
    {
        "code": "state_life",
        "name": "State Life Insurance Corporation of Pakistan",
        "provider_type": "Public Sector Insurer",
        "official_website": "https://www.statelife.com.pk",
        "is_priority": False,
        "products": [
            {
                "name": "State Life Group / Sehat Health Plan",
                "plan_tier": "Public/Group",
                "claim_types_supported": "hospital",
                "notes": "Baseline reference template for State Life inpatient coverage. Upload your official policy card/booklet for exact provincial limits.",
                "version_label": "2026.1-ref",
                "effective_date": "2026-01-01",
                "max_room_rent_per_day": 7500.0,
                "annual_limit": 400000.0,
                "required_documents": ["hospital_bill", "discharge_summary"],
                "exclusions": ["cosmetic surgery", "non-medical consumables", "attendant meals"],
                "clauses": [
                    (
                        "SLIC-1.1",
                        "In-Patient Room Allowance",
                        "General/semi-private ward allowance capped at PKR 7,500 per day under baseline template.",
                        1,
                        "room_rent",
                    ),
                    (
                        "SLIC-2.1",
                        "Hospitalization Documentation",
                        "Final itemized bill and discharge summary are mandatory for claim verification.",
                        2,
                        "documentation",
                    ),
                ],
            },
        ],
    },
]


def seed_pakistan_policy_kb(db: Session) -> None:
    """Idempotently seed Pakistani insurers, products, and baseline clauses."""
    existing_count = db.query(InsuranceProvider).count()
    if existing_count > 0:
        return

    for prov in SEED_PROVIDERS:
        provider = InsuranceProvider(
            code=prov["code"],
            name=prov["name"],
            provider_type=prov["provider_type"],
            official_website=prov["official_website"],
            is_priority=prov["is_priority"],
        )
        db.add(provider)
        db.flush()

        for prod in prov["products"]:
            product = InsuranceProduct(
                provider_id=provider.id,
                name=prod["name"],
                plan_tier=prod["plan_tier"],
                claim_types_supported=prod["claim_types_supported"],
                source_status="template_verify_with_official_pdf",
                source_url=prov["official_website"],
                notes=prod["notes"],
            )
            db.add(product)
            db.flush()

            version = PolicyVersion(
                product_id=product.id,
                version_label=prod["version_label"],
                effective_date=prod["effective_date"],
                max_room_rent_per_day=prod["max_room_rent_per_day"],
                annual_limit=prod["annual_limit"],
                required_documents_json=json.dumps(prod["required_documents"]),
                exclusions_json=json.dumps(prod["exclusions"]),
                is_verified_official=False,
                source_document_title=f"{prod['name']} (Baseline Reference Template)",
            )
            db.add(version)
            db.flush()

            for clause_id, heading, text, page_no, cat in prod["clauses"]:
                db.add(
                    PolicyClauseRecord(
                        policy_version_id=version.id,
                        clause_id=clause_id,
                        heading=heading,
                        text=text,
                        page_number=page_no,
                        category=cat,
                    )
                )

    db.commit()
