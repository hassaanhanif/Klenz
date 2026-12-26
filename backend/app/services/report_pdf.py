"""PDF Audit Report Generator using ReportLab."""

from __future__ import annotations

import io
from typing import Any, Dict, List

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import (
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

KLENZ_BLUE = colors.HexColor("#1668F3")
KLENZ_NAVY = colors.HexColor("#0F214D")
KLENZ_LIGHT = colors.HexColor("#EAF2FF")
KLENZ_SLATE = colors.HexColor("#5D6E92")
KLENZ_BORDER = colors.HexColor("#DCE6F8")


def generate_audit_pdf_bytes(
    claim: Dict[str, Any], result: Dict[str, Any]
) -> bytes:
    buf = io.BytesIO()
    doc = SimpleDocTemplate(
        buf,
        pagesize=A4,
        leftMargin=16 * mm,
        rightMargin=16 * mm,
        topMargin=16 * mm,
        bottomMargin=16 * mm,
    )
    styles = getSampleStyleSheet()
    title_style = ParagraphStyle(
        "KlenzTitle",
        parent=styles["Heading1"],
        fontName="Helvetica-Bold",
        fontSize=20,
        textColor=KLENZ_NAVY,
        spaceAfter=4,
    )
    h2_style = ParagraphStyle(
        "KlenzH2",
        parent=styles["Heading2"],
        fontName="Helvetica-Bold",
        fontSize=13,
        textColor=KLENZ_NAVY,
        spaceBefore=12,
        spaceAfter=6,
    )
    body_style = ParagraphStyle(
        "KlenzBody",
        parent=styles["Normal"],
        fontName="Helvetica",
        fontSize=9.5,
        leading=13,
        textColor=KLENZ_SLATE,
    )

    elements: List[Any] = []
    elements.append(Paragraph("KLENZ — AI Health Claim Audit Report", title_style))
    elements.append(
        Paragraph(
            f"Hospital: <b>{claim.get('hospital_name')}</b> &nbsp;|&nbsp; "
            f"Patient: <b>{claim.get('patient_name')}</b> &nbsp;|&nbsp; "
            f"Type: <b>{str(claim.get('claim_type', '')).upper()}</b>",
            body_style,
        )
    )
    elements.append(Spacer(1, 8))

    # Summary KPI table
    kpi_data = [
        ["Readiness", "Score", "Claimed", "Est. Approved", "Discrepancy"],
        [
            str(result.get("readiness_label", "")),
            f"{result.get('readiness_score', 0)}/100",
            f"PKR {float(result.get('claimed_amount', 0)):,.0f}",
            f"PKR {float(result.get('estimated_approved_amount', 0)):,.0f}",
            f"PKR {float(result.get('total_discrepancy_amount', 0)):,.0f}",
        ],
    ]
    kpi_table = Table(kpi_data, colWidths=[34 * mm, 24 * mm, 38 * mm, 42 * mm, 38 * mm])
    kpi_table.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), KLENZ_BLUE),
                ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                ("FONTSIZE", (0, 0), (-1, 0), 9),
                ("BACKGROUND", (0, 1), (-1, 1), KLENZ_LIGHT),
                ("TEXTCOLOR", (0, 1), (-1, 1), KLENZ_NAVY),
                ("FONTNAME", (0, 1), (-1, 1), "Helvetica-Bold"),
                ("FONTSIZE", (0, 1), (-1, 1), 10),
                ("ALIGN", (0, 0), (-1, -1), "CENTER"),
                ("TOPPADDING", (0, 0), (-1, -1), 7),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 7),
                ("BOX", (0, 0), (-1, -1), 0.75, KLENZ_BORDER),
            ]
        )
    )
    elements.append(kpi_table)
    elements.append(Spacer(1, 10))

    elements.append(Paragraph("Executive Summary", h2_style))
    elements.append(Paragraph(str(result.get("summary", "")), body_style))

    def add_findings_section(heading: str, items: List[Dict[str, Any]]) -> None:
        if not items:
            return
        elements.append(Paragraph(heading, h2_style))
        rows = [["Finding", "Explanation & Evidence", "Impact"]]
        for f in items:
            detail = str(f.get("explanation", ""))
            if f.get("policy_clause"):
                detail += f"<br/><i>Clause: {f['policy_clause']}</i>"
            if f.get("recommendation"):
                detail += f"<br/><b>Action:</b> {f['recommendation']}"
            impact = float(f.get("financial_impact", 0) or 0)
            rows.append(
                [
                    Paragraph(f"<b>{f.get('title', '')}</b>", body_style),
                    Paragraph(detail, body_style),
                    Paragraph(f"PKR {impact:,.0f}" if impact > 0 else "—", body_style),
                ]
            )
        t = Table(rows, colWidths=[48 * mm, 102 * mm, 26 * mm], repeatRows=1)
        t.setStyle(
            TableStyle(
                [
                    ("BACKGROUND", (0, 0), (-1, 0), KLENZ_NAVY),
                    ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                    ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                    ("FONTSIZE", (0, 0), (-1, 0), 8.5),
                    ("GRID", (0, 0), (-1, -1), 0.4, KLENZ_BORDER),
                    ("VALIGN", (0, 0), (-1, -1), "TOP"),
                    ("TOPPADDING", (0, 0), (-1, -1), 5),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 5),
                ]
            )
        )
        elements.append(t)

    add_findings_section("Critical Issues", result.get("critical_issues", []))
    add_findings_section("Warnings & Exclusions", result.get("warnings", []))
    add_findings_section("Passed Checks", result.get("passed_checks", []))

    elements.append(Spacer(1, 14))
    elements.append(
        Paragraph(
            f"Generated by KLENZ Audit Engine (Provider: {result.get('ai_provider_used', 'deterministic_local')}) "
            f"| Audit Version v{result.get('version', 1)} | {result.get('generated_at', '')}",
            body_style,
        )
    )

    doc.build(elements)
    return buf.getvalue()
