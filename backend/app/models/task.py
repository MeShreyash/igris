from __future__ import annotations

import uuid
from datetime import datetime

from sqlalchemy import Boolean, DateTime, Enum, ForeignKey, Integer, String, Text
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin
from app.models.enums import EnergyLevel, TaskPriority, TaskStatus


class Task(Base, TimestampMixin):
    __tablename__ = "tasks"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        nullable=False,
        index=True,
        default=lambda: uuid.UUID("00000000-0000-0000-0000-000000000001"),
    )
    title: Mapped[str] = mapped_column(String(255), nullable=False)
    duration: Mapped[int] = mapped_column(Integer, nullable=False)
    priority: Mapped[TaskPriority] = mapped_column(Enum(TaskPriority, name="task_priority"), nullable=False)
    deadline: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    energy_level: Mapped[EnergyLevel] = mapped_column(
        Enum(EnergyLevel, name="energy_level"),
        nullable=False,
        default=EnergyLevel.MEDIUM,
    )
    is_fixed: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    can_split: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    buffer_time: Mapped[int] = mapped_column(Integer, default=15, nullable=False)
    status: Mapped[TaskStatus] = mapped_column(
        Enum(TaskStatus, name="task_status"),
        default=TaskStatus.PENDING,
        nullable=False,
    )
    goal_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("goals.id", ondelete="SET NULL"),
        nullable=True,
    )
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    reschedule_count: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    alarm_enabled: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    today_order: Mapped[int | None] = mapped_column(Integer, nullable=True)
    queue_order: Mapped[int | None] = mapped_column(Integer, nullable=True)

    goal = relationship("Goal", back_populates="tasks")
    pomodoro_sessions = relationship(
        "PomodoroSession",
        back_populates="task",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    time_blocks = relationship(
        "TimeBlock",
        back_populates="task",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
