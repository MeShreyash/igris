# Architecture

## Backend

- FastAPI for REST APIs
- SQLAlchemy models for `users`, `goals`, `tasks`, `daily_plans`, and `schedule_blocks`
- JWT authentication using `python-jose`
- Planner service for time blocking and overload detection
- Analytics service for completion and productivity metrics
- OpenAI-backed AI service for natural-language progress parsing and schedule optimization

## Frontend

- Flutter app with a single codebase for Web, iOS, and Android
- `provider` for state management
- `http` client for REST integration
- `speech_to_text` for voice capture
- Screens for authentication, dashboard, planner, goals, and analytics

## Scheduling model

- Tasks are ranked by goal priority, task priority, importance, and deadline urgency
- Deep-work tasks are placed into morning windows first
- Light-work tasks are moved toward evening windows
- Productive time is capped to reduce overload
- Rescheduling carries over incomplete and overdue work intelligently

