from datetime import datetime
from typing import Any, List, Optional
from pydantic import BaseModel, ConfigDict, Field


# ---------- Auth & Profile ----------
class RegisterRequest(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    email: str = Field(min_length=4, max_length=180)
    password: str = Field(min_length=8, max_length=128)
    confirm_password: Optional[str] = None
    phone: str = ""
    policy_holder_id: str = ""
    insurance_provider: str = "Jubilee Life Insurance"
    terms_accepted: bool = True


class LoginRequest(BaseModel):
    email: str
    password: str


class RefreshTokenRequest(BaseModel):
    refresh_token: str


class ForgotPasswordRequest(BaseModel):
    email: str


class UserResponse(BaseModel):
    id: str
    full_name: str
    email: str
    phone: str
    policy_holder_id: str
    insurance_provider: str
    email_verified: bool = False
    is_admin: bool = False
    plan: str = "free"
    scans_used: int = 0
    subscription_expires_at: Optional[datetime] = None
    auto_audit_enabled: bool
    instant_alerts_enabled: bool
    strict_compliance_mode: bool
    biometric_lock_enabled: bool
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)


class AuthResponse(BaseModel):
    access_token: str
    refresh_token: str = ""
    token_type: str = "bearer"
    user: UserResponse


class UpdateProfileRequest(BaseModel):
    full_name: Optional[str] = None
    phone: Optional[str] = None
    policy_holder_id: Optional[str] = None
    insurance_provider: Optional[str] = None
    auto_audit_enabled: Optional[bool] = None
    instant_alerts_enabled: Optional[bool] = None
    strict_compliance_mode: Optional[bool] = None
    biometric_lock_enabled: Optional[bool] = None


# ---------- Claims ----------
class ClaimCreateRequest(BaseModel):
    patient_name: str = Field(min_length=2, max_length=120)
    hospital_name: str = Field(min_length=2, max_length=160)
    claim_type: str = "hospital"  # hospital | opd | dental
    insurance_provider: str = "Jubilee Life Insurance"
    policy_product_id: Optional[str] = None
    policy_product_name: str = ""
    policy_number: str = ""
    admission_date: str = ""
    discharge_date: str = ""
    claimed_amount: float = Field(ge=0.0, default=0.0)
    notes: str = ""


class ClaimUpdateRequest(BaseModel):
    patient_name: Optional[str] = None
    hospital_name: Optional[str] = None
    claim_type: Optional[str] = None
    insurance_provider: Optional[str] = None
    policy_product_id: Optional[str] = None
    policy_product_name: Optional[str] = None
    policy_number: Optional[str] = None
    admission_date: Optional[str] = None
    discharge_date: Optional[str] = None
    claimed_amount: Optional[float] = None
    notes: Optional[str] = None
    status: Optional[str] = None


class DocumentResponse(BaseModel):
    id: str
    claim_id: str
    filename: str
    content_type: str
    file_size: int
    category: str
    processing_status: str
    ocr_confidence: float = 1.0
    ocr_engine_used: str
    error_detail: str = ""
    extracted_preview: str = ""
    created_at: Optional[datetime] = None


class ClaimResponse(BaseModel):
    id: str
    patient_name: str
    hospital_name: str
    claim_type: str
    insurance_provider: str
    policy_product_id: Optional[str] = None
    policy_product_name: str = ""
    policy_number: str
    admission_date: str
    discharge_date: str
    claimed_amount: float
    approved_amount: float
    status: str
    readiness_score: int
    issues_count: int
    notes: str
    document_count: int = 0
    latest_audit_id: Optional[str] = None
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None


# ---------- Structured Audit Output ----------
class AuditFinding(BaseModel):
    id: str
    severity: str  # critical | warning | passed
    category: str
    title: str
    explanation: str
    evidence: str = ""
    document_reference: str = ""
    policy_clause: str = ""
    financial_impact: float = 0.0
    recommendation: str = ""


class AuditStage(BaseModel):
    key: str
    label: str
    status: str  # pending | running | completed | failed
    detail: str = ""


class AuditResultPayload(BaseModel):
    claim_id: str
    audit_id: str
    version: int
    audit_status: str = "completed"
    # completed | needs_attention | insufficient_information | human_review_required
    policy_verification_status: str = "unverified_policy_missing"
    # verified_uploaded_policy | verified_kb_baseline | unverified_policy_missing | policy_mismatch
    readiness_label: str
    readiness_score: int
    claimed_amount: float
    estimated_approved_amount: float
    total_discrepancy_amount: float
    summary: str
    ai_provider_used: str
    limitations: List[str] = []
    critical_issues: List[AuditFinding] = []
    warnings: List[AuditFinding] = []
    missing_documents: List[AuditFinding] = []
    policy_violations: List[AuditFinding] = []
    billing_discrepancies: List[AuditFinding] = []
    cross_document_inconsistencies: List[AuditFinding] = []
    passed_checks: List[AuditFinding] = []
    retrieved_policy_clauses: List[dict[str, Any]] = []
    document_summaries: List[dict[str, Any]] = []
    generated_at: str = ""


class AuditRunResponse(BaseModel):
    id: str
    claim_id: str
    version: int
    status: str
    policy_verification_status: str = "unverified_policy_missing"
    current_stage: str
    progress_percent: int
    stages: List[AuditStage] = []
    ai_provider_used: str
    readiness_label: str
    readiness_score: int
    claimed_amount: float
    estimated_approved_amount: float
    summary: str
    error_message: str
    result: Optional[AuditResultPayload] = None
    started_at: Optional[datetime] = None
    completed_at: Optional[datetime] = None


# ---------- Dashboard & Notifications ----------
class DashboardStatsResponse(BaseModel):
    total_audits: int
    active_claims: int
    ready_claims: int
    issues_detected: int
    total_claimed_amount: float
    total_approved_amount: float
    total_discrepancy_amount: float
    average_readiness_score: int
    claims_by_type: dict[str, int]
    recent_claims: List[ClaimResponse]
    ai_provider_status: dict[str, Any]


class NotificationResponse(BaseModel):
    id: str
    title: str
    message: str
    kind: str
    is_read: bool
    claim_id: Optional[str] = None
    created_at: Optional[datetime] = None

    model_config = ConfigDict(from_attributes=True)
