from pathlib import Path
from pydantic_settings import BaseSettings, SettingsConfigDict

_ENV_FILE = Path(__file__).resolve().parent.parent / ".env"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=str(_ENV_FILE),
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "KLENZ Health Claim Audit API"
    app_version: str = "1.0.0"

    database_url: str = "sqlite:///./klenz.db"

    jwt_secret_key: str = "klenz-dev-secret-change-in-production-9f4e2a1b"
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 10080

    upload_dir: str = "./uploads"

    ai_provider: str = "auto"  # auto | gemini | groq | deterministic
    gemini_api_key: str = ""
    gemini_model: str = "gemini-2.0-flash"

    groq_api_key: str = ""
    groq_model: str = "openai/gpt-oss-20b"

    ocr_engine: str = "auto"  # auto | tesseract | none
    tesseract_cmd: str = ""

    # Configurable OpenStreetMap / Free Open-Source Geospatial Providers
    osm_tile_url: str = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
    overpass_url: str = "https://overpass-api.de/api/interpreter"
    nominatim_url: str = "https://nominatim.openstreetmap.org"
    osrm_url: str = "https://router.project-osrm.org"
    osm_user_agent: str = "KLENZ-HealthAudit/1.0 (https://klenz.health; contact@klenz.health)"

    # Freemium Scan Quota & Safepay Payment Gateway
    free_scans_limit: int = 5
    pro_monthly_price_pkr: int = 200
    safepay_environment: str = "sandbox"  # sandbox | production
    safepay_api_key: str = ""
    safepay_secret_key: str = ""
    safepay_webhook_secret: str = ""
    safepay_redirect_url: str = "https://klenz-production.up.railway.app/api/v1/billing/safepay/callback"
    safepay_cancel_url: str = "https://klenz-production.up.railway.app/api/v1/billing/safepay/cancel"

    def ensure_dirs(self) -> Path:
        p = Path(self.upload_dir)
        p.mkdir(parents=True, exist_ok=True)
        return p


settings = Settings()
settings.ensure_dirs()
