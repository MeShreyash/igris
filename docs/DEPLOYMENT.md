# Igris Staging Deployment Runbook

This runbook deploys the current Igris staging stack:

- Railway FastAPI backend rooted at `backend`
- Railway PostgreSQL and Redis services
- Vercel Flutter Web frontend rooted at `frontend`
- Android beta APK built locally against the Railway backend

The backend uses PostgreSQL for durable records and Redis for scheduling locks
and timeline cache. Deploy the backend before building either frontend target.

## 1. Prerequisites and release gate

Required:

- GitHub repository access to `MeShreyash/SYSTEM`
- Railway and Vercel accounts
- Flutter `3.41.6` for local Android builds
- `curl` and `jq` for the smoke-test commands

Before deploying:

```bash
git status --short
git log --oneline -3
git push origin main
```

Do not deploy a local-only commit. The Railway and Vercel services must use the
same Git revision. Record the deployed revision:

```bash
git rev-parse HEAD
```

## 2. Railway services

1. Create one Railway project and a `staging` environment.
2. Add a PostgreSQL service.
3. Add a Redis service.
4. Add a GitHub service from `MeShreyash/SYSTEM`.
5. Set the backend service root directory to `/backend`.
6. Confirm Railway detects `backend/railway.json`.
7. Generate a public domain for the backend service.

Railway reads `backend/requirements.txt`, uses Python from
`backend/.python-version`, and starts:

```bash
uvicorn app.main:app --host 0.0.0.0 --port $PORT
```

`backend/railway.json` configures `/ready` as Railway's health check. Do not
override the start command or health-check path unless the file changes.

### Railway backend variables

Set these on the backend service. Use Railway reference variables for the
database and Redis values rather than copying private credentials.

```text
ENVIRONMENT=production
DEBUG=false
DATABASE_URL=${{Postgres.DATABASE_URL}}
REDIS_URL=${{Redis.REDIS_URL}}
REDIS_REQUIRED=true
REQUIRE_DATABASE=true
ALLOWED_ORIGINS=https://<VERCEL_PRODUCTION_DOMAIN>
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

The Assistant remains usable through its rule-based fallback when
`OPENAI_API_KEY` is absent.

Railway injects `PORT`; do not set it manually. The app normalizes Railway's
`postgresql://` URL to the async SQLAlchemy driver.

### First backend deployment

Deploy the backend and inspect the Railway logs. Startup is successful only
when PostgreSQL and Redis initialize and Railway marks `/ready` healthy.

Set the deployed URL for the remaining commands:

```bash
export BACKEND_URL="https://<RAILWAY_BACKEND_DOMAIN>"
curl -fsS "$BACKEND_URL/health" | jq
curl -fsS "$BACKEND_URL/ready" | jq
```

Expected:

- `/health`: HTTP 200 with `status: ok`
- `/ready`: HTTP 200 with `status: ready`
- both responses show `redis: connected` and `database: connected`

Do not deploy the frontend while `/ready` returns HTTP 503.

## 3. Vercel Flutter Web deployment

1. Import `MeShreyash/SYSTEM` into Vercel.
2. Set the project root directory to `frontend`.
3. Leave framework preset as `Other`.
4. Set environment variable:

```text
API_BASE_URL=https://<RAILWAY_BACKEND_DOMAIN>/api/v1
```

5. Deploy.

`frontend/vercel.json` supplies:

- build command: `bash scripts/build_web.sh`
- output directory: `build/web`
- SPA rewrite to `/index.html`

The build script installs pinned Flutter `3.41.6` if Flutter is unavailable and
fails fast if `API_BASE_URL` is missing. Production builds cannot silently use
localhost.

After Vercel assigns the production domain:

1. Set Railway `ALLOWED_ORIGINS` to the exact Vercel origin.
2. Add any intentionally supported Vercel preview origins as comma-separated
   values.
3. Redeploy the Railway backend.
4. Verify `/ready` again.
5. Open the Vercel app and hard-refresh a route to verify the SPA rewrite.

Example:

```text
ALLOWED_ORIGINS=https://igris.example.vercel.app
```

Wildcard origins are rejected in production.

## 4. Android beta APK

Build the APK only after the Railway URL is stable:

```bash
cd frontend
flutter pub get
flutter build apk --release \
  --dart-define=API_BASE_URL=https://<RAILWAY_BACKEND_DOMAIN>/api/v1
```

Artifact:

```text
frontend/build/app/outputs/flutter-apk/app-release.apk
```

Share the APK through a private beta channel. Testers must allow installation
from the selected source. The Railway backend must remain online for the app to
work.

The current MVP APK uses debug signing for direct beta sharing. Replace it with
a protected release keystore before Play Store distribution. Never commit an
APK or signing key.

## 5. Post-deployment smoke test

### Beta user identity

The Flutter app generates an anonymous beta identity on first launch, persists
it in browser/device preferences, and sends it on every REST request:

```text
X-Igris-User-Id: beta-<random-id>
```

The timeline WebSocket sends the same identity as the `user_id` query
parameter. In production, scoped API and WebSocket routes reject missing or
invalid identities. Local development without a header falls back to the
legacy system user so existing demo data remains accessible.

To test two isolated users with `curl`, send two different safe header values.
To reset a beta identity, clear the site's local storage on web or clear the
Igris app data/reinstall the beta APK on Android. Resetting identity starts a
new empty data scope; it does not delete the previous scope.

Run read-only checks first:

