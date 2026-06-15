#!/usr/bin/env bash
set -euo pipefail

: "${API_BASE_URL:?API_BASE_URL must be configured in Vercel}"

if command -v flutter >/dev/null 2>&1; then
  FLUTTER_BIN="$(command -v flutter)"
else
  FLUTTER_ROOT="${FLUTTER_ROOT:-$PWD/.vercel_flutter}"
  if [[ ! -x "$FLUTTER_ROOT/bin/flutter" ]]; then
    git clone --depth 1 --branch 3.41.6 https://github.com/flutter/flutter.git "$FLUTTER_ROOT"
  fi
  FLUTTER_BIN="$FLUTTER_ROOT/bin/flutter"
fi

"$FLUTTER_BIN" config --no-analytics
"$FLUTTER_BIN" pub get
"$FLUTTER_BIN" build web --release --dart-define="API_BASE_URL=$API_BASE_URL"
