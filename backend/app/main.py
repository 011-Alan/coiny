from contextlib import asynccontextmanager
import hmac

from fastapi import FastAPI, Request, Response, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.api.routers import (
    auth,
    health,
    institutions,
    invitations,
    platform,
    registrations,
    students,
    users,
)
from app.core.config import Settings, get_settings
from app.core.database import engine
from app.core.exceptions import register_exception_handlers


@asynccontextmanager
async def _lifespan(_app: FastAPI):
    yield
    engine.dispose()


def create_app(settings: Settings | None = None) -> FastAPI:
    cfg = settings or get_settings()
    cfg.validate_production_safety()

    app = FastAPI(
        title=cfg.app_name,
        version="0.1.0",
        docs_url="/docs" if cfg.app_env != "production" else None,
        redoc_url="/redoc" if cfg.app_env != "production" else None,
        lifespan=_lifespan,
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=cfg.cors_origins_list,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=[
            "Authorization",
            "Content-Type",
            "X-Device-Token",
            cfg.csrf_header_name,
        ],
        expose_headers=[cfg.csrf_header_name],
    )

    csrf_exempt_paths = {
        f"{cfg.api_v1_prefix}/auth/login",
        f"{cfg.api_v1_prefix}/auth/google",
        f"{cfg.api_v1_prefix}/auth/google/desktop-exchange",
        f"{cfg.api_v1_prefix}/auth/register",
        f"{cfg.api_v1_prefix}/auth/email-otp/request",
        f"{cfg.api_v1_prefix}/auth/email-otp/verify",
        f"{cfg.api_v1_prefix}/auth/phone-otp/request",
        f"{cfg.api_v1_prefix}/auth/phone-otp/verify",
        f"{cfg.api_v1_prefix}/auth/password/reset/request",
        f"{cfg.api_v1_prefix}/auth/password/reset/confirm",
        f"{cfg.api_v1_prefix}/invitations/verify",
        f"{cfg.api_v1_prefix}/invitations/accept",
        f"{cfg.api_v1_prefix}/institution-registrations",
    }

    @app.middleware("http")
    async def enforce_csrf_for_cookie_sessions(request: Request, call_next) -> Response:
        if request.method in {"POST", "PUT", "PATCH", "DELETE"}:
            has_bearer = (request.headers.get("authorization") or "").lower().startswith("bearer ")
            has_session_cookie = (
                cfg.access_cookie_name in request.cookies
                or cfg.refresh_cookie_name in request.cookies
            )
            if (
                has_session_cookie
                and not has_bearer
                and request.url.path not in csrf_exempt_paths
            ):
                cookie_csrf = request.cookies.get(cfg.csrf_cookie_name, "")
                header_csrf = request.headers.get(cfg.csrf_header_name, "")
                if not cookie_csrf or not header_csrf or not hmac.compare_digest(cookie_csrf, header_csrf):
                    return JSONResponse(
                        status_code=status.HTTP_403_FORBIDDEN,
                        content={
                            "error": {
                                "code": "csrf_validation_failed",
                                "message": "CSRF verification failed for cookie-authenticated request.",
                            }
                        },
                    )
        return await call_next(request)

    @app.middleware("http")
    async def add_security_headers(request: Request, call_next) -> Response:
        response: Response = await call_next(request)
        response.headers.setdefault("X-Content-Type-Options", "nosniff")
        response.headers.setdefault("X-Frame-Options", "DENY")
        response.headers.setdefault("Referrer-Policy", "no-referrer")
        response.headers.setdefault("Cache-Control", "no-store")
        return response

    register_exception_handlers(app)

    app.include_router(health.router)

    prefix = cfg.api_v1_prefix
    app.include_router(auth.router, prefix=prefix)
    app.include_router(invitations.router, prefix=prefix)
    app.include_router(registrations.router, prefix=prefix)
    app.include_router(users.router, prefix=prefix)
    app.include_router(platform.router, prefix=prefix)
    app.include_router(institutions.router, prefix=prefix)
    app.include_router(students.router, prefix=prefix)

    return app


app = create_app()