```bash
export BACKEND_URL="https://<RAILWAY_BACKEND_DOMAIN>"
export API_URL="$BACKEND_URL/api/v1"

curl -fsS "$BACKEND_URL/health" | jq
curl -fsS "$BACKEND_URL/ready" | jq
curl -fsS "$API_URL/tasks" | jq
curl -fsS "$API_URL/goals" | jq
curl -fsS "$API_URL/timeline/today" | jq
curl -fsS -X POST "$API_URL/stats/mvp" \
  -H "Content-Type: application/json" -d '{}' | jq
curl -fsS -X POST "$API_URL/assistant/chat" \
  -H "Content-Type: application/json" \
  -d '{"message":"What should I do now?"}' | jq
```

Run the mutation flow in a disposable staging data set:

```bash
GOAL_ID="$(
  curl -fsS -X POST "$API_URL/goals" \
    -H "Content-Type: application/json" \
    -d '{"name":"Staging smoke goal","priority":3}' | jq -r '.id'
)"

TASK_ID="$(
  curl -fsS -X POST "$API_URL/tasks" \
    -H "Content-Type: application/json" \
    -d "{\"title\":\"Staging smoke task\",\"duration\":25,\"priority\":3,\"goal_id\":\"$GOAL_ID\"}" \
    | jq -r '.id'
)"

curl -fsS -X POST "$API_URL/reschedule" \
  -H "Content-Type: application/json" \
  -d '{"horizon_days":3}' | jq

curl -fsS -X POST "$API_URL/tasks/$TASK_ID/start" \
  -H "Content-Type: application/json" -d '{"is_break":false}' | jq

curl -fsS -X POST "$API_URL/tasks/$TASK_ID/stop" \
  -H "Content-Type: application/json" -d '{}' | jq

curl -fsS -X POST "$API_URL/goals/$GOAL_ID/breakdown" \
  -H "Content-Type: application/json" \
  -d '{"description":"Verify staging deployment","metadata":{}}' | jq

curl -fsS -X DELETE "$API_URL/tasks/$TASK_ID" | jq
curl -fsS -X DELETE "$API_URL/goals/$GOAL_ID" | jq
```

Then verify the user-facing flow on Vercel and Android:

1. Today, Queue, Stats, and Assistant load.
2. Create a task and plan it for Today.
3. Start, pause, and stop a Pomodoro.
4. Complete one task and skip another.
5. Confirm the timeline rebuilds without overlap.
6. Confirm Stats loads after mutations.
7. Run an Assistant fallback command.
8. Preview and materialize a goal breakdown.
9. Refresh the web app and restart Android; data still loads.
10. Confirm REST flows remain usable if the WebSocket disconnects.

WebSocket endpoint:

```text
wss://<RAILWAY_BACKEND_DOMAIN>/api/v1/timeline/ws
```

It accepts `ping` and returns a `pong` event. WebSocket failure must not block
REST timeline updates.

## 6. Troubleshooting

### Railway deployment or `/ready` fails

- Inspect Railway backend logs before changing code.
- Confirm service root is `/backend`.
- Confirm `DATABASE_URL` and `REDIS_URL` use Railway reference variables.
- Confirm `SECRET_KEY` is not the development default.
- Confirm `DEBUG=false` and `ENVIRONMENT=production`.
- `/ready` returns HTTP 503 whenever PostgreSQL or Redis is unavailable.

### CORS error in the web app

- Add the exact Vercel origin to `ALLOWED_ORIGINS`.
- Do not include paths or a trailing slash.
- Redeploy Railway after changing the variable.
- Do not use `*` in production.

### Vercel build fails

- Confirm project root is `frontend`.
- Confirm `API_BASE_URL` exists in the Vercel environment used by the build.
- Confirm the value includes the Railway HTTPS domain; `/api/v1` is normalized
  by the app if omitted.
- Inspect build logs for Flutter installation or dependency failures.

### Browser refresh returns 404

- Confirm `frontend/vercel.json` is active from the configured root directory.
- Confirm the output directory is `build/web`.

### Android cannot connect

- Rebuild the APK with the public Railway HTTPS domain, not localhost or
  `10.0.2.2`.
- Confirm the backend `/ready` endpoint is healthy from the phone's browser.
- Confirm the APK was rebuilt after the backend URL changed.

### Assistant reports unavailable

- Missing `OPENAI_API_KEY` is expected to use the rule-based fallback.
- Check `/api/v1/assistant/chat` directly before treating it as an OpenAI issue.

### Scheduler returns `scheduler_busy`

- Wait briefly and retry once.
- Check for a long-running rebuild or Redis lock issue if it persists.
- Do not repeatedly submit concurrent reschedule requests.

### WebSocket disconnects

- Confirm the URL uses `wss` with the HTTPS Railway domain.
- Verify REST task and timeline operations independently.
- A WebSocket outage is degraded realtime behavior, not a total app outage.

## 7. Rollback and release decision

Rollback the Railway or Vercel deployment to the previous known-good Git
revision if any of these occur:

- `/ready` remains unhealthy
- core task CRUD fails
- timeline rebuild creates invalid or overlapping results
- the web app cannot call the backend after CORS correction
- Android cannot load core data using the same backend URL

Staging is ready for the next beta-safety phase only when:

- Railway `/health` and `/ready` pass
- Vercel builds and loads against Railway
- the Android APK connects to Railway
- the smoke flow passes on web and Android
- no secrets, APKs, or environment files are committed

## 8. Current execution status

Repository configuration and local release builds are verified. Live staging
deployment cannot be executed until:

- the current release commits are pushed to GitHub
- Railway and Vercel projects/domains are provisioned
- Railway PostgreSQL/Redis reference variables are available
- the final Vercel origin is known for `ALLOWED_ORIGINS`

After those external values exist, execute this runbook top to bottom and
record the deployed Git revision and smoke-test results.
