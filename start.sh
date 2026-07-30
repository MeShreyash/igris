#!/usr/bin/env bash
# Igris one-shot start script (macOS / Linux / Git Bash).
# Creates a venv, installs deps, starts the server on http://127.0.0.1:8000
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKEND="$ROOT/backend"
VENV="$BACKEND/.venv"

cd "$BACKEND"

if ! command -v python3 >/dev/null 2>&1; then
  echo "[Igris] python3 not found. Install Python 3.10+ and re-run." >&2
  exit 1
fi

if [ ! -x "$VENV/bin/python" ]; then
  echo "[Igris] Creating virtual environment at $VENV"
  python3 -m venv "$VENV"
fi

PY="$VENV/bin/python"

echo "[Igris] Installing dependencies (first run may take a minute)..."
"$PY" -m pip install --upgrade pip >/dev/null
"$PY" -m pip install -r requirements.txt

export APP_ENV=development
export DEBUG=false
export REDIS_REQUIRED=false
export REQUIRE_DATABASE=true
export AUTO_CREATE_TABLES=true
export DATABASE_URL="sqlite+aiosqlite:///./igris.db"
export CORS_ORIGINS="http://localhost:8000,http://127.0.0.1:8000"

echo
echo "============================================================"
echo "  Igris is starting at http://127.0.0.1:8000"
echo "  API docs:              http://127.0.0.1:8000/docs"
echo "  Data file:             $BACKEND/igris.db  (SQLite, persistent)"
echo "  Press Ctrl+C to stop."
echo "============================================================"
echo

exec "$PY" -m uvicorn app.main:app --host 127.0.0.1 --port 8000
