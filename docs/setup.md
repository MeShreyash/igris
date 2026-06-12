# Setup

## Backend

Runtime target: Python 3.11+. The backend should not be run from the old Python 3.9 environment.

1. Create a Python virtual environment inside `/Users/shreyashdubey/Projects/igris/backend`.
   ```bash
   cd /Users/shreyashdubey/Projects/igris/backend
   python3.11 -m venv .venv
   source .venv/bin/activate
   ```
2. Install dependencies:
   ```bash
   pip install -r requirements.txt
   ```
3. Copy `.env.example` to `.env` and update values.
4. Start Redis locally. Either of these is fine:
   ```bash
   redis-server
   ```
   or
   ```bash
   docker run --name igris-redis -p 6379:6379 redis:7
   ```
5. Start PostgreSQL and create a database named `igris`.
6. Load the initial schema if you want a fast bootstrap:
   ```bash
   psql postgresql://igris:igris@localhost:5432/igris -f /Users/shreyashdubey/Projects/igris/database/schema.sql
   ```
7. Run the API:
   ```bash
   .venv/bin/python -m uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
   ```
8. Verify health:
   ```bash
   curl -s http://127.0.0.1:8000/health
   ```
9. Seed sample data for local exploration:
   ```bash
   DEBUG=false .venv/bin/python -m scripts.seed_sample_data
   ```

## Frontend

1. Install Flutter SDK.
2. From `/Users/shreyashdubey/Projects/igris/frontend`, run:
   ```bash
   flutter pub get
   flutter run --dart-define=API_BASE_URL=http://localhost:8000/api/v1
   ```
3. For web specifically:
   ```bash
   flutter run -d chrome --web-hostname localhost --web-port 3000 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
   ```
4. Build the web app:
   ```bash
   flutter build web --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
   ```

## API surface

- `GET /api/v1/goals`
- `POST /api/v1/goals`
- `POST /api/v1/goals/{goal_id}/breakdown`
- `POST /api/v1/goals/{goal_id}/breakdown/materialize`
- `GET /api/v1/tasks`
- `POST /api/v1/tasks`
- `PUT /api/v1/tasks/{id}`
- `DELETE /api/v1/tasks/{id}`
- `POST /api/v1/reschedule`
- `GET /api/v1/timeline/today`
- `POST /api/v1/stats/mvp`
- `POST /api/v1/assistant/chat`
