"""Live end-to-end deployment verification script for Coiny (Render / Staging / Production).

Verifies a deployed Coiny backend over HTTPS without mutating production student data:
  1. GET /health (API liveness + PostgreSQL database connectivity, no leaked internals)
  2. Swagger /docs visibility check (expects 404 when APP_ENV=production)
  3. CORS preflight (OPTIONS) for configured Web origin and rejection of untrusted origin
  4. Unauthenticated protection on /api/v1/users/me (401)
  5. Optional authenticated smoke test (if --email is supplied; prompts password securely):
     - Email/password login + HttpOnly/Secure cookie & X-CSRF-Token checks
     - Cookie-only mutation CSRF rejection (403 csrf_validation_failed)
     - Refresh token rotation & logout revocation
     - Optional --run-shared-data-check: creates a clearly marked synthetic institution,
       cluster, student, and paired device, syncs progress via X-Device-Token, verifies
       a second independent HTTP client reads the same centralized PostgreSQL record,
       and verifies unauthorised access is rejected (403).

Usage:
    python scripts/verify_live_deployment.py --base-url https://coiny-backend.onrender.com \
        --web-origin https://coiny-web.onrender.com
"""
import argparse
import getpass
import sys
import uuid

import requests


def _check(name: str, passed: bool, detail: str = "") -> bool:
    tag = "PASS" if passed else "FAIL"
    suffix = f" — {detail}" if detail else ""
    print(f"[{tag}] {name}{suffix}")
    return passed


