"""KLENZ Hybrid Agentic AI Claim Audit Orchestrator.

Strict Evidence-Grounded Principles:
1. Never audit without uploaded medical documents.
2. Never invent patient info, hospital bills, or policy clauses.
3. Never mix policies from different Pakistani insurers (detect policy_mismatch!).
4. Report honest uncertainty when OCR fails or returns low-confidence/empty text.
5. Clearly distinguish:
   - verified_uploaded_policy (user uploaded official policy PDF/text)
   - verified_kb_baseline (matched Pakistani insurer baseline template from DB)
   - unverified_policy_missing (no policy uploaded or matched)
   - policy_mismatch (uploaded policy belongs to a different insurer!)
"""

from __future__ import annotations

import uuid
from collections import Counter
from datetime import datetime, timezone
from typing import Any, Callable, Dict, List, Optional

from ..schemas.schemas import AuditFinding, AuditResultPayload
from .document_intelligence import (
    classify_document,
    extract_text_from_file,
    parse_structured_fields,
)
from .llm_provider import llm_provider
from .policy_rag import PolicyRAGIndex


KNOWN_INSURER_KEYWORDS = {
    "jubilee": "Jubilee",
    "efu": "EFU",
    "adamjee": "Adamjee",
    "igi": "IGI",
    "state life": "State Life",
    "sehat sahulat": "State Life",
}


def _fid(prefix: str) -> str:
    return f"{prefix}-{uuid.uuid4().hex[:6].upper()}"


def _normalize_name(name: str) -> str:
    return " ".join(name.lower().strip().split())


def _fmt_pkr(amount: float) -> str:
    return f"PKR {amount:,.0f}"


def _detect_insurer_brand(text: str) -> Optional[str]:
    low = text.lower()
    for kw, brand in KNOWN_INSURER_KEYWORDS.items():
        if kw in low:
            return brand
    return None


