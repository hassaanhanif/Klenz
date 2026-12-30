from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text

from .ai.llm_provider import llm_provider
from .config import settings
from .database import Base, SessionLocal, engine
from .models.db_models import User
from .modules.hospitals.router import router as hospitals_router
from .routers import admin, audits, auth, billing, claims, dashboard, documents, policies
from .security import hash_password
from .services.policy_kb import seed_pakistan_policy_kb

# Initialize database tables & seed Pakistani insurance policy KB on startup
Base.metadata.create_all(bind=engine)

# Safe column migrations for SQLite & PostgreSQL upgrades
with engine.connect() as conn:
    if settings.database_url.startswith("sqlite") or str(engine.url).startswith("sqlite"):
        cols = [row[1] for row in conn.execute(text("PRAGMA table_info(users)")).fetchall()]
        if "is_admin" not in cols:
            conn.execute(text("ALTER TABLE users ADD COLUMN is_admin BOOLEAN DEFAULT 0"))
        if "plan" not in cols:
            conn.execute(text("ALTER TABLE users ADD COLUMN plan VARCHAR(32) DEFAULT 'free'"))
        if "scans_used" not in cols:
            conn.execute(text("ALTER TABLE users ADD COLUMN scans_used INTEGER DEFAULT 0"))
        if "subscription_expires_at" not in cols:
            conn.execute(text("ALTER TABLE users ADD COLUMN subscription_expires_at TIMESTAMP NULL"))
        conn.commit()
    else:
        for ddl in [
            "ALTER TABLE users ADD COLUMN IF NOT EXISTS is_admin BOOLEAN DEFAULT FALSE",
            "ALTER TABLE users ADD COLUMN IF NOT EXISTS plan VARCHAR(32) DEFAULT 'free'",
            "ALTER TABLE users ADD COLUMN IF NOT EXISTS scans_used INTEGER DEFAULT 0",
            "ALTER TABLE users ADD COLUMN IF NOT EXISTS subscription_expires_at TIMESTAMPTZ NULL",
        ]:
            try:
                conn.execute(text(ddl))
            except Exception:
                pass
        conn.commit()

with SessionLocal() as _db:
    seed_pakistan_policy_kb(_db)
    # Seed default admin account idempotently
    if not _db.query(User).filter(User.email == "admin@klenz.health").first():
        _db.add(
            User(
                full_name="KLENZ Admin",
                email="admin@klenz.health",
                password_hash=hash_password("Admin1234"),
                phone="03000000000",
                policy_holder_id="KLZ-ADMIN",
                insurance_provider="Jubilee Life Insurance",
                terms_accepted=True,
                email_verified=True,
                is_admin=True,
            )
        )
        _db.commit()

app = FastAPI(
    title=settings.app_name,
    version=settings.app_version,
    description="AI-powered health insurance claim auditing backend for KLENZ (Pakistan-first policy RAG).",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router, prefix="/api/v1")
app.include_router(billing.router, prefix="/api/v1")
app.include_router(admin.router, prefix="/api/v1")
app.include_router(policies.router, prefix="/api/v1")
app.include_router(dashboard.router, prefix="/api/v1")
app.include_router(claims.router, prefix="/api/v1")
app.include_router(documents.router, prefix="/api/v1")
app.include_router(audits.router, prefix="/api/v1")
app.include_router(hospitals_router, prefix="/api/v1")


@app.get("/")
def root():
    return {
        "service": settings.app_name,
        "version": settings.app_version,
        "status": "running",
        "docs": "/docs",
        "ai_provider": llm_provider.get_status(),
    }


@app.get("/health")
def health():
    return {"status": "ok"}