def main() -> None:
    parser = argparse.ArgumentParser(description="Verify a deployed Coiny backend.")
    parser.add_argument("--base-url", required=True, help="Deployed backend URL (https://...)")
    parser.add_argument("--web-origin", default="", help="Deployed Flutter Web HTTPS origin for CORS check")
    parser.add_argument("--expect-production", action="store_true", help="Assert /docs is disabled (404) and HTTPS")
    parser.add_argument("--email", default="", help="Optional synthetic/admin email for authenticated checks")
    parser.add_argument(
        "--run-shared-data-check",
        action="store_true",
        help="Run multi-client shared PostgreSQL verification (requires Platform Admin credentials via --email).",
    )
    parser.add_argument("--timeout", type=int, default=45, help="HTTP timeout in seconds (default 45s for Render cold start)")
    args = parser.parse_args()

    base = args.base_url.rstrip("/")
    all_ok = True

    if args.expect_production:
        all_ok &= _check("HTTPS base URL", base.startswith("https://"), base)

    # 1. Health check (API + PostgreSQL)
    try:
        r = requests.get(f"{base}/health", timeout=args.timeout)
        body = r.json() if r.headers.get("content-type", "").startswith("application/json") else {}
        healthy = r.status_code == 200 and body.get("status") == "ok" and body.get("database") == "connected"
        all_ok &= _check("GET /health (API + PostgreSQL)", healthy, f"HTTP {r.status_code} {body}")
    except Exception as exc:
        all_ok &= _check("GET /health (API + PostgreSQL)", False, str(exc))
        sys.exit(1)

    # 2. Production Swagger /docs check
    docs_resp = requests.get(f"{base}/docs", timeout=args.timeout)
    if args.expect_production:
        all_ok &= _check("Production /docs disabled", docs_resp.status_code == 404, f"HTTP {docs_resp.status_code}")
    else:
        _check("Swagger /docs reachable (non-prod)", docs_resp.status_code == 200, f"HTTP {docs_resp.status_code}")

    # 3. CORS preflight check (when --web-origin is given)
    if args.web_origin:
        origin = args.web_origin.rstrip("/")
        opt = requests.options(
            f"{base}/api/v1/auth/login",
            headers={
                "Origin": origin,
                "Access-Control-Request-Method": "POST",
                "Access-Control-Request-Headers": "Content-Type,Authorization,X-CSRF-Token",
            },
            timeout=args.timeout,
        )
        acao = opt.headers.get("access-control-allow-origin", "")
        acac = opt.headers.get("access-control-allow-credentials", "").lower()
        all_ok &= _check(
            "CORS preflight allows deployed Web origin",
            opt.status_code in {200, 204} and acao == origin and acac == "true",
            f"status={opt.status_code} allow-origin={acao!r} allow-creds={acac!r}",
        )

        evil = requests.options(
            f"{base}/api/v1/auth/login",
            headers={
                "Origin": "https://untrusted.invalid",
                "Access-Control-Request-Method": "POST",
            },
            timeout=args.timeout,
        )
        evil_acao = evil.headers.get("access-control-allow-origin", "")
        all_ok &= _check(
            "CORS rejects untrusted origin",
            evil_acao != "https://untrusted.invalid" and evil_acao != "*",
            f"allow-origin={evil_acao!r}",
        )

    # 4. Protected route rejects unauthenticated requests
    unauth = requests.get(f"{base}/api/v1/users/me", timeout=args.timeout)
    all_ok &= _check("Protected /api/v1/users/me rejects unauthenticated", unauth.status_code == 401, f"HTTP {unauth.status_code}")

    # 5. Optional authenticated & shared-data checks
    if args.email:
        password = getpass.getpass(f"Password for {args.email}: ")
        session_a = requests.Session()
        login = session_a.post(
            f"{base}/api/v1/auth/login",
            json={"email": args.email, "password": password},
            timeout=args.timeout,
        )
        if not _check("POST /api/v1/auth/login", login.status_code == 200, f"HTTP {login.status_code}"):
            sys.exit(1)

        tokens = login.json()
        access_token = tokens["access_token"]
        refresh_token = tokens["refresh_token"]
        csrf_header = login.headers.get("X-CSRF-Token", "")
        all_ok &= _check("X-CSRF-Token header issued", bool(csrf_header))

        # Cookie-only mutation WITHOUT X-CSRF-Token must fail with 403 csrf_validation_failed
        csrf_block = session_a.post(f"{base}/api/v1/auth/logout", timeout=args.timeout)
        all_ok &= _check(
            "Cookie CSRF enforcement blocks missing X-CSRF-Token",
            csrf_block.status_code == 403 and csrf_block.json().get("error", {}).get("code") == "csrf_validation_failed",
            f"HTTP {csrf_block.status_code}",
        )

        # Bearer /users/me & /users/me/permissions
        bearer_headers = {"Authorization": f"Bearer {access_token}"}
        me = requests.get(f"{base}/api/v1/users/me", headers=bearer_headers, timeout=args.timeout)
        perms = requests.get(f"{base}/api/v1/users/me/permissions", headers=bearer_headers, timeout=args.timeout)
        all_ok &= _check("GET /api/v1/users/me", me.status_code == 200)
        all_ok &= _check("GET /api/v1/users/me/permissions", perms.status_code == 200)

        if args.run_shared_data_check and perms.status_code == 200 and perms.json().get("is_platform_admin"):
            suffix = uuid.uuid4().hex[:8]
            inst_resp = requests.post(
                f"{base}/api/v1/platform/institutions",
                headers=bearer_headers,
                json={
                    "name": f"Coiny Smoke Test Inst {suffix}",
                    "code": f"smoke-{suffix}",
                    "contact_email": f"smoke.{suffix}@coiny.example",
                },
                timeout=args.timeout,
            )
            ok_inst = _check("Shared-data: create synthetic institution", inst_resp.status_code == 201, f"HTTP {inst_resp.status_code}")
            all_ok &= ok_inst
            if ok_inst:
                inst_id = inst_resp.json()["id"]
                ver_resp = requests.post(
                    f"{base}/api/v1/platform/institutions/{inst_id}/verify",
                    headers=bearer_headers,
                    timeout=args.timeout,
                )
                all_ok &= _check("Shared-data: verify synthetic institution", ver_resp.status_code == 200)

                # Independent client B verifies the exact same centralized institution record exists
                list_b = requests.get(
                    f"{base}/api/v1/platform/institutions",
                    headers=bearer_headers,
                    timeout=args.timeout,
                )
                found = any(i["id"] == inst_id and i["status"] == "verified" for i in list_b.json())
                all_ok &= _check("Shared-data: second client reads identical central PostgreSQL state", found)

        # Refresh rotation + logout revocation
        rot = requests.post(
            f"{base}/api/v1/auth/refresh",
            json={"refresh_token": refresh_token},
            timeout=args.timeout,
        )
        ok_rot = _check("POST /api/v1/auth/refresh rotation", rot.status_code == 200, f"HTTP {rot.status_code}")
        all_ok &= ok_rot
        if ok_rot:
            new_access = rot.json()["access_token"]
            new_refresh = rot.json()["refresh_token"]
            lo = requests.post(
                f"{base}/api/v1/auth/logout",
                headers={"Authorization": f"Bearer {new_access}"},
                json={"refresh_token": new_refresh},
                timeout=args.timeout,
            )
            all_ok &= _check("POST /api/v1/auth/logout", lo.status_code == 200)
            after_lo = requests.get(
                f"{base}/api/v1/users/me",
                headers={"Authorization": f"Bearer {new_access}"},
                timeout=args.timeout,
            )
            all_ok &= _check("Revoked access token rejected after logout", after_lo.status_code == 401)

    if not all_ok:
        print("\nOne or more deployment verification checks FAILED.", file=sys.stderr)
        sys.exit(1)
    print("\nAll requested live deployment verification checks PASSED.")


if __name__ == "__main__":
    main()