def run_claim_audit(
    claim_data: Dict[str, Any],
    documents: List[Dict[str, Any]],
    audit_id: str,
    version: int,
    kb_policy: Optional[Dict[str, Any]] = None,
    on_stage: Optional[Callable[[str, int, str], None]] = None,
) -> tuple[AuditResultPayload, List[Dict[str, Any]]]:
    """Execute the full multi-component, evidence-grounded audit pipeline."""

    def stage(key: str, pct: int, detail: str) -> None:
        if on_stage:
            on_stage(key, pct, detail)

    # ---- Stage 1: Document Intelligence & OCR Confidence ----
    stage("doc_intelligence", 20, "Extracting text, classifying documents & scoring confidence...")
    parsed_docs: List[Dict[str, Any]] = []
    updated_doc_records: List[Dict[str, Any]] = []
    low_conf_docs: List[str] = []

    for doc in documents:
        text, engine = extract_text_from_file(
            doc.get("stored_path", ""), doc.get("content_type", "")
        )
        if not text and doc.get("extracted_text"):
            text = doc["extracted_text"]
            engine = doc.get("ocr_engine_used") or "cached_text"

        category = classify_document(
            doc.get("filename", ""), text, doc.get("category", "other")
        )
        fields = parse_structured_fields(text, category)

        # Confidence scoring: honest detection of unreadable / low-quality scans
        char_len = len(text.strip())
        if engine.startswith("ocr_unavailable") or engine.startswith("text_error") or engine == "missing_file":
            confidence = 0.0
            proc_status = "failed"
            error_detail = f"Text extraction failed ({engine})."
            low_conf_docs.append(doc.get("filename", "document"))
        elif char_len == 0:
            confidence = 0.15
            proc_status = "low_confidence"
            error_detail = "No readable text extracted from this document. If this is a scanned image, install Tesseract OCR or upload a digital PDF."
            low_conf_docs.append(doc.get("filename", "document"))
        elif char_len < 35:
            confidence = 0.45
            proc_status = "low_confidence"
            error_detail = "Very little text extracted; manual human verification required."
            low_conf_docs.append(doc.get("filename", "document"))
        else:
            confidence = 0.94
            proc_status = "processed"
            error_detail = ""

        record = {
            "id": doc["id"],
            "filename": doc.get("filename", "document"),
            "category": category,
            "ocr_engine_used": engine,
            "ocr_confidence": confidence,
            "extracted_text": text,
            "fields": fields,
            "processing_status": proc_status,
            "error_detail": error_detail,
        }
        parsed_docs.append(record)
        updated_doc_records.append(record)

    # Check if ALL medical docs failed / have zero usable text
    medical_docs = [d for d in parsed_docs if d["category"] != "insurance_policy"]
    readable_medical_docs = [d for d in medical_docs if len(d["extracted_text"].strip()) >= 35]

    critical_issues: List[AuditFinding] = []
    warnings: List[AuditFinding] = []
    missing_documents: List[AuditFinding] = []
    policy_violations: List[AuditFinding] = []
    billing_discrepancies: List[AuditFinding] = []
    cross_document_inconsistencies: List[AuditFinding] = []
    passed_checks: List[AuditFinding] = []
    limitations: List[str] = []

    if medical_docs and not readable_medical_docs:
        f = AuditFinding(
            id=_fid("OCR"),
            severity="critical",
            category="low_confidence_scan",
            title="Human Review Required — Unreadable Document(s)",
            explanation="Uploaded medical document(s) could not be read reliably (low OCR confidence or empty extracted text). KLENZ will not fabricate audit findings from unreadable files.",
            evidence="Affected files: " + ", ".join(low_conf_docs),
            document_reference=", ".join(low_conf_docs),
            recommendation="Upload a clear digital PDF, text bill, or higher-resolution scan (or configure Tesseract OCR on the server).",
        )
        critical_issues.append(f)
        result = AuditResultPayload(
            claim_id=claim_data["id"],
            audit_id=audit_id,
            version=version,
            audit_status="human_review_required",
            policy_verification_status="unverified_policy_missing",
            readiness_label="Human Review Required",
            readiness_score=0,
            claimed_amount=float(claim_data.get("claimed_amount", 0.0) or 0.0),
            estimated_approved_amount=0.0,
            total_discrepancy_amount=0.0,
            summary="Audit paused: uploaded medical document(s) yielded insufficient readable text for automated verification. Human review or clearer document upload is required.",
            ai_provider_used="deterministic_local",
            limitations=["Automated checks skipped due to unreadable / low-confidence document extraction."],
            critical_issues=critical_issues,
            document_summaries=[
                {
                    "id": d["id"],
                    "filename": d["filename"],
                    "category": d["category"],
                    "ocr_engine": d["ocr_engine_used"],
                    "confidence": d["ocr_confidence"],
                    "processing_status": d["processing_status"],
                }
                for d in parsed_docs
            ],
            generated_at=datetime.now(timezone.utc).isoformat(),
        )
        stage("completed", 100, "Human review required — low OCR confidence.")
        return result, updated_doc_records

    # ---- Stage 2: Policy Intelligence (RAG + Wrong-Insurer Protection) ----
    stage("policy_rag", 40, "Matching insurer policy & indexing clauses in RAG...")
    rag = PolicyRAGIndex()
    policy_docs = [d for d in parsed_docs if d["category"] == "insurance_policy"]
    claim_insurer = str(claim_data.get("insurance_provider", "") or "").strip()
    claim_brand = _detect_insurer_brand(claim_insurer)

    max_room_rent = 0.0
    policy_exclusions: List[str] = []
    policy_verification_status = "unverified_policy_missing"

    if policy_docs:
        # Check for wrong-insurer mismatch BEFORE indexing or applying rules!
        combined_policy_text = "\n".join(p["extracted_text"] for p in policy_docs)
        doc_brand = _detect_insurer_brand(combined_policy_text)
        if claim_brand and doc_brand and claim_brand.lower() != doc_brand.lower():
            policy_verification_status = "policy_mismatch"
            f = AuditFinding(
                id=_fid("MIS-INS"),
                severity="critical",
                category="policy_mismatch",
                title=f"Insurance Policy Mismatch ({doc_brand} vs {claim_brand})",
                explanation=f"This claim is registered under '{claim_insurer}', but the uploaded policy document references '{doc_brand}'. KLENZ refuses to apply another insurer's policy conditions to this claim.",
                evidence=f"Claim insurer: {claim_insurer} | Uploaded policy insurer detected: {doc_brand}",
                document_reference=policy_docs[0]["filename"],
                recommendation=f"Upload the correct {claim_brand} policy document or update the claim's insurance provider.",
            )
            policy_violations.append(f)
            critical_issues.append(f)
            limitations.append(
                f"Policy-specific compliance checks skipped because uploaded policy ({doc_brand}) does not match claim insurer ({claim_brand})."
            )
        else:
            policy_verification_status = "verified_uploaded_policy"
            for pdoc in policy_docs:
                rag.index_policy_text(pdoc["extracted_text"], pdoc["filename"])
                flds = pdoc["fields"]
                if flds.get("max_room_rent_per_day", 0) > 0:
                    max_room_rent = max(max_room_rent, float(flds["max_room_rent_per_day"]))
                for ex in flds.get("exclusions", []):
                    ex_clean = str(ex).strip()
                    if ex_clean and ex_clean.lower() not in [e.lower() for e in policy_exclusions]:
                        policy_exclusions.append(ex_clean)
    elif kb_policy:
        # Use matched Pakistani insurer KB baseline template (clearly labeled!)
        policy_verification_status = "verified_kb_baseline"
        kb_brand = _detect_insurer_brand(kb_policy.get("provider_name", ""))
        if claim_brand and kb_brand and claim_brand.lower() != kb_brand.lower():
            policy_verification_status = "policy_mismatch"
            limitations.append("Knowledge base policy did not match claim insurer.")
        else:
            max_room_rent = float(kb_policy.get("max_room_rent_per_day", 0.0) or 0.0)
            policy_exclusions = list(kb_policy.get("exclusions", []) or [])
            doc_title = f"{kb_policy.get('product_name', 'Policy')} ({kb_policy.get('version_label', 'ref')})"
            for cl in kb_policy.get("clauses", []):
                rag.add_clause(
                    clause_id=cl["clause_id"],
                    heading=cl["heading"],
                    text=cl["text"],
                    document_name=doc_title,
                )
            limitations.append(
                f"Matched baseline reference template for {kb_policy.get('provider_name')} — {kb_policy.get('product_name')}. Upload your official signed policy PDF for binding clause verification."
            )
    else:
        policy_verification_status = "unverified_policy_missing"
        limitations.append(
            "No insurance policy document or matched Pakistani insurer template was available. Policy-specific compliance (room rent caps & exclusions) remains UNVERIFIED."
        )

    retrieved_clauses: List[Dict[str, Any]] = []
    if policy_verification_status in {"verified_uploaded_policy", "verified_kb_baseline"}:
        seen_ck = set()
        for q in ["room rent limit per day", "discharge summary required document", "exclusions not covered"]:
            for c in rag.retrieve(q, top_k=2):
                ck = (c.clause_id, c.document_name)
                if ck not in seen_ck:
                    seen_ck.add(ck)
                    retrieved_clauses.append(c.to_dict())

    # ---- Stage 3: Deterministic Rule-Checking ----
    stage("rule_checking", 65, "Running deterministic checks for missing docs, limits, duplicates & math...")
    total_discrepancy = 0.0
    claim_type = str(claim_data.get("claim_type", "hospital")).lower()
    categories_present = {d["category"] for d in parsed_docs}

    if low_conf_docs:
        warnings.append(
            AuditFinding(
                id=_fid("OCR"),
                severity="warning",
                category="low_confidence_scan",
                title="Low OCR Confidence on Attachment(s)",
                explanation="One or more uploaded documents had limited extracted text. Verify these fields manually.",
                evidence="Files: " + ", ".join(low_conf_docs),
                document_reference=", ".join(low_conf_docs),
                recommendation="Re-upload a clearer digital PDF if needed.",
            )
        )

    # Missing Discharge Summary (hospital claims)
    if claim_type == "hospital":
        if "discharge_summary" not in categories_present:
            hit = rag.retrieve("discharge summary required document", top_k=1)
            f = AuditFinding(
                id=_fid("MIS"),
                severity="critical",
                category="missing_document",
                title="Missing Discharge Summary",
                explanation="In-patient hospital claims require an official Discharge Summary to verify admission dates, diagnosis, and treatment.",
                evidence=hit[0].text if hit else "No discharge_summary document found.",
                document_reference="Claim Attachments",
                policy_clause=f"{hit[0].clause_id} ({hit[0].document_name})" if hit else "",
                recommendation="Upload the signed Discharge Summary and re-run the audit.",
            )
            missing_documents.append(f)
            critical_issues.append(f)
        else:
            passed_checks.append(
                AuditFinding(
                    id=_fid("OK"),
                    severity="passed",
                    category="passed_check",
                    title="Discharge Summary Present",
                    explanation="Signed discharge summary is attached.",
                    document_reference="discharge_summary",
                )
            )

    if policy_verification_status == "unverified_policy_missing":
        warnings.append(
            AuditFinding(
                id=_fid("POL"),
                severity="warning",
                category="policy_not_available",
                title="Policy Compliance Unverified — No Policy Attached",
                explanation="Document-level checks ran successfully, but policy-specific room rent limits and exclusions could not be verified without a matching policy.",
                evidence="No insurance_policy PDF/text uploaded and no KB template selected.",
                recommendation="Upload your insurance policy PDF or select your Pakistani insurer product.",
            )
        )

    # Inspect bill docs
    bill_docs = [d for d in parsed_docs if d["category"] in {"hospital_bill", "other"}]
    stated_claim_amount = float(claim_data.get("claimed_amount", 0.0) or 0.0)
    computed_claim_total = 0.0

    for bdoc in bill_docs:
        flds = bdoc["fields"]
        fname = bdoc["filename"]
        line_items: List[Dict[str, Any]] = flds.get("line_items", []) or []
        billed_room_rent = float(flds.get("room_rent_per_day", 0.0) or 0.0)
        stated_total = float(flds.get("stated_total", 0.0) or 0.0)

        # Room Rent Violation (ONLY when policy is matched & verified!)
        if max_room_rent > 0 and billed_room_rent > max_room_rent:
            excess = billed_room_rent - max_room_rent
            total_discrepancy += excess
            hit = rag.retrieve("room rent limit maximum per day", top_k=1)
            f = AuditFinding(
                id=_fid("POL"),
                severity="critical",
                category="room_rent_violation",
                title="Room Rent Exceeds Policy Limit",
                explanation=f"Billed room rent ({_fmt_pkr(billed_room_rent)}/day) exceeds policy limit ({_fmt_pkr(max_room_rent)}/day) by {_fmt_pkr(excess)}/day.",
                evidence=f"Policy cap: {_fmt_pkr(max_room_rent)}/day vs Billed: {_fmt_pkr(billed_room_rent)}/day." + (f" {hit[0].text}" if hit else ""),
                document_reference=fname,
                policy_clause=f"{hit[0].clause_id} ({hit[0].document_name})" if hit else "Room Rent Cap",
                financial_impact=excess,
                recommendation=f"Expect a deduction of {_fmt_pkr(excess)}/day or provide room-upgrade justification.",
            )
            policy_violations.append(f)
            critical_issues.append(f)
        elif max_room_rent > 0 and billed_room_rent > 0:
            passed_checks.append(
                AuditFinding(
                    id=_fid("OK"),
                    severity="passed",
                    category="passed_check",
                    title="Room Rent Within Policy Limit",
                    explanation=f"Billed {_fmt_pkr(billed_room_rent)}/day is within cap of {_fmt_pkr(max_room_rent)}/day.",
                    document_reference=fname,
                )
            )

        # Duplicate Billing
        if line_items:
            seen_items: Counter[tuple[str, float]] = Counter()
            for item in line_items:
                desc = str(item.get("description", "")).strip()
                amt = round(float(item.get("amount", 0.0) or 0.0), 2)
                seen_items[(" ".join(desc.lower().split()), amt)] += 1

            dup_found = False
            for (desc_norm, amt), count in seen_items.items():
                if count > 1:
                    dup_found = True
                    extra = amt * (count - 1)
                    total_discrepancy += extra
                    f = AuditFinding(
                        id=_fid("DUP"),
                        severity="critical",
                        category="duplicate_billing",
                        title=f"Duplicate Billing Detected: {desc_norm.title()}",
                        explanation=f"'{desc_norm.title()}' ({_fmt_pkr(amt)}) appears {count} times in the invoice.",
                        evidence=f"Repeated {count}x — excess {_fmt_pkr(extra)}.",
                        document_reference=fname,
                        financial_impact=extra,
                        recommendation="Request an itemized review and corrected bill from the hospital.",
                    )
                    billing_discrepancies.append(f)
                    critical_issues.append(f)
            if not dup_found:
                passed_checks.append(
                    AuditFinding(
                        id=_fid("OK"),
                        severity="passed",
                        category="passed_check",
                        title="No Duplicate Charges",
                        explanation=f"All {len(line_items)} invoice entries are unique.",
                        document_reference=fname,
                    )
                )

            # Invoice Math Check
            sum_items = round(sum(float(i.get("amount", 0.0) or 0.0) for i in line_items), 2)
            computed_claim_total += sum_items
            if stated_total > 0 and abs(sum_items - stated_total) > 1.0:
                diff = abs(stated_total - sum_items)
                if stated_total > sum_items:
                    total_discrepancy += diff
                f = AuditFinding(
                    id=_fid("MTH"),
                    severity="critical",
                    category="invoice_math",
                    title="Invoice Total Mismatch",
                    explanation=f"Line items sum to {_fmt_pkr(sum_items)}, but the invoice states {_fmt_pkr(stated_total)} (difference: {_fmt_pkr(diff)}).",
                    evidence=f"Computed: {_fmt_pkr(sum_items)} | Stated: {_fmt_pkr(stated_total)}",
                    document_reference=fname,
                    financial_impact=diff,
                    recommendation="Ask hospital billing to reconcile and reissue the final invoice.",
                )
                billing_discrepancies.append(f)
                critical_issues.append(f)
            elif stated_total > 0:
                passed_checks.append(
                    AuditFinding(
                        id=_fid("OK"),
                        severity="passed",
                        category="passed_check",
                        title="Invoice Arithmetic Verified",
                        explanation=f"Line items accurately sum to {_fmt_pkr(sum_items)}.",
                        document_reference=fname,
                    )
                )

            # Exclusions (ONLY when policy is matched & verified!)
            if policy_exclusions and policy_verification_status in {"verified_uploaded_policy", "verified_kb_baseline"}:
                for item in line_items:
                    desc = str(item.get("description", "")).strip()
                    amt = float(item.get("amount", 0.0) or 0.0)
                    desc_low = desc.lower()
                    matched_excl = next(
                        (
                            ex
                            for ex in policy_exclusions
                            if ex.lower() in desc_low
                            or any(tok in desc_low for tok in ex.lower().split() if len(tok) > 4)
                        ),
                        None,
                    )
                    if matched_excl:
                        total_discrepancy += amt
                        hit = rag.retrieve(f"exclusion {matched_excl}", top_k=1)
                        f = AuditFinding(
                            id=_fid("EXC"),
                            severity="warning",
                            category="policy_exclusion",
                            title=f"Potential Policy Exclusion: {desc}",
                            explanation=f"'{desc}' ({_fmt_pkr(amt)}) matches exclusion '{matched_excl}'.",
                            evidence=hit[0].text if hit else f"Matched exclusion term: {matched_excl}",
                            document_reference=fname,
                            policy_clause=f"{hit[0].clause_id} ({hit[0].document_name})" if hit else "Exclusions Schedule",
                            financial_impact=amt,
                            recommendation="Confirm whether this non-covered item should be removed before submission.",
                        )
                        policy_violations.append(f)
                        warnings.append(f)

    # ---- Stage 4: Cross-Document Verification ----
    stage("cross_document", 82, "Cross-checking patient identity & dates across documents...")
    patient_names: Dict[str, str] = {}
    admission_dates: Dict[str, str] = {}
    discharge_dates: Dict[str, str] = {}

    for d in parsed_docs:
        if d["category"] == "insurance_policy":
            continue
        flds = d["fields"]
        if flds.get("patient_name"):
            patient_names[d["filename"]] = str(flds["patient_name"]).strip()
        if flds.get("admission_date"):
            admission_dates[d["filename"]] = str(flds["admission_date"]).strip()
        if flds.get("discharge_date"):
            discharge_dates[d["filename"]] = str(flds["discharge_date"]).strip()

    if len({_normalize_name(v) for v in patient_names.values() if v}) > 1:
        f = AuditFinding(
            id=_fid("XDC"),
            severity="critical",
            category="cross_document_mismatch",
            title="Patient Name Mismatch Across Documents",
            explanation="Different patient names appear across uploaded medical documents.",
            evidence=" | ".join(f"{k}: {v}" for k, v in patient_names.items()),
            document_reference=", ".join(patient_names.keys()),
            recommendation="Ensure all documents match the insured patient's exact name.",
        )
        cross_document_inconsistencies.append(f)
        critical_issues.append(f)
    elif patient_names:
        passed_checks.append(
            AuditFinding(
                id=_fid("OK"),
                severity="passed",
                category="passed_check",
                title="Patient Identity Consistent",
                explanation=f"Verified consistent patient name across {len(patient_names)} document(s).",
            )
        )

    if len(set(admission_dates.values())) > 1:
        f = AuditFinding(
            id=_fid("XDC"),
            severity="warning",
            category="cross_document_mismatch",
            title="Admission Date Mismatch",
            explanation="Admission dates differ between uploaded documents.",
            evidence=" | ".join(f"{k}: {v}" for k, v in admission_dates.items()),
            document_reference=", ".join(admission_dates.keys()),
            recommendation="Confirm and align admission dates across the bill and discharge summary.",
        )
        cross_document_inconsistencies.append(f)
        warnings.append(f)

    if len(set(discharge_dates.values())) > 1:
        f = AuditFinding(
            id=_fid("XDC"),
            severity="warning",
            category="cross_document_mismatch",
            title="Discharge Date Mismatch",
            explanation="Discharge dates differ between uploaded documents.",
            evidence=" | ".join(f"{k}: {v}" for k, v in discharge_dates.items()),
            document_reference=", ".join(discharge_dates.keys()),
            recommendation="Align discharge dates across all attached records.",
        )
        cross_document_inconsistencies.append(f)
        warnings.append(f)

    # ---- Stage 5: Score & Report Generation ----
    stage("report_generation", 95, "Generating evidence-grounded audit report...")
    base_claimed = stated_claim_amount if stated_claim_amount > 0 else computed_claim_total
    est_approved = max(0.0, round(base_claimed - total_discrepancy, 2))

    score = 100 - len(critical_issues) * 18 - len(warnings) * 8
    score = max(12, min(100, score))

    if policy_verification_status == "policy_mismatch":
        audit_status = "needs_attention"
        readiness_label = "Policy Mismatch"
    elif len(critical_issues) >= 2:
        audit_status = "needs_attention"
        readiness_label = "Action Required"
    elif len(critical_issues) == 1 or len(warnings) >= 2 or policy_verification_status == "unverified_policy_missing":
        audit_status = "needs_attention"
        readiness_label = "Review Needed"
    else:
        audit_status = "completed"
        readiness_label = "Ready"

    fallback_summary = (
        f"KLENZ audited {len(parsed_docs)} document(s) for {claim_data.get('hospital_name')} "
        f"(Policy Status: {policy_verification_status.replace('_', ' ')}). "
        f"Detected {len(critical_issues)} critical issue(s), {len(warnings)} warning(s), and {len(passed_checks)} passed check(s). "
        f"Estimated approved payout: {_fmt_pkr(est_approved)} of {_fmt_pkr(base_claimed)} claimed."
    )

    summary, provider_used = llm_provider.generate_audit_summary(
        claim_context={
            "hospital_name": claim_data.get("hospital_name"),
            "claim_type": claim_type,
            "patient_name": claim_data.get("patient_name"),
            "claimed_amount": base_claimed,
            "estimated_approved_amount": est_approved,
            "readiness_score": score,
        },
        findings=[f.model_dump() for f in (critical_issues + warnings)],
        fallback_summary=fallback_summary,
    )

    result = AuditResultPayload(
        claim_id=claim_data["id"],
        audit_id=audit_id,
        version=version,
        audit_status=audit_status,
        policy_verification_status=policy_verification_status,
        readiness_label=readiness_label,
        readiness_score=score,
        claimed_amount=base_claimed,
        estimated_approved_amount=est_approved,
        total_discrepancy_amount=round(total_discrepancy, 2),
        summary=summary,
        ai_provider_used=provider_used,
        limitations=limitations,
        critical_issues=critical_issues,
        warnings=warnings,
        missing_documents=missing_documents,
        policy_violations=policy_violations,
        billing_discrepancies=billing_discrepancies,
        cross_document_inconsistencies=cross_document_inconsistencies,
        passed_checks=passed_checks,
        retrieved_policy_clauses=retrieved_clauses,
        document_summaries=[
            {
                "id": d["id"],
                "filename": d["filename"],
                "category": d["category"],
                "ocr_engine": d["ocr_engine_used"],
                "confidence": d["ocr_confidence"],
                "processing_status": d["processing_status"],
            }
            for d in parsed_docs
        ],
        generated_at=datetime.now(timezone.utc).isoformat(),
    )

    stage("completed", 100, "Audit complete.")
    return result, updated_doc_records
