from typing import Annotated

from fastapi import APIRouter, Depends, status
from fastapi.responses import JSONResponse
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.core.database import get_db

router = APIRouter(tags=["health"])


@router.get("/health")
def health_check(db: Annotated[Session, Depends(get_db)]):
    """Lightweight production health check verifying API liveness and database availability
    without exposing credentials, hostnames, or internal configuration."""
    try:
        db.execute(text("SELECT 1"))
    except Exception:
        return JSONResponse(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            content={
                "status": "degraded",
                "service": "coiny-backend",
                "database": "unavailable",
            },
        )
    return {
        "status": "ok",
        "service": "coiny-backend",
        "database": "connected",
    }
