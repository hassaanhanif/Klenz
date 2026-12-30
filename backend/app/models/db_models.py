"""KLENZ Database Models — Users, Claims, Documents, Pakistani Insurance KB, Audits & Findings."""

import uuid
from datetime import datetime, timezone

from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    String,
    Text,
)
from sqlalchemy.orm import relationship

from ..database import Base


def _uuid() -> str:
    return str(uuid.uuid4())


def _utcnow() -> datetime:
    return datetime.now(timezone.utc)


class User(Base):
    __tablename__ = "users"

    id = Column(String(36), primary_key=True, default=_uuid)
    full_name = Column(String(120), nullable=False)
    email = Column(String(180), unique=True, index=True, nullable=False)
    password_hash = Column(String(256), nullable=False)
    phone = Column(String(40), default="")
    policy_holder_id = Column(String(64), default="")
    insurance_provider = Column(String(120), default="Jubilee Life Insurance")
    terms_accepted = Column(Boolean, default=True)
    email_verified = Column(Boolean, default=False)
    is_admin = Column(Boolean, default=False)
    plan = Column(String(32), default="free")  # free | pro
    scans_used = Column(Integer, default=0)
    subscription_expires_at = Column(DateTime(timezone=True), nullable=True)
    auto_audit_enabled = Column(Boolean, default=True)
    instant_alerts_enabled = Column(Boolean, default=True)
    strict_compliance_mode = Column(Boolean, default=False)
    biometric_lock_enabled = Column(Boolean, default=True)
    created_at = Column(DateTime(timezone=True), default=_utcnow)

    claims = relationship(
        "Claim", back_populates="owner", cascade="all, delete-orphan"
    )
    notifications = relationship(
        "Notification", back_populates="user", cascade="all, delete-orphan"
    )


class InsuranceProvider(Base):
    __tablename__ = "insurance_providers"

    id = Column(String(36), primary_key=True, default=_uuid)
    code = Column(String(40), unique=True, index=True, nullable=False)
    name = Column(String(160), nullable=False)
    country = Column(String(64), default="Pakistan")
    provider_type = Column(String(64), default="Private Insurer")
    official_website = Column(String(255), default="")
    is_priority = Column(Boolean, default=False)
    created_at = Column(DateTime(timezone=True), default=_utcnow)

    products = relationship(
        "InsuranceProduct", back_populates="provider", cascade="all, delete-orphan"
    )


class InsuranceProduct(Base):
    __tablename__ = "insurance_products"

    id = Column(String(36), primary_key=True, default=_uuid)
    provider_id = Column(
        String(36), ForeignKey("insurance_providers.id", ondelete="CASCADE"), nullable=False, index=True
    )
    name = Column(String(180), nullable=False)
    plan_tier = Column(String(80), default="Standard")
    claim_types_supported = Column(String(120), default="hospital,opd,dental")
    source_status = Column(String(64), default="template_verify_with_official_pdf")
    source_url = Column(String(255), default="")
    notes = Column(Text, default="")
    created_at = Column(DateTime(timezone=True), default=_utcnow)

    provider = relationship("InsuranceProvider", back_populates="products")
    versions = relationship(
        "PolicyVersion", back_populates="product", cascade="all, delete-orphan"
    )


class PolicyVersion(Base):
    __tablename__ = "policy_versions"

    id = Column(String(36), primary_key=True, default=_uuid)
    product_id = Column(
        String(36), ForeignKey("insurance_products.id", ondelete="CASCADE"), nullable=False, index=True
    )
    version_label = Column(String(64), default="2026.1")
    effective_date = Column(String(32), default="2026-01-01")
    max_room_rent_per_day = Column(Float, default=0.0)
    annual_limit = Column(Float, default=0.0)
    required_documents_json = Column(Text, default='["hospital_bill", "discharge_summary"]')
    exclusions_json = Column(Text, default="[]")
    is_verified_official = Column(Boolean, default=False)
    source_document_title = Column(String(255), default="")
    ingested_at = Column(DateTime(timezone=True), default=_utcnow)

    product = relationship("InsuranceProduct", back_populates="versions")
    clauses = relationship(
        "PolicyClauseRecord", back_populates="policy_version", cascade="all, delete-orphan"
    )


class PolicyClauseRecord(Base):
    __tablename__ = "policy_clauses"

    id = Column(String(36), primary_key=True, default=_uuid)
    policy_version_id = Column(
        String(36), ForeignKey("policy_versions.id", ondelete="CASCADE"), nullable=False, index=True
    )
    clause_id = Column(String(64), nullable=False)
    heading = Column(String(200), nullable=False)
    text = Column(Text, nullable=False)
    page_number = Column(Integer, default=1)
    category = Column(String(64), default="general")

    policy_version = relationship("PolicyVersion", back_populates="clauses")


class Claim(Base):
    __tablename__ = "claims"

    id = Column(String(36), primary_key=True, default=_uuid)
    owner_id = Column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )
    patient_name = Column(String(120), nullable=False)
    hospital_name = Column(String(160), nullable=False)
    claim_type = Column(String(32), default="hospital")  # hospital | opd | dental
    insurance_provider = Column(String(140), default="Jubilee Life Insurance")
    policy_product_id = Column(String(36), nullable=True)
    policy_product_name = Column(String(180), default="")
    policy_number = Column(String(80), default="")
    admission_date = Column(String(32), default="")
    discharge_date = Column(String(32), default="")
    claimed_amount = Column(Float, default=0.0)
    approved_amount = Column(Float, default=0.0)
    status = Column(String(32), default="awaiting_documents")
    # draft | awaiting_documents | ready_for_audit | auditing | completed | needs_attention | failed
    readiness_score = Column(Integer, default=0)
    issues_count = Column(Integer, default=0)
    notes = Column(Text, default="")
    created_at = Column(DateTime(timezone=True), default=_utcnow)
    updated_at = Column(DateTime(timezone=True), default=_utcnow, onupdate=_utcnow)

    owner = relationship("User", back_populates="claims")
    documents = relationship(
        "ClaimDocument", back_populates="claim", cascade="all, delete-orphan"
    )
    audits = relationship(
        "AuditRun", back_populates="claim", cascade="all, delete-orphan"
    )


