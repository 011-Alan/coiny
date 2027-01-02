from pathlib import Path

from fastapi.testclient import TestClient
import pytest

from app.core.config import Settings, normalize_database_url
from app.core.database import get_db


def test_normalize_database_url_converts_render_schemes_to_psycopg_v3() -> None:
    assert (
        normalize_database_url("postgres://u:p@dpg-abc.render.com:5432/coiny_db")
        == "postgresql+psycopg://u:p@dpg-abc.render.com:5432/coiny_db"
    )
    assert (
        normalize_database_url("postgresql://u:p@dpg-abc.render.com/coiny_db")
        == "postgresql+psycopg://u:p@dpg-abc.render.com/coiny_db"
    )
    assert (
        normalize_database_url("postgresql+psycopg://u:p@localhost:5432/coiny_db")
        == "postgresql+psycopg://u:p@localhost:5432/coiny_db"
    )
    assert (
        normalize_database_url("sqlite+pysqlite:///:memory:")
        == "sqlite+pysqlite:///:memory:"
    )


def test_health_endpoint_verifies_database_and_hides_internals_on_failure(
    client: TestClient,
) -> None:
    ok = client.get("/health")
    assert ok.status_code == 200
    assert ok.json() == {
        "status": "ok",
        "service": "coiny-backend",
        "database": "connected",
    }

    class BrokenSession:
        def execute(self, _stmt):
            raise RuntimeError("secret-db-host.internal:5432 password=supersecret")

    def _broken_db():
        yield BrokenSession()

    prev = client.app.dependency_overrides.get(get_db)
    client.app.dependency_overrides[get_db] = _broken_db
    try:
        degraded = client.get("/health")
        assert degraded.status_code == 503
        body = degraded.json()
        assert body == {
            "status": "degraded",
            "service": "coiny-backend",
            "database": "unavailable",
        }
        assert "supersecret" not in degraded.text
        assert "secret-db-host" not in degraded.text
    finally:
        if prev is not None:
            client.app.dependency_overrides[get_db] = prev
        else:
            client.app.dependency_overrides.pop(get_db, None)


def test_production_safety_rejects_wildcard_cors_and_insecure_settings() -> None:
    with pytest.raises(RuntimeError, match="wildcard"):
        Settings(
            app_env="production",
            database_url="postgresql://user:strongpass@db.render.com/coiny",
            jwt_secret_key="a-very-strong-production-secret-key-32-chars-min",
            cookie_secure=True,
            cors_allowed_origins="*",
        ).validate_production_safety()

    with pytest.raises(RuntimeError, match="COOKIE_SECURE"):
        Settings(
            app_env="development",
            cookie_samesite="none",
            cookie_secure=False,
        ).validate_production_safety()

    with pytest.raises(RuntimeError, match="DEBUG"):
        Settings(
            app_env="production",
            debug=True,
            database_url="postgresql://user:strongpass@db.render.com/coiny",
            jwt_secret_key="a-very-strong-production-secret-key-32-chars-min",
            cookie_secure=True,
            cors_allowed_origins="https://coiny.example",
        ).validate_production_safety()

    with pytest.raises(RuntimeError, match="DATABASE_URL"):
        Settings(
            app_env="production",
            database_url="postgresql+psycopg://coiny_user:replace_with_db_password@localhost:5432/coiny_db",
            jwt_secret_key="a-very-strong-production-secret-key-32-chars-min",
            cookie_secure=True,
            cors_allowed_origins="https://coiny.example",
        ).validate_production_safety()

    # Valid Render production config passes cleanly
    Settings(
        app_env="production",
        debug=False,
        database_url="postgresql://coiny_user:realpass@dpg-123.oregon-postgres.render.com/coiny_db",
        jwt_secret_key="a-very-strong-production-secret-key-32-chars-min",
        cookie_secure=True,
        cookie_samesite="none",
        cors_allowed_origins="https://coiny-web.onrender.com",
        frontend_base_url="https://coiny-web.onrender.com",
        sms_provider="mock",
    ).validate_production_safety()


def test_render_blueprint_configuration() -> None:
    repo_root = Path(__file__).resolve().parents[2]
    blueprint = repo_root / "render.yaml"
    assert blueprint.exists(), "Root render.yaml Blueprint must exist"
    content = blueprint.read_text(encoding="utf-8")
    # Backend Web Service checks
    assert "alembic upgrade head && uvicorn" in content
    assert "preDeployCommand" not in content
    assert "healthCheckPath: /health" in content
    assert "rootDir: backend" in content
    assert "key: SMS_PROVIDER" in content
    assert 'value: "mock"' in content
    assert "--proxy-headers" in content
    # Frontend Static Site checks
    assert "name: coiny-web" in content
    assert "runtime: static" in content
    assert "buildCommand: bash scripts/render_build_web.sh" in content
    assert "staticPublishPath: build/web" in content
    assert "destination: /index.html" in content
    assert "key: COINY_API_BASE_URL" in content
    assert "key: COINY_GOOGLE_WEB_CLIENT_ID" in content

    build_script = repo_root / "scripts" / "render_build_web.sh"
    assert build_script.exists(), "scripts/render_build_web.sh must exist"
    script_text = build_script.read_text(encoding="utf-8")
    assert "flutter build web --release" in script_text
    assert "^https://" in script_text
    assert "localhost" in script_text
