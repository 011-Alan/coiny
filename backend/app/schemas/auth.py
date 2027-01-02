from datetime import datetime

from pydantic import BaseModel, EmailStr, Field


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    access_expires_at: datetime
    refresh_expires_at: datetime


class MessageResponse(BaseModel):
    message: str


class GoogleLoginRequest(BaseModel):
    id_token: str = Field(..., min_length=10)


class GoogleDesktopCodeExchangeRequest(BaseModel):
    code: str = Field(..., min_length=4, max_length=2048)
    code_verifier: str = Field(..., min_length=43, max_length=128)
    redirect_uri: str = Field(..., min_length=16, max_length=256)


class GoogleIdTokenExchangeResponse(BaseModel):
    id_token: str


class PasswordLoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(..., min_length=1, max_length=128)


class EmailOtpRequest(BaseModel):
    email: EmailStr


class EmailOtpVerifyRequest(BaseModel):
    email: EmailStr
    code: str = Field(..., min_length=4, max_length=12)


class PhoneOtpRequest(BaseModel):
    phone: str = Field(..., min_length=7, max_length=32)


class PhoneOtpVerifyRequest(BaseModel):
    phone: str = Field(..., min_length=7, max_length=32)
    code: str = Field(..., min_length=4, max_length=12)


class RefreshTokenRequest(BaseModel):
    refresh_token: str | None = None


class LogoutRequest(BaseModel):
    refresh_token: str | None = None
    all_sessions: bool = False


class PasswordResetRequest(BaseModel):
    email: EmailStr


class PasswordResetConfirmRequest(BaseModel):
    email: EmailStr
    code: str = Field(..., min_length=4, max_length=12)
    new_password: str = Field(..., min_length=10, max_length=128)


class PasswordChangeRequest(BaseModel):
    current_password: str | None = Field(default=None, max_length=128)
    new_password: str = Field(..., min_length=10, max_length=128)
