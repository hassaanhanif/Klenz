import time
from collections import defaultdict
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

_FAILED_LOGINS: dict[str, list[float]] = defaultdict(list)
_MAX_FAILED_ATTEMPTS = 5
_LOCKOUT_WINDOW_SEC = 300


def _check_rate_limit(email: str) -> None:
    now = time.time()
    attempts = [t for t in _FAILED_LOGINS[email] if now - t < _LOCKOUT_WINDOW_SEC]
    _FAILED_LOGINS[email] = attempts
    if len(attempts) >= _MAX_FAILED_ATTEMPTS:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Too many failed login attempts. Please wait 5 minutes and try again.",
        )


def _record_failed_login(email: str) -> None:
    _FAILED_LOGINS[email].append(time.time())


def _clear_failed_logins(email: str) -> None:
    _FAILED_LOGINS.pop(email, None)

from ..database import get_db
from ..models.db_models import Notification, User
from ..schemas.schemas import (
    AuthResponse,
    ForgotPasswordRequest,
    LoginRequest,
    RefreshTokenRequest,
    RegisterRequest,
    UpdateProfileRequest,
    UserResponse,
)
from ..security import (
    create_access_token,
    create_refresh_token,
    decode_refresh_token,
    get_current_user,
    hash_password,
    validate_password_strength,
    verify_password,
)

router = APIRouter(prefix="/auth", tags=["Authentication"])


@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    email = payload.email.strip().lower()
    if "@" not in email or "." not in email.split("@")[-1]:
        raise HTTPException(status_code=400, detail="Please enter a valid email address.")

    if not payload.terms_accepted:
        raise HTTPException(
            status_code=400,
            detail="You must accept the Terms & Conditions to create an account.",
        )

    if payload.confirm_password is not None and payload.password != payload.confirm_password:
        raise HTTPException(status_code=400, detail="Passwords do not match.")

    weak_err = validate_password_strength(payload.password)
    if weak_err:
        raise HTTPException(status_code=400, detail=weak_err)

    existing = db.query(User).filter(User.email == email).first()
    if existing:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An account with this email already exists.",
        )

    user = User(
        full_name=payload.full_name.strip(),
        email=email,
        password_hash=hash_password(payload.password),
        phone=payload.phone.strip(),
        policy_holder_id=payload.policy_holder_id.strip() or "",
        insurance_provider=payload.insurance_provider.strip() or "Jubilee Life Insurance",
        terms_accepted=True,
        email_verified=False,
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    db.add(
        Notification(
            user_id=user.id,
            title="Welcome to KLENZ",
            message="Create a claim, select your Pakistani insurance provider, upload your medical documents & policy PDF, then run an audit.",
            kind="info",
        )
    )
    db.commit()

    return AuthResponse(
        access_token=create_access_token(user.id),
        refresh_token=create_refresh_token(user.id),
        user=UserResponse.model_validate(user),
    )


@router.post("/login", response_model=AuthResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    email = payload.email.strip().lower()
    _check_rate_limit(email)
    user = db.query(User).filter(User.email == email).first()
    if not user:
        _record_failed_login(email)
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="This email address is not registered. Please check your email or create an account.",
        )
    if not verify_password(payload.password, user.password_hash):
        _record_failed_login(email)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect password. Please try again.",
        )
    _clear_failed_logins(email)

    return AuthResponse(
        access_token=create_access_token(user.id),
        refresh_token=create_refresh_token(user.id),
        user=UserResponse.model_validate(user),
    )


@router.post("/logout")
def logout():
    return {"ok": True, "message": "Signed out successfully."}


@router.post("/refresh", response_model=AuthResponse)
def refresh_tokens(payload: RefreshTokenRequest, db: Session = Depends(get_db)):
    user_id = decode_refresh_token(payload.refresh_token)
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=401, detail="User not found.")
    return AuthResponse(
        access_token=create_access_token(user.id),
        refresh_token=create_refresh_token(user.id),
        user=UserResponse.model_validate(user),
    )


@router.post("/forgot-password")
def forgot_password(payload: ForgotPasswordRequest, db: Session = Depends(get_db)):
    return {
        "ok": False,
        "smtp_configured": False,
        "message": (
            "Password reset email delivery is not configured on this local server. "
            "Configure SMTP credentials in backend/.env to enable real reset emails."
        ),
    }


@router.get("/me", response_model=UserResponse)
def get_me(current_user: User = Depends(get_current_user)):
    return UserResponse.model_validate(current_user)


@router.put("/me", response_model=UserResponse)
def update_me(
    payload: UpdateProfileRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    for field in [
        "full_name",
        "phone",
        "policy_holder_id",
        "insurance_provider",
        "auto_audit_enabled",
        "instant_alerts_enabled",
        "strict_compliance_mode",
        "biometric_lock_enabled",
    ]:
        val = getattr(payload, field)
        if val is not None:
            setattr(current_user, field, val)
    db.commit()
    db.refresh(current_user)
    return UserResponse.model_validate(current_user)
