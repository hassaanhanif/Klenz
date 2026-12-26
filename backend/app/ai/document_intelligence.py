"""Document Intelligence & OCR Extraction Service.

Supports:
- Plain text / Markdown / JSON medical documents (for fast testing & digital exports)
- PDF text extraction via pypdf
- Image OCR via pytesseract (optional, when Tesseract binary & pytesseract are installed)
- Automatic document classification
- Deterministic extraction of patient name, dates, hospital, room rent, line items, and stated total
"""

from __future__ import annotations

import json
import re
from pathlib import Path
from typing import Any, Dict, List, Tuple

from pypdf import PdfReader

from ..config import settings


def extract_text_from_file(file_path: str, content_type: str = "") -> Tuple[str, str]:
    """Return (extracted_text, engine_used)."""
    path = Path(file_path)
    if not path.exists():
        return "", "missing_file"

    suffix = path.suffix.lower()

    # 1. Plain text / JSON / CSV
    if suffix in {".txt", ".md", ".csv", ".json"} or content_type.startswith("text/"):
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
            return text.strip(), "text_reader"
        except Exception as exc:
            return f"", f"text_error:{exc}"

    # 2. PDF via pypdf
    if suffix == ".pdf" or "pdf" in content_type:
        try:
            reader = PdfReader(str(path))
            pages = []
            for idx, page in enumerate(reader.pages):
                page_txt = page.extract_text() or ""
                if page_txt.strip():
                    pages.append(f"--- Page {idx + 1} ---\n{page_txt.strip()}")
            combined = "\n\n".join(pages).strip()
            if combined:
                return combined, "pypdf"
        except Exception:
            pass

    # 3. Image OCR via optional pytesseract
    if suffix in {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".tiff"} or content_type.startswith("image/"):
        if settings.ocr_engine in {"auto", "tesseract"}:
            try:
                import pytesseract  # type: ignore
                from PIL import Image  # type: ignore

                if settings.tesseract_cmd:
                    pytesseract.pytesseract.tesseract_cmd = settings.tesseract_cmd
                img = Image.open(path)
                text = pytesseract.image_to_string(img) or ""
                return text.strip(), "tesseract"
            except Exception:
                return (
                    "",
                    "ocr_unavailable_install_tesseract_and_pytesseract",
                )

    return "", "unsupported_or_empty"


def classify_document(filename: str, text: str, provided_category: str = "other") -> str:
    """Classify document type using filename + extracted text."""
    valid = {
        "hospital_bill",
        "discharge_summary",
        "doctor_notes",
        "prescription",
        "diagnostic_report",
        "lab_report",
        "insurance_policy",
        "other",
    }
    if provided_category in valid and provided_category != "other":
        return provided_category

    haystack = f"{filename}\n{text}".lower()
    if any(k in haystack for k in ["insurance policy", "policy schedule", "exclusions", "coverage limit", "room rent limit"]):
        return "insurance_policy"
    if any(k in haystack for k in ["discharge summary", "date of discharge", "condition on discharge", "admitted on"]):
        return "discharge_summary"
    if any(k in haystack for k in ["invoice", "hospital bill", "total amount", "line items", "room rent", "billing statement"]):
        return "hospital_bill"
    if any(k in haystack for k in ["prescription", "rx:", "dosage", "tablet", "capsule", "take twice"]):
        return "prescription"
    if any(k in haystack for k in ["lab report", "laboratory", "cbc", "hemoglobin", "pathology", "serum"]):
        return "lab_report"
    if any(k in haystack for k in ["diagnostic", "mri", "ct scan", "x-ray", "ultrasound", "ecg report", "radiology"]):
        return "diagnostic_report"
    if any(k in haystack for k in ["doctor notes", "clinical notes", "progress note", "consultation note"]):
        return "doctor_notes"
    return "other"


def _parse_amount(raw: str) -> float:
    cleaned = raw.replace(",", "").replace("PKR", "").replace("Rs.", "").replace("Rs", "").strip()
    try:
        return float(cleaned)
    except ValueError:
        return 0.0


