#!/usr/bin/env bash
set -euo pipefail

HOST="${HOST:-0.0.0.0}"
PORT="${PORT:-8000}"
WORKERS="${WORKERS:-1}"

exec python -m uvicorn app.main:app --host "${HOST}" --port "${PORT}" --workers "${WORKERS}"
