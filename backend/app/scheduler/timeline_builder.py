from __future__ import annotations

from datetime import date, datetime, time, timezone

from app.core.config import settings
from app.scheduler.models import FixedEvent, FreeWindow, ProductivityZone, SchedulingContext


class TimelineBuilder:
    def build_free_windows(
        self,
        *,
        day: date,
        fixed_events: list[FixedEvent],
        context: SchedulingContext,
    ) -> list[FreeWindow]:
        start = datetime.combine(
            day,
            time(settings.schedule_day_start_hour, 0),
            tzinfo=timezone.utc,
        )
        end = datetime.combine(
            day,
            time(settings.schedule_day_end_hour, 0),
            tzinfo=timezone.utc,
        )
        windows: list[FreeWindow] = []
        cursor = start
        for event in sorted(fixed_events, key=lambda item: item.start_time):
            if event.end_time <= start or event.start_time >= end:
                continue
            bounded_start = max(event.start_time, start)
            bounded_end = min(event.end_time, end)
            if bounded_start > cursor:
                windows.append(self._make_window(cursor, bounded_start, context))
            cursor = max(cursor, bounded_end)
        if cursor < end:
            windows.append(self._make_window(cursor, end, context))
        return [
            window
            for window in windows
            if window.duration_minutes >= settings.adaptive_min_window_minutes
        ]

    def _make_window(
        self,
        start_time: datetime,
        end_time: datetime,
        context: SchedulingContext,
    ) -> FreeWindow:
        hour = start_time.hour
        pattern = context.profile.energy_pattern
        if pattern.peak_start.hour <= hour < pattern.peak_end.hour:
            zone = ProductivityZone.PEAK
        elif pattern.steady_start.hour <= hour < pattern.steady_end.hour:
            zone = ProductivityZone.STEADY
        else:
            zone = ProductivityZone.RECOVERY
        duration_minutes = max(int((end_time - start_time).total_seconds() // 60), 0)
        fragmentation_index = 0.0 if duration_minutes >= 90 else min((90 - duration_minutes) / 90, 1.0)
        return FreeWindow(
            start_time=start_time,
            end_time=end_time,
            zone=zone,
            fragmentation_index=fragmentation_index,
        )
