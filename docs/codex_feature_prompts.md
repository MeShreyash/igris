# Codex Feature Prompts

These prompts are intentionally compact so future Codex runs can stay token-efficient while preserving the `Igris` product direction.

## 1. Goal Breakdown Wiring

```text
You are a Principal Backend Engineer working in the existing Igris repo.

Task:
- Wire the existing goal breakdown engine into the live FastAPI backend.
- Do not redesign the architecture.
- Preserve current API prefixes and SQLAlchemy task/goal flow.

Implement:
- POST /api/v1/goals/{goal_id}/breakdown
- POST /api/v1/goals/{goal_id}/breakdown/materialize

Rules:
- Reuse the existing app/goal_breakdown modules.
- Add only the missing schemas, service wiring, and route integration.
- Materialize generated tasks into the existing queue task model.
- Trigger reschedule after materialization.
- Add or update focused tests only.

Deliver:
- production-ready code
- minimal docs updates
- verification commands run locally if available
```

## 2. Redis-First Backend Consolidation

```text
You are a Principal Backend Engineer working in the existing Igris repo.

Task:
- Continue migrating active backend flows toward the Redis-first repository path.
- Keep current FastAPI contracts stable.
- Build incrementally on the current mixed SQLAlchemy/Redis backend.

Focus:
- identify one active route group still using SQLAlchemy directly
- add repository abstraction improvements
- keep scheduling and timeline flows deterministic
- do not introduce new infrastructure

Deliver:
- concrete code changes only
- no architecture rewrite
- verification and residual risks
```

## 3. Assistant Action Reliability

```text
You are a Senior Backend + Product Engineer working in Igris.

Task:
- Harden the assistant action pipeline already present in the repo.

Focus:
- structured assistant intents
- safer task/goal mutations
- schedule refresh after assistant actions
- better error handling
- compact API-safe response payloads

Rules:
- reuse current assistant route/service shape
- avoid large prompt payloads
- keep changes modular and testable
```

## 4. Today/Queue Frontend Polish Slice

```text
You are a Senior Flutter Engineer working in the existing Igris frontend.

Task:
- polish one execution-critical interaction slice without rewriting architecture.

Allowed focus areas:
- drag/drop smoothness
- optimistic rollback UX
- active pomodoro visibility
- schedule diff feedback

Rules:
- keep Provider-based state flow
- minimize rebuilds
- avoid broad UI redesigns
- verify with dart analyze
```

## 5. Stats and Analytics Expansion

```text
You are a Senior Backend Engineer working in the existing Igris repo.

Task:
- extend the live stats backend using current task, pomodoro, and timeline data.

Focus:
- execution consistency
- spillover / overflow metrics
- goal progress rollups
- lightweight API additions only where needed

Rules:
- preserve current stats route compatibility where possible
- keep calculations deterministic
- add focused tests
```

## Pomodoro Behavior Notes

- The current MVP supports one active Pomodoro session at a time.
- `Play` starts a 25-minute local focus timer and calls backend `start`.
- `Pause` pauses locally and closes the current backend session with `stop`.
- `Reset` clears the local timer and closes the backend session with `stop`.
- `Skip` resets the timer and triggers a timeline rebuild.
- Completing or skipping a task must clear any active timer for that task.
- The backend contract is start/stop/list only; pause/resume is modeled on the frontend by ending and later starting a new session.
