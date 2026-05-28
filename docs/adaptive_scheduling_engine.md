# Igris Adaptive Scheduling Engine

## Objective

Build a scheduling engine that optimizes for sustainable execution consistency, not raw task throughput.

The engine should:

- preserve momentum
- avoid anxiety-inducing overpacking
- recover locally after disruptions
- protect deep work
- keep schedules believable

## Design Principles

1. `Execution probability > abstract priority`
2. `Local repair > full rebuild`
3. `Focus preservation > fragmentation`
4. `Recovery behavior > punishment after misses`
5. `Projection outputs must stay cheap to recompute`

## Engine Topology

```mermaid
flowchart TD
    IN["Tasks + Fixed Events + User Profile"] --> SCORE["Task Scoring Heuristics"]
    IN --> REC["Recovery Engine"]
    SCORE --> TL["Timeline Generator"]
    REC --> TL
    TL --> PLACE["Placement + Clustering"]
    PLACE --> OVER["Overflow Engine"]
    OVER --> OUT["Timeline Result + Overflow Plan"]

    EVT["Realtime Trigger"] --> RES["Rescheduling Engine"]
    OUT --> RES
    RES --> TL
```

## Core Modules

- [`backend/app/scheduler/models.py`](/Users/shreyashdubey/Projects/igris/backend/app/scheduler/models.py)
- [`backend/app/scheduler/constants.py`](/Users/shreyashdubey/Projects/igris/backend/app/scheduler/constants.py)
- [`backend/app/scheduler/heuristics.py`](/Users/shreyashdubey/Projects/igris/backend/app/scheduler/heuristics.py)
- [`backend/app/scheduler/orchestrator.py`](/Users/shreyashdubey/Projects/igris/backend/app/scheduler/orchestrator.py)
- [`backend/app/scheduler/rescheduling_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/scheduler/rescheduling_engine.py)
- [`backend/app/scheduler/overflow_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/scheduler/overflow_engine.py)
- [`backend/app/scheduler/recovery_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/scheduler/recovery_engine.py)

## Scheduling Pipeline

### 1. Input normalization

Inputs:

- task list
- fixed events
- productivity profile
- recovery state
- trigger metadata

Normalize into:

- `AdaptiveTask`
- `FixedEvent`
- `SchedulingContext`

### 2. Recovery assessment

Before scoring, estimate whether the user is in:

- `NORMAL`
- `LIGHT`
- `RECOVERY`

Recovery influences:

- allowed schedule density
- deep work cap
- easy-win bias
- fatigue penalties

### 3. Window generation

Generate free windows by subtracting fixed events from the day horizon.

Then classify each window into:

- `PEAK`
- `STEADY`
- `RECOVERY`

### 4. Task scoring

For each task compute:

```text
total score =
  priority
  + urgency
  + execution probability
  + energy alignment
  + focus alignment
  + goal importance
  + consistency boost
  - fatigue cost
  - context switching penalty
```

### 5. Greedy placement

Sort tasks by score descending.

For each task:

1. search compatible windows in preferred order
2. choose best candidate by score
3. if full fit unavailable:
   - split if allowed
   - else overflow
4. reserve buffer after placement
5. update remaining windows

### 6. Overflow handling

Unscheduled tasks are categorized into:

- `CRITICAL`
- `FLEXIBLE`
- `BACKLOG`

Each overflow item carries a reason and deferment recommendation.

### 7. Local rescheduling

On trigger:

- preserve unaffected blocks
- isolate affected task set
- rebuild only the local region
- merge preserved and rebuilt blocks

## Weighted Heuristic Model

Current weight defaults in [`backend/app/scheduler/constants.py`](/Users/shreyashdubey/Projects/igris/backend/app/scheduler/constants.py):

```text
priority                    0.24
urgency                     0.18
execution probability       0.18
energy alignment            0.12
focus alignment             0.09
goal importance             0.08
consistency boost           0.06
fatigue cost                0.03
context switch penalty      0.02
```

These are intentionally configurable rather than hardcoded into the orchestration layer.

## Scoring Logic

### Priority

Normalize so higher urgency yields larger values:

```text
priority_score = (5 - priority) / 4
```

### Urgency

If deadline exists:

```text
urgency = exp(-3 * remaining / total)
```

Else:

```text
urgency = 0.2
```

### Execution Probability

Blend:

- recent completion history
- current completion confidence
- procrastination drag

This matters because a “perfect” task that the user is unlikely to do is often a bad immediate placement.

### Energy Alignment

Map `HIGH` energy tasks into `PEAK` windows first, and penalize them in recovery windows.

### Focus Alignment

Deep tasks require:

- peak windows
- sufficient uninterrupted duration

This protects high-quality focus blocks.

### Context Switching Penalty

Penalty if consecutive tasks require different context keys/tags.

This reduces schedule fragmentation and hidden switching costs.

## Timeline Generation Strategy

### Fixed events

These are non-negotiable anchor blocks.

Examples:

- meetings
- commute
- workout
- sleep

### Free windows

Free windows are computed by subtracting fixed events from the available day horizon.

Each free window has:

- start/end
- productivity zone
- fragmentation signal

### Recovery buffers

Buffers are added after scheduled work to:

- prevent collapse after overruns
- soften transitions
- absorb real-world interruptions

## Placement Heuristics

The scheduler prefers:

1. high-score tasks in compatible windows
2. context clustering
3. long contiguous windows for deep work
4. smaller windows for light/admin work
5. realistic density under current recovery mode

It avoids:

- placing deep work late in recovery windows
- consuming all slack early in the day
- overusing fragmented windows for heavy tasks

## Rescheduling Strategy

### Triggers

- task added
- task removed
- task skipped
- task delayed
- duration overrun
- calendar change
- day refresh

### Local rebuild approach

Instead of rebuilding the entire day:

1. preserve unaffected blocks
2. identify affected tasks and adjacent windows
3. rebuild only local region
4. merge with preserved schedule

This limits user confusion and reduces churn.

## Overflow Strategy

### Critical overflow

Tasks with near deadlines or essential importance.

Handling:

- compress nearby low-value blocks
- split if possible
- steal from soft buffers before deferring

### Flexible overflow

Important but movable tasks.

Handling:

- move to next viable day window
- cluster with similar context

### Backlog overflow

Low-confidence or lower-importance work.

Handling:

- return to backlog
- add re-entry boost later

## Recovery Strategy

Recovery mode exists to stop the engine from becoming punitive.

### Light mode

- reduce density moderately
- trim deep work load
- favor shorter wins

### Recovery mode

- strong density reduction
- prioritize easy completions
- cap deep work
- restore confidence first

## Edge Case Handling

### Entire missed days

- do not blindly push everything forward
- re-score all open tasks
- cap next-day density
- preserve only true criticals

### Overloaded schedules

- classify overflow
- protect high-value anchors
- defer flexible work

### Fragmented time

- use for light tasks only
- avoid placing deep-focus work into fragmented slots

### Conflicting deadlines

- separate by urgency and execution probability
- if both are critical, split softer one and preserve at least one win

### Excessive high-priority tasks

- priority inflation is normalized by execution probability and fatigue cost
- not every “high priority” task gets morning placement

### Dependency deadlocks

- unresolved dependencies should zero out placement eligibility
- emit them as structured overflow/dependency conflicts

## Pseudocode

```text
function build_timeline(context):
    recovery = evaluate_recovery(context.profile, context.tasks)
    windows = build_free_windows(context.fixed_events, context.profile)
    ranked_tasks = sort_by_dynamic_score(context.tasks, windows, recovery)

    timeline = []
    overflow = []
    prior_task = null

    for task in ranked_tasks:
        candidate = best_window(task, windows, prior_task, recovery)
        if candidate exists and within_density_limit(candidate, timeline, recovery):
            place(candidate, timeline)
            consume_window(candidate.window)
            prior_task = task
        else:
            overflow.append(classify_overflow(task))

    return timeline, overflow
```

## Complexity

Target complexity is approximately:

```text
window generation: O(f log f)
task sorting:      O(n log n)
placement scan:    O(n * w)
```

Where:

- `n` = tasks to schedule
- `w` = active free windows

Since `w` is typically small for a single day, this behaves close to `O(n log n)` in practice.

## Incremental Recomputation Strategy

Recompute scopes:

- task add/remove: only affected day window and overflow set
- delay/overrun: current block + adjacent windows
- missed task: current day + next candidate day
- fixed-event change: only overlapping blocks

This avoids full-day and full-week rebuilds on every event.

## Future ML Integration

This architecture is intentionally ML-ready:

- `SchedulingMetadata` can absorb learned features
- scoring weights can be user-tuned automatically
- execution probability can be replaced with model predictions
- recovery mode can be driven by behavioral classifiers

The important design choice is that ML augments scoring and prediction, not the whole control plane.
