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
   uvicorn app.main:app --reload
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
   flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000/api/v1
   ```

## API surface

- `POST /api/v1/signup`
- `POST /api/v1/login`
- `GET /api/v1/goals`
- `POST /api/v1/goals`
- `GET /api/v1/tasks`
- `POST /api/v1/tasks`
- `PATCH /api/v1/tasks/{id}`
- `POST /api/v1/plan-day`
- `POST /api/v1/reschedule`
- `POST /api/v1/voice-parse`
- `GET /api/v1/stats`
