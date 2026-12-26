"""Pluggable LLM Provider Abstraction (Gemini / Groq / Deterministic fallback).

Uses environment variables only. Never exposes or embeds API keys.
Reports honest configuration status to the API & mobile UI.
"""

from __future__ import annotations

from typing import Any, Dict, List

import httpx

from ..config import settings


class LLMProvider:
    def get_status(self) -> Dict[str, Any]:
        selected = settings.ai_provider.lower()
        gemini_ready = bool(settings.gemini_api_key.strip())
        groq_ready = bool(settings.groq_api_key.strip())

        if selected == "gemini" and gemini_ready:
            active = f"gemini:{settings.gemini_model}"
        elif selected == "groq" and groq_ready:
            active = f"groq:{settings.groq_model}"
        elif selected == "auto":
            if gemini_ready:
                active = f"gemini:{settings.gemini_model}"
            elif groq_ready:
                active = f"groq:{settings.groq_model}"
            else:
                active = "deterministic_local"
        else:
            active = "deterministic_local"

        return {
            "active_provider": active,
            "configured_mode": selected,
            "gemini_configured": gemini_ready,
            "groq_configured": groq_ready,
            "note": (
                "Connected to external LLM provider."
                if active != "deterministic_local"
                else "Running deterministic rule + RAG audit engine locally. Add GEMINI_API_KEY or GROQ_API_KEY in backend/.env to enable LLM narrative enhancement."
            ),
        }

    def generate_audit_summary(
        self,
        claim_context: Dict[str, Any],
        findings: List[Dict[str, Any]],
        fallback_summary: str,
    ) -> tuple[str, str]:
        """Return (summary_text, provider_used)."""
        status = self.get_status()
        active = status["active_provider"]

        if active.startswith("gemini:"):
            try:
                prompt = self._build_prompt(claim_context, findings)
                url = (
                    f"https://generativelanguage.googleapis.com/v1beta/models/"
                    f"{settings.gemini_model}:generateContent"
                    f"?key={settings.gemini_api_key.strip()}"
                )
                resp = httpx.post(
                    url,
                    json={"contents": [{"parts": [{"text": prompt}]}]},
                    timeout=18.0,
                )
                if resp.status_code == 200:
                    data = resp.json()
                    text = (
                        data.get("candidates", [{}])[0]
                        .get("content", {})
                        .get("parts", [{}])[0]
                        .get("text", "")
                        .strip()
                    )
                    if text:
                        return text, active
            except Exception:
                pass

        if active.startswith("groq:"):
            try:
                prompt = self._build_prompt(claim_context, findings)
                resp = httpx.post(
                    "https://api.groq.com/openai/v1/chat/completions",
                    headers={
                        "Authorization": f"Bearer {settings.groq_api_key.strip()}",
                        "Content-Type": "application/json",
                    },
                    json={
                        "model": settings.groq_model,
                        "messages": [
                            {
                                "role": "system",
                                "content": "You are KLENZ, an evidence-grounded health insurance claim auditor. Summarize findings concisely in 3 sentences without inventing policy terms.",
                            },
                            {"role": "user", "content": prompt},
                        ],
                        "temperature": 0.2,
                    },
                    timeout=18.0,
                )
                if resp.status_code == 200:
                    data = resp.json()
                    text = (
                        data.get("choices", [{}])[0]
                        .get("message", {})
                        .get("content", "")
                        .strip()
                    )
                    if text:
                        return text, active
            except Exception:
                pass

        return fallback_summary, "deterministic_local"

    @staticmethod
    def _build_prompt(
        claim_context: Dict[str, Any], findings: List[Dict[str, Any]]
    ) -> str:
        lines = [
            f"Claim: {claim_context.get('hospital_name')} | Type: {claim_context.get('claim_type')} | Patient: {claim_context.get('patient_name')}",
            f"Claimed: PKR {claim_context.get('claimed_amount')} | Estimated Approved: PKR {claim_context.get('estimated_approved_amount')}",
            f"Readiness Score: {claim_context.get('readiness_score')}/100",
            "Findings:",
        ]
        for f in findings:
            lines.append(
                f"- [{f.get('severity')}] {f.get('title')}: {f.get('explanation')} (Ref: {f.get('policy_clause') or f.get('document_reference')})"
            )
        lines.append(
            "Write a clear, professional, evidence-grounded audit summary for the patient/hospital."
        )
        return "\n".join(lines)


llm_provider = LLMProvider()
