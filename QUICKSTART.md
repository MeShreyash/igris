# Igris — Quickstart

Run the whole thing as a webapp with persistent storage in one step. No Postgres, no Redis, no Flutter build.

## Requirements

- Python 3.10 or newer on PATH (`py -3 --version` on Windows, `python3 --version` on macOS/Linux)

## Start

**Windows**

```
start.bat
```

**macOS / Linux / Git Bash**

```
./start.sh
```

The script will:

1. Create a virtual environment at `backend/.venv` (first run only)
2. Install the Python dependencies
3. Start the FastAPI server on `http://127.0.0.1:8000`

Open `http://127.0.0.1:8000` in your browser. That's the Igris webapp.

- `http://127.0.0.1:8000/` — the webapp UI
- `http://127.0.0.1:8000/docs` — interactive API docs (Swagger)
- `http://127.0.0.1:8000/health` — liveness check
- `http://127.0.0.1:8000/ready` — readiness check

## What you can do

- **Add tasks** with duration, priority, energy level, deadline, and an optional goal
- **Complete or delete** tasks with one click
- **Group tasks under goals**
- **View today's timeline** — the adaptive scheduler builds it automatically every time you add or change a task
- **Rebuild the schedule** manually with the "Rebuild" button
- **Talk to the assistant** with natural language — e.g. "add task review notes tomorrow 5pm high priority", "complete review notes", "reschedule"

## Persistence

Data lives in a SQLite file at `backend/igris.db`. Stop the server and start it again — your tasks are still there.

Want to reset? Delete `backend/igris.db` and restart.

## Optional: switch to Postgres + Redis

The default is SQLite + in-process locking, so nothing external is needed. If you want the production-grade setup:

1. Create a `backend/.env` (copy `backend/.env.example`)
2. Set `DATABASE_URL=postgresql+asyncpg://user:pass@host:5432/dbname`
3. Set `REDIS_REQUIRED=true` and `REDIS_URL=redis://host:6379/0`
4. Restart

The code path is identical — only the persistence layer changes.

## Optional: AI assistant with OpenAI

The assistant works out of the box using a deterministic parser. To also enable OpenAI-powered progress parsing and schedule optimization:

1. Set `OPENAI_API_KEY=sk-...` in `backend/.env`
2. Restart

## Troubleshooting

- **"Python not found"** — install Python from https://www.python.org/downloads/ and re-run.
- **Port 8000 already in use** — kill the other process or run manually with a different port:

  ```
  backend\.venv\Scripts\python -m uvicorn app.main:app --port 8001
  ```

- **"Backend unreachable"** in the browser — make sure the server is actually running in the terminal you launched, and check the URL matches.
- **Fresh start** — delete `backend\.venv` and `backend\igris.db` then re-run `start.bat`.
