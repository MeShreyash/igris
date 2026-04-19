import enum


class TaskStatus(str, enum.Enum):
    pending = "pending"
    in_progress = "in_progress"
    completed = "completed"
    skipped = "skipped"
    partial = "partial"


class TaskType(str, enum.Enum):
    deep_work = "deep_work"
    light_work = "light_work"
    admin = "admin"