class ClaimDocument(Base):
    __tablename__ = "claim_documents"

    id = Column(String(36), primary_key=True, default=_uuid)
    claim_id = Column(
        String(36), ForeignKey("claims.id", ondelete="CASCADE"), nullable=False, index=True
    )
    filename = Column(String(255), nullable=False)
    stored_path = Column(String(500), nullable=False)
    content_type = Column(String(100), default="application/octet-stream")
    file_size = Column(Integer, default=0)
    category = Column(String(64), default="other")
    processing_status = Column(String(32), default="uploaded")
    # uploaded | processed | low_confidence | failed
    ocr_confidence = Column(Float, default=1.0)
    extracted_text = Column(Text, default="")
    extracted_json = Column(Text, default="{}")
    ocr_engine_used = Column(String(64), default="")
    error_detail = Column(Text, default="")
    page_count = Column(Integer, default=1)
    created_at = Column(DateTime(timezone=True), default=_utcnow)

    claim = relationship("Claim", back_populates="documents")


class AuditRun(Base):
    __tablename__ = "audit_runs"

    id = Column(String(36), primary_key=True, default=_uuid)
    claim_id = Column(
        String(36), ForeignKey("claims.id", ondelete="CASCADE"), nullable=False, index=True
    )
    version = Column(Integer, default=1)
    status = Column(String(32), default="queued")
    # queued | running | completed | needs_attention | insufficient_information | human_review_required | failed
    policy_verification_status = Column(String(64), default="unverified")
    # verified_uploaded_policy | verified_kb_baseline | unverified_policy_missing | policy_mismatch
    current_stage = Column(String(120), default="Queued")
    progress_percent = Column(Integer, default=0)
    stages_json = Column(Text, default="[]")
    ai_provider_used = Column(String(64), default="deterministic_local")
    readiness_label = Column(String(48), default="Pending")
    readiness_score = Column(Integer, default=0)
    claimed_amount = Column(Float, default=0.0)
    estimated_approved_amount = Column(Float, default=0.0)
    summary = Column(Text, default="")
    result_json = Column(Text, default="{}")
    error_message = Column(Text, default="")
    started_at = Column(DateTime(timezone=True), default=_utcnow)
    completed_at = Column(DateTime(timezone=True), nullable=True)

    claim = relationship("Claim", back_populates="audits")
    findings = relationship(
        "AuditFindingRecord", back_populates="audit_run", cascade="all, delete-orphan"
    )


class AuditFindingRecord(Base):
    __tablename__ = "audit_findings"

    id = Column(String(36), primary_key=True, default=_uuid)
    audit_run_id = Column(
        String(36), ForeignKey("audit_runs.id", ondelete="CASCADE"), nullable=False, index=True
    )
    severity = Column(String(32), nullable=False)
    category = Column(String(64), nullable=False)
    title = Column(String(220), nullable=False)
    explanation = Column(Text, nullable=False)
    evidence = Column(Text, default="")
    document_reference = Column(String(255), default="")
    policy_clause = Column(String(255), default="")
    financial_impact = Column(Float, default=0.0)
    recommendation = Column(Text, default="")

    audit_run = relationship("AuditRun", back_populates="findings")


class InsuranceNetworkHospital(Base):
    __tablename__ = "insurance_network_hospitals"

    id = Column(String(36), primary_key=True, default=_uuid)
    hospital_name = Column(String(220), nullable=False)
    normalized_hospital_name = Column(String(220), index=True, nullable=False)
    address = Column(String(300), default="")
    city = Column(String(100), index=True, default="")
    latitude = Column(Float, nullable=True)
    longitude = Column(Float, nullable=True)
    insurer_name = Column(String(160), index=True, nullable=False)
    insurance_product = Column(String(180), default="")
    network_status = Column(String(48), default="in_network")  # in_network | cashless | reimbursement
    source_url = Column(String(350), default="")
    verification_status = Column(String(48), default="verified")  # verified | unverified
    verified_at = Column(DateTime(timezone=True), nullable=True)
    last_checked_at = Column(DateTime(timezone=True), default=_utcnow)
    created_at = Column(DateTime(timezone=True), default=_utcnow)


class PaymentRecord(Base):
    __tablename__ = "payments"

    id = Column(String(36), primary_key=True, default=_uuid)
    user_id = Column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )
    provider = Column(String(32), default="safepay")
    plan = Column(String(32), default="pro")
    amount_pkr = Column(Integer, default=200)
    currency = Column(String(8), default="PKR")
    order_id = Column(String(80), index=True, nullable=False)
    tracker_token = Column(String(120), default="")
    checkout_url = Column(String(500), default="")
    status = Column(String(32), default="pending")  # pending | paid | failed | cancelled
    created_at = Column(DateTime(timezone=True), default=_utcnow)
    verified_at = Column(DateTime(timezone=True), nullable=True)


class Notification(Base):
    __tablename__ = "notifications"

    id = Column(String(36), primary_key=True, default=_uuid)
    user_id = Column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )
    title = Column(String(160), nullable=False)
    message = Column(Text, nullable=False)
    kind = Column(String(32), default="info")
    is_read = Column(Boolean, default=False)
    claim_id = Column(String(36), nullable=True)
    created_at = Column(DateTime(timezone=True), default=_utcnow)

    user = relationship("User", back_populates="notifications")
