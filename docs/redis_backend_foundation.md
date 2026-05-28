# Igris Redis Backend Foundation

## Current Tech Stack

- Backend API: FastAPI
- Runtime: Python 3.11+
- Data store: Redis as the MVP source of truth
- Async I/O: `redis.asyncio`, `asyncio`
- Realtime: WebSockets
- Background processing: Redis Streams workers, APScheduler for timed rebuilds
- Frontend: Flutter
- AI integration target: OpenAI APIs

## Target Folder Structure

```text
backend/app/
  api/
    routes/
  core/
  domain/
  redis/
  repositories/
  scheduler/
  services/
  websocket/
  workers/
  utils/
```

## High-Level Component Diagram

```mermaid
flowchart LR
    FE["Flutter Client"] --> API["FastAPI API Layer"]
    FE --> WS["WebSocket Gateway"]

    API --> SVC["Service Layer"]
    SVC --> REPO["Repository Layer"]
    SVC --> SCH["Scheduler Engines"]
    SVC --> Q["Queue Publisher"]

    REPO --> REDIS["Redis Primary Database"]
    Q --> REDIS
    WS --> REDIS

    REDIS --> TW["Timeline Data"]
    REDIS --> TS["Task / Goal Hashes"]
    REDIS --> ST["Streams / Queues"]
    REDIS --> MEM["Assistant Memory Lists"]
    REDIS --> STAT["Stats / Logs"]

    ST --> WRK["Workers"]
    WRK --> SCH
    WRK --> REPO
    WRK --> WS

    SCH --> TL["Timeline Rebuilder"]
    TL --> REPO
    REPO --> WS
```

## Layer Responsibilities

### API

- Validate request/response shapes
- Delegate only to services
- Never call Redis directly

### Services

- Orchestrate CRUD, scheduling, queueing, stats, and assistant memory
- Emit reschedule events after task/goal mutations
- Coordinate timeline replacement and websocket broadcast

### Scheduler

- `scoring_engine.py`
- `progress_engine.py`
- `scheduling_engine.py`
- `timeline_reconstructor.py`

These modules are pure business logic and do not know about Redis.

### Repositories

- Only Redis I/O
- Return domain models, not raw dicts
- Hide key names and serialization details

### Workers

- Consume Redis Streams
- Run idempotent scheduling, notification, and stats jobs
- Ack only after successful completion

### WebSocket

- Maintain live client sessions
- Broadcast task/timeline updates
- Keep payloads event-oriented and small

## Redis Key Architecture

Naming convention:

```text
igris:{entity}:{scope}:{id}
```

### Entity Keys

```text
igris:task:{task_id}                       -> HASH
igris:goal:{goal_id}                       -> HASH
igris:notification:{notification_id}       -> HASH
```

### Relationship Keys

```text
igris:user:{user_id}:tasks                 -> SET(task_id)
igris:user:{user_id}:goals                 -> SET(goal_id)
igris:user:{user_id}:task_stack            -> ZSET(task_id => stack_rank)
igris:user:{user_id}:task_scores           -> ZSET(task_id => computed_score)
```

### Timeline Keys

```text
igris:timeline:{user_id}:{date}            -> ZSET(block_id => start_timestamp)
igris:timeline_blocks:{user_id}:{date}     -> HASH(block_id => serialized block json)
igris:schedule_revision:{user_id}:{date}   -> STRING revision counter
```

### Stats / Logs

```text
igris:stats:{user_id}:{date}               -> HASH
igris:productivity:log:{user_id}:{date}    -> LIST or STREAM
```

### Assistant Memory

```text
igris:assistant:memory:{user_id}           -> LIST(serialized entries)
```

### Streams / Queues

```text
igris:queue:reschedule                     -> STREAM
igris:queue:notification                   -> STREAM
igris:queue:stats                          -> STREAM
igris:queue:assistant                      -> STREAM
```

### Realtime / Coordination

```text
igris:ws:sessions:{user_id}                -> SET(connection ids)
igris:lock:timeline:{user_id}:{date}       -> STRING with TTL
igris:lock:reschedule:{user_id}            -> STRING with TTL
```

## Scheduling Access Strategy

### Fast Reads

For today timeline:

1. `ZRANGE igris:timeline:{user_id}:{date}`
2. `HMGET igris:timeline_blocks:{user_id}:{date} {block_ids...}`
3. Rehydrate `DaySchedule`

This avoids scanning all tasks and avoids runtime joins.

### Fast Writes

Task create/update/delete:

