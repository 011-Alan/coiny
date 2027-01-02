#!/usr/bin/env bash
# Reproducible Render Static Site build script for Coiny Flutter Web.
#
# Installs the pinned Flutter SDK matching pubspec.yaml (Flutter 3.50.4 / Dart 3.14.4),
# validates public frontend build configuration (never accepting backend secrets),
# and builds the production SPA into build/web.
set -euo pipefail

FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.4}"
FLUTTER_HOME="${FLUTTER_HOME:-${PWD}/.flutter-sdk}"

if [[ -z "${COINY_API_BASE_URL:-}" ]]; then
  echo "ERROR: COINY_API_BASE_URL environment variable must be set to your HTTPS Render backend URL." >&2
  exit 1
fi

if [[ ! "${COINY_API_BASE_URL}" =~ ^https:// ]]; then
  echo "ERROR: COINY_API_BASE_URL must use https:// for production web builds." >&2
  exit 1
fi

if [[ "${COINY_API_BASE_URL}" =~ localhost|127\.0\.0\.1|app\.coiny\.example ]]; then
  echo "ERROR: COINY_API_BASE_URL cannot point to localhost, 127.0.0.1, or placeholder domains." >&2
  exit 1
fi

if [[ -z "${COINY_GOOGLE_WEB_CLIENT_ID:-}" ]]; then
  echo "WARNING: COINY_GOOGLE_WEB_CLIENT_ID is empty. Google Sign-In on Web will be disabled until configured." >&2
fi

if [[ ! -x "${FLUTTER_HOME}/bin/flutter" ]]; then
  echo "Installing Flutter SDK ${FLUTTER_VERSION} into ${FLUTTER_HOME}..."
  git clone --depth 1 --branch "${FLUTTER_VERSION}" https://github.com/flutter/flutter.git "${FLUTTER_HOME}"
else
  echo "Reusing cached Flutter SDK at ${FLUTTER_HOME}"
fi

export PATH="${FLUTTER_HOME}/bin:${PATH}"

flutter --version
flutter config --enable-web --no-analytics
flutter pub get

flutter build web --release \
  --dart-define="COINY_API_BASE_URL=${COINY_API_BASE_URL}" \
  --dart-define="COINY_GOOGLE_WEB_CLIENT_ID=${COINY_GOOGLE_WEB_CLIENT_ID:-}"

if [[ ! -f "build/web/index.html" ]]; then
  echo "ERROR: build/web/index.html was not generated." >&2
  exit 1
fi

echo "Coiny Flutter Web build complete: build/web"