def parse_structured_fields(text: str, category: str) -> Dict[str, Any]:
    """Deterministically extract medical, policy, and billing fields from text."""
    # Support direct JSON structured documents cleanly too
    stripped = text.strip()
    if stripped.startswith("{") and stripped.endswith("}"):
        try:
            data = json.loads(stripped)
            if isinstance(data, dict):
                return data
        except Exception:
            pass

    fields: Dict[str, Any] = {
        "patient_name": "",
        "hospital_name": "",
        "admission_date": "",
        "discharge_date": "",
        "treatment_date": "",
        "diagnosis": "",
        "room_rent_per_day": 0.0,
        "stated_total": 0.0,
        "line_items": [],
        "exclusions": [],
        "max_room_rent_per_day": 0.0,
        "required_documents": [],
    }

    # Patient name
    m = re.search(r"(?:Patient\s*Name|Patient)\s*[:\-]\s*([A-Za-z][A-Za-z .'-]{1,60})", text, re.I)
    if m:
        fields["patient_name"] = m.group(1).strip().splitlines()[0].strip()

    # Hospital name
    m = re.search(r"(?:Hospital|Facility|Clinic|Provider)\s*[:\-]\s*([A-Za-z0-9][A-Za-z0-9 .,'&()-]{2,80})", text, re.I)
    if m:
        fields["hospital_name"] = m.group(1).strip().splitlines()[0].strip()

    # Dates
    m = re.search(r"(?:Admission\s*Date|Date\s*of\s*Admission)\s*[:\-]\s*(\d{4}-\d{2}-\d{2}|\d{2}[/-]\d{2}[/-]\d{4})", text, re.I)
    if m:
        fields["admission_date"] = m.group(1).strip()

    m = re.search(r"(?:Discharge\s*Date|Date\s*of\s*Discharge)\s*[:\-]\s*(\d{4}-\d{2}-\d{2}|\d{2}[/-]\d{2}[/-]\d{4})", text, re.I)
    if m:
        fields["discharge_date"] = m.group(1).strip()

    m = re.search(r"(?:Treatment\s*Date|Service\s*Date|Visit\s*Date|Bill\s*Date)\s*[:\-]\s*(\d{4}-\d{2}-\d{2}|\d{2}[/-]\d{2}[/-]\d{4})", text, re.I)
    if m:
        fields["treatment_date"] = m.group(1).strip()

    # Diagnosis
    m = re.search(r"(?:Diagnosis|Primary\s*Diagnosis)\s*[:\-]\s*([^\n]{3,120})", text, re.I)
    if m:
        fields["diagnosis"] = m.group(1).strip()

    # Policy max room rent
    if category == "insurance_policy" or "max" in text.lower() or "limit" in text.lower():
        m = re.search(
            r"(?:Max(?:imum)?\s*Room\s*Rent|Room\s*Rent\s*Limit|Room\s*Cap)[^\d]{0,25}(?:PKR|Rs\.?)?\s*([\d,]+(?:\.\d{1,2})?)",
            text,
            re.I,
        )
        if m:
            fields["max_room_rent_per_day"] = _parse_amount(m.group(1))

    # Extract line items (patterns like "- Item Name: PKR 15,000" or "Item Name | 15000" or "Item Name ... Rs. 10000")
    line_items: List[Dict[str, Any]] = []
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        # Skip header/total lines
        lower = line.lower()
        if any(skip in lower for skip in ["stated total", "grand total", "total amount", "net total", "invoice total", "max room rent", "room rent limit", "limit:"]):
            continue

        item_match = re.match(
            r"^(?:[-*•]\s*)?([A-Za-z][A-Za-z0-9 ()/,.'&+-]{2,70}?)\s*(?:\||:|—|-|\.{2,})\s*(?:PKR|Rs\.?)?\s*([\d,]+(?:\.\d{1,2})?)\s*(?:/\s*day)?$",
            line,
            re.I,
        )
        if item_match:
            desc = item_match.group(1).strip()
            amount = _parse_amount(item_match.group(2))
            if amount > 0 and not any(
                k in desc.lower()
                for k in ["policy", "claim", "invoice no", "phone", "id", "date", "age", "year", "patient", "hospital"]
            ):
                line_items.append({"description": desc, "amount": amount})
                if "room rent" in desc.lower() or "room charge" in desc.lower():
                    # If line mentions per day, or is a single room rent charge
                    if "/day" in lower or "per day" in lower or fields["room_rent_per_day"] == 0.0:
                        fields["room_rent_per_day"] = max(fields["room_rent_per_day"], amount)

    fields["line_items"] = line_items

    # Explicit Room Rent per day override if stated separately
    m_room = re.search(
        r"Room\s*Rent(?:\s*per\s*day)?\s*[:\-]\s*(?:PKR|Rs\.?)?\s*([\d,]+(?:\.\d{1,2})?)",
        text,
        re.I,
    )
    if m_room and category != "insurance_policy":
        val = _parse_amount(m_room.group(1))
        if val > 0:
            fields["room_rent_per_day"] = val

    # Stated total
    m_total = re.search(
        r"(?:Stated\s*Total|Grand\s*Total|Total\s*Amount|Invoice\s*Total|Total\s*Billed|Total)\s*[:\-]\s*(?:PKR|Rs\.?)?\s*([\d,]+(?:\.\d{1,2})?)",
        text,
        re.I,
    )
    if m_total:
        fields["stated_total"] = _parse_amount(m_total.group(1))

    # Policy exclusions
    if category == "insurance_policy":
        excl_lines: List[str] = []
        in_excl = False
        for raw_line in text.splitlines():
            s = raw_line.strip()
            if re.search(r"exclusion", s, re.I):
                in_excl = True
                if ":" in s:
                    after = s.split(":", 1)[1].strip()
                    if after:
                        excl_lines.extend([x.strip(" -*•.") for x in after.split(",") if x.strip()])
                continue
            if in_excl:
                if not s or re.match(r"^(?:clause|section|\d+\.)\s+[A-Za-z]", s, re.I) and "exclusion" not in s.lower():
                    if not s.startswith(("-", "*", "•")):
                        in_excl = False
                        continue
                cleaned = s.lstrip("-*• ").strip()
                if cleaned:
                    excl_lines.append(cleaned)
        fields["exclusions"] = excl_lines

    return fields