1. Update task HASH
2. Update user relationship SET/ZSET
3. Push `reschedule.requested` event to `igris:queue:reschedule`
4. Worker rebuilds only affected timeline window

## Timeline Reconstruction Strategy

Timelines are optimized projections, not the only source of truth.

They can be reconstructed from:

- task hashes
- user task membership sets
- task stack zset
- event streams
- productivity logs

Recovery path:

1. Fetch tasks for user
2. Fetch locked/fixed blocks from timeline hash
3. Replay recent schedule events if needed
4. Rebuild timeline projection
5. Atomically replace sorted-set/hash pair

## Atomic Timeline Replacement

Recommended write flow:

1. Acquire `igris:lock:timeline:{user_id}:{date}`
2. Build new `DaySchedule` in memory
3. Write temporary keys
4. `RENAME` temp keys into canonical keys or replace in a MULTI/EXEC block
5. Increment revision
6. Broadcast `timeline.updated`

## Queue and Worker Architecture

```mermaid
flowchart LR
    EVT["Task / Goal / Drag Events"] --> RS["igris:queue:reschedule"]
    EVT --> NT["igris:queue:notification"]
    EVT --> ST["igris:queue:stats"]
    EVT --> AS["igris:queue:assistant"]

    RS --> RW["Reschedule Worker"]
    NT --> NW["Notification Worker"]
    ST --> SW["Stats Worker"]
    AS --> AW["Assistant Worker"]

    RW --> RT["Redis Timeline Projection"]
    RW --> WS["WebSocket Broadcast"]
    SW --> SNAP["Daily Stats Snapshots"]
```

### Worker Rules

- Idempotent: same message can be replayed safely
- Retry-safe: processing must check current revision before overwrite
- Replay-safe: stream data is append-only and can rebuild downstream projections

## WebSocket Event Design

Recommended envelope:

```json
{
  "event": "timeline.updated",
  "user_id": "uuid",
  "created_at": "iso-datetime",
  "payload": {
    "date": "2026-05-14",
    "revision": 12,
    "changed_task_ids": ["..."]
  }
}
```

Primary websocket events:

- `timeline.updated`
- `task.updated`
- `task.deleted`
- `queue.recomputed`
- `stats.updated`
- `notification.due`

## Drag / Drop Data Flow

### Queue -> Today

1. Client sends placement intent
2. Task service updates task scheduling hint
3. Service publishes `reschedule.requested`
4. Worker recomputes only affected date window
5. Timeline repository replaces day projection
6. WebSocket broadcasts updated revision

### Today -> Queue

1. Client clears scheduled placement
2. Task returns to `task_stack` zset
3. Worker rebuilds today schedule
4. Lower-priority tasks may shift forward automatically

## Failure Handling

### Distributed Locks

- Use short-lived Redis locks for schedule rebuild
- Lock key includes `user_id` and target date
- Locks must include owner token for safe release

### Stale Job Detection

- Each rebuild writes schedule revision
- Worker compares current revision before overwrite
- If stale, discard result and reread current state

### Timeline Corruption Recovery

- Delete only projection keys, never entity hashes first
- Rebuild from tasks + fixed blocks + event stream

### Replayable Events

- Streams are durable append-only logs
- Consumer groups allow restart/recovery without data loss

## Cache Invalidation Strategy

Redis is the source of truth, so the main invalidation concern is projection invalidation:

- Task/goal update invalidates:
  - task score zset
  - affected day timeline
  - relevant stats snapshot
- Timeline replacement increments revision
- Clients treat revision as optimistic concurrency hint

## Migration Strategy to MongoDB / Postgres

The key guardrail is already in place:

- Services depend on repository interfaces
- Repositories return domain models
- Scheduler engines are storage-agnostic

Migration path:

1. Add `PostgresTaskRepository`, `MongoTaskRepository`, etc.
2. Keep domain models unchanged
3. Swap DI bindings in service construction
4. Retain Redis for cache/queue/websocket fanout if desired

## Scaling Notes

- Partition users naturally by key prefix
- Streams allow horizontal workers per consumer group
- Timeline reads stay O(log n + m) from ZSET + HMGET
- Task stack and score ZSETs make rescheduling selection cheap
- Assistant memory stays bounded with `LTRIM`

## Recommended MVP Rollout Order

1. Redis client + keys
2. Task / goal repositories
3. Timeline repository
4. Reschedule stream publishing
5. Reschedule worker
6. WebSocket updates
7. Stats snapshots
8. Assistant memory
