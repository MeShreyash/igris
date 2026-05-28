# Igris Goal Breakdown Engine

## Purpose

The Goal Breakdown Engine converts vague goals into psychologically sustainable execution structures:

```text
Goal
-> Objectives
-> Milestones
-> Execution Phases
-> Actionable Tasks
-> Daily Action Units
```

It is not a task explosion system.

It is a momentum-preserving planning layer that feeds the adaptive scheduler with high-quality execution units.

## Design Philosophy

The engine optimizes for:

- low cognitive resistance
- visible progress
- sustainable workload
- adaptability after misses
- behavioral consistency

The planning question is:

```text
What is the smallest meaningful next structure
that keeps long-term progress alive?
```

## Architecture

```mermaid
flowchart TD
    G["Goal Input + User Metadata"] --> INT["Goal Intelligence Engine"]
    INT --> DEC["Decomposition Engine"]
    DEC --> OBJ["Objective Generation"]
    OBJ --> MIL["Milestone Generation"]
    MIL --> TASK["Task Generation"]
    TASK --> PROG["Progressive Difficulty Engine"]
    PROG --> LOAD["Workload Modeling"]
    LOAD --> MOM["Momentum Engine"]
    MOM --> ADAPT["Adaptive Planning Engine"]
    ADAPT --> PLAN["Goal Plan"]
    PLAN --> MAP["Scheduler Integration Mapper"]
    MAP --> SCHED["Adaptive Scheduling Engine"]
```

## Core Modules

- [`backend/app/goal_breakdown/models.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/models.py)
- [`backend/app/goal_breakdown/intelligence.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/intelligence.py)
- [`backend/app/goal_breakdown/decomposition_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/decomposition_engine.py)
- [`backend/app/goal_breakdown/objective_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/objective_engine.py)
- [`backend/app/goal_breakdown/milestone_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/milestone_engine.py)
- [`backend/app/goal_breakdown/task_generation_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/task_generation_engine.py)
- [`backend/app/goal_breakdown/progression_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/progression_engine.py)
- [`backend/app/goal_breakdown/workload_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/workload_engine.py)
- [`backend/app/goal_breakdown/momentum_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/momentum_engine.py)
- [`backend/app/goal_breakdown/adaptation_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/adaptation_engine.py)
- [`backend/app/goal_breakdown/integration.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/integration.py)
- [`backend/app/goal_breakdown/orchestrator.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/orchestrator.py)

## 1. Goal Intelligence Framework

The intelligence layer classifies goals by:

- category
- complexity
- execution style
- consistency requirement
- cognitive intensity
- uncertainty level
- rough time horizon

### Categories

- `LEARNING`
- `HEALTH`
- `CAREER`
- `FITNESS`
- `FINANCE`
- `CREATIVE`
- `STARTUP`
- `HABIT`
- `TRANSFORMATION`
- `GENERAL`

### Complexity logic

Examples:

- vague identity goals like “become disciplined” lean `AMBIGUOUS`
- startup goals lean `HIGH`
- concrete short goals lean `LOW`

This matters because decomposition strategy should differ for:

- a structured exam-prep goal
- a habit loop
- a startup discovery process

## 2. Goal Decomposition Philosophy

The engine narrows ambiguity progressively:

### High-level goal

Intent, direction, aspiration.

### Objectives

Strategic progress dimensions.

### Milestones

Visible checkpoints that keep motivation alive.

### Tasks

Concrete actions with real execution friction reduced.

### Daily action units

Human-sized bundles that feel achievable in a real day.

This prevents the classic failure mode:

```text
big goal
-> giant flat task list
-> overwhelm
-> avoidance
```

## 3. Objective Generation Logic

Objectives are generated to be:

- measurable
- meaningful
- strategically sequenced
- linked to real progress

Example:

```text
Goal: Prepare for CAT

Objectives:
- Build foundations
- Deliberate practice
- Performance consolidation
- Revision system
```

Objectives also support dependency mapping so the system can enforce:

- fundamentals before advanced practice
- validation before building
- routine stability before intensity

## 4. Milestone Strategy

Milestones are not just “25%, 50%, 75%”.

They are designed as:

- progress markers
- confidence boosters
- psychological checkpoints

Milestone pacing depends on:

- estimated horizon
- goal complexity
- compression tolerance
- user burnout risk

Long goals get more milestones because large completion gaps destroy motivation.

## 5. Task Generation Logic

Tasks are generated from milestone intent and category templates.

Rules:

