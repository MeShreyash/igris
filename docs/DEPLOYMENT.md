# Igris Deployment

## Backend architecture

The MVP backend is a FastAPI service backed by PostgreSQL for durable records and Redis for scheduling locks and timeline cache. Railway hosts the API, PostgreSQL, and Redis. The Flutter web build is deployed separately.

## Railway services

Create one Railway project with:

- Igris backend service rooted at `backend`
- Railway PostgreSQL service
- Railway Redis service

Railway reads `backend/railway.json`, installs `backend/requirements.txt`, uses Python from `backend/.python-version`, and starts:

```bash
uvicorn app.main:app --host 0.0.0.0 --port $PORT
```

## Required backend variables

Set these on the backend service:

```text
ENVIRONMENT=production
DEBUG=false
DATABASE_URL=${{Postgres.DATABASE_URL}}
REDIS_URL=${{Redis.REDIS_URL}}
REDIS_REQUIRED=true
REQUIRE_DATABASE=true
ALLOWED_ORIGINS=https://your-vercel-domain.example
API_VERSION=/api/v1
APP_VERSION=0.2.0
LOG_LEVEL=INFO
SECRET_KEY=<long-random-secret>
```

Optional:

```text
OPENAI_API_KEY=
OPENAI_MODEL=gpt-5-mini
```

The assistant keeps its rule-based fallback when `OPENAI_API_KEY` is absent.

## Deployment verification

Railway uses `/ready` as its health check. A healthy deployment returns HTTP 200 and reports both Redis and PostgreSQL as connected:

```bash
curl -i https://your-backend.example/ready
curl -i https://your-backend.example/health
```

`/health` reports dependency status for diagnostics. `/ready` returns HTTP 503 while a critical dependency is unavailable so Railway does not route traffic to an unhealthy instance.

Run the production smoke checks after every deployment:

```bash
curl https://your-backend.example/health
curl https://your-backend.example/ready
curl https://your-backend.example/api/v1/tasks
curl https://your-backend.example/api/v1/goals
curl https://your-backend.example/api/v1/timeline/today
curl -X POST https://your-backend.example/api/v1/reschedule
curl -X POST https://your-backend.example/api/v1/stats/mvp
```

Verify the WebSocket endpoint at `wss://your-backend.example/api/v1/timeline/ws`. WebSocket disconnects do not block REST timeline updates.

## CORS

`ALLOWED_ORIGINS` is a comma-separated list. Add the exact Vercel production and preview origins that need API access. Wildcard origins are rejected in production.

## Local parity

Use Python 3.11+:

```bash
cd backend
python3.11 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

Start local PostgreSQL and Redis before the API. Then verify `http://127.0.0.1:8000/ready`.

## Failure behavior

- Redis operations use a pooled async client with retries.
- Scheduling rebuilds use a Redis lock and return `scheduler_busy` instead of racing.
- PostgreSQL remains the durable timeline source; Redis timeline writes are cache updates and cannot corrupt SQL state.
- Timeline reads fall back to PostgreSQL when Redis is unavailable.
- Unexpected production errors return a generic structured response and are logged with a request ID.
