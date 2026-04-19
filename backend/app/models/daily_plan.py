from __future__ import annotations

from datetime import date, datetime

from sqlalchemy import Date, DateTime, ForeignKey, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.session import Base
from app.models.base import TimestampMixin, UUIDMixin


class DailyPlan(UUIDMixin, TimestampMixin, Base):
    __tablename__ = "daily_plans"

    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    plan_date: Mapped[date] = mapped_column(Date, nullable=False, index=True)
    productive_minutes: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    overload_detected: Mapped[bool] = mapped_column(default=False, nullable=False)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)

    user = relationship("User", back_populates="plans")
    blocks = relationship("ScheduleBlock", back_populates="plan", cascade="all, delete-orphan")


class ScheduleBlock(UUIDMixin, TimestampMixin, Base):
    __tablename__ = "schedule_blocks"

    plan_id: Mapped[str] = mapped_column(ForeignKey("daily_plans.id", ondelete="CASCADE"), nullable=False, index=True)
    task_id: Mapped[str | None] = mapped_column(ForeignKey("tasks.id", ondelete="SET NULL"), nullable=True, index=True)
    title: Mapped[str] = mapped_column(String(255), nullable=False)
    start_time: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    end_time: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    kind: Mapped[str] = mapped_column(String(50), default="task", nullable=False)

    plan = relationship("DailyPlan", back_populates="blocks")
    task = relationship("Task", back_populates="schedule_blocks")