- concrete verbs
- measurable output
- bounded duration
- low ambiguity
- schedulable by the adaptive scheduler

Examples:

Bad:

```text
Study CAT
Work on startup
```

Good:

```text
Study one focused concept for CAT
Validate one assumption with real evidence
Review mistakes and create a short revision note
```

## 6. Progressive Difficulty System

The engine ramps difficulty instead of starting at maximum intensity.

### Early stages

- smaller durations
- higher quick-win bias
- simpler tasks
- more confidence support

### Later stages

- larger sessions
- deeper work
- more demanding output
- stronger performance orientation

This is handled in [`progression_engine.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/progression_engine.py).

## 7. Adaptive Planning Strategy

The plan adapts to:

- low consistency
- burnout risk
- fragile momentum
- avoidance patterns

Current adaptation logic:

- compress task duration under burnout risk
- front-load quick wins when consistency is weak
- reduce deep-work burden when avoidance risk is high

The plan gets lighter before it gets stricter.

## 8. Behavioral Momentum System

Momentum is treated as a first-class planning variable.

The engine intentionally:

- injects quick wins
- lowers startup friction
- reduces task intimidation
- keeps early completion confidence high

Why:

People rarely fail because the goal is impossible.
They fail because the next action feels too expensive.

## 9. Time and Workload Modeling

The workload engine converts user metadata into a sustainable planning profile:

- sustainable weekly hours
- max daily focus minutes
- preferred session duration
- burnout risk
- consistency score
- momentum score
- avoidance score

It then bundles tasks into `DailyActionUnit`s so output feels day-ready, not just scheduler-ready.

## 10. Failure and Recovery Handling

The engine is explicitly built to recover from:

- missed tasks
- weak consistency
- burnout periods
- overcommitment
- procrastination loops

It does not punish failure by adding more work.

Instead it:

- reduces task size
- increases quick-win density
- lowers psychological load
- keeps the plan moving

## 11. Dependency and Sequencing

Dependencies are represented explicitly on objectives and passed down into tasks.

Supported dependency behavior:

- hard dependency
- soft dependency
- sequence-first decomposition
- future parallel execution

Examples:

- learn basics before advanced topics
- validate problem before building product
- stabilize sleep before aggressive routines

## 12. Scheduler Integration

The breakdown engine feeds the scheduler through [`integration.py`](/Users/shreyashdubey/Projects/igris/backend/app/goal_breakdown/integration.py).

Each generated `ActionTask` is converted into scheduler-ready `AdaptiveTask` input with:

- duration
- priority
- energy requirement
- focus requirement
- execution confidence
- urgency
- goal importance
- context key
- dependencies
- consistency boost
- fatigue cost

This keeps the planning layer and scheduling layer decoupled but compatible.

## 13. Data Structures

Key models:

- `GoalInput`
- `GoalBlueprint`
- `Objective`
- `Milestone`
- `ExecutionPhase`
- `ActionTask`
- `DailyActionUnit`
- `UserPlanningProfile`
- `GoalPlan`

These keep strategic structure separate from schedulable execution units.

## 14. Pseudocode

```text
function build_plan(goal):
    blueprint = classify(goal)
    phases = build_phases(goal, blueprint)
    objectives = generate_objectives(goal, blueprint, phases)
    milestones = generate_milestones(goal, blueprint, objectives)
    tasks = generate_tasks(goal, blueprint, objectives, milestones)
    profile = build_workload_profile(goal.metadata)
    daily_units = group_tasks_into_daily_units(tasks, profile)

    plan = assemble(goal, blueprint, phases, objectives, milestones, tasks, daily_units, profile)
    plan = apply_momentum_shaping(plan)
    plan = apply_adaptive_adjustments(plan)
    plan.daily_units = regroup(plan.tasks, profile)

    return plan
```

## 15. Complexity

Most operations are lightweight:

- classification: `O(k)` over keyword groups
- objective/milestone generation: `O(n)`
- task generation: `O(n)`
- daily-unit bundling: `O(n log n)` worst-case if task sorting is applied

This is intentionally cheap enough for interactive replanning.

## 16. Future Extensibility

This architecture is built for future learning systems:

- completion history already enters scoring and adaptation
- planning profile can be learned per user
- category templates can evolve into model-assisted decomposition
- execution confidence can become predictive
- milestone compression can become deadline-sensitive
- avoidance patterns can become learned behavioral signals

The critical design choice is:

```text
keep intelligence modular,
keep decomposition deterministic enough to debug,
and let ML upgrade specific decision points later
instead of replacing the whole engine.
```
