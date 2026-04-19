from __future__ import annotations

import logging

from app.models.task import Task

logger = logging.getLogger("igris.notifications")


class NotificationService:
    def evaluate_task(self, task: Task) -> None:
        if task.notification_enabled and task.scheduled_time is not None:
            logger.info(
                "Reminder scheduled for task %s at %s",
                task.id,
                task.scheduled_time.isoformat(),
            )

        if task.alarm_enabled and task.priority >= 4:
            logger.warning(
                "ALARM: High priority task %s requires attention",
                task.id,
            )
