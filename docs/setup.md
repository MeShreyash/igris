# Setup

## Backend

1. Create a Python virtual environment inside `/Users/shreyashdubey/Projects/igris/backend`.
2. Install dependencies:
   ```bash
   pip install -r requirements.txt
   ```
3. Copy `.env.example` to `.env` and update values.
4. Start PostgreSQL and create a database named `igris`.
5. Load the initial schema if you want a fast bootstrap:
   ```bash
   psql postgresql://igris:igris@localhost:5432/igris -f /Users/shreyashdubey/Projects/igris/database/schema.sql
   ```
6. Run the API:
   ```bash
   .venv313/bin/python -m uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
   ```
7. Seed sample data for local exploration:
   ```bash
   DEBUG=false .venv313/bin/python -m scripts.seed_sample_data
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
- `GET /api/v1/tasks`
- `POST /api/v1/tasks`
- `PUT /api/v1/tasks/{id}`
- `DELETE /api/v1/tasks/{id}`
- `POST /api/v1/reschedule`
- `GET /api/v1/timeline/today`
- `POST /api/v1/stats/mvp`
- `POST /api/v1/assistant/chat`
