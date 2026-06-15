from __future__ import annotations

import asyncio
from contextlib import suppress
from collections.abc import Iterable
from dataclasses import dataclass, field
from time import monotonic

from fastapi import WebSocket
from uuid import UUID

from app.core.logging import get_logger

logger = get_logger(__name__)


@dataclass(slots=True)
class ConnectionState:
    websocket: WebSocket
    user_id: UUID
    last_seen: float = field(default_factory=monotonic)


class TimelineHub:
    def __init__(self) -> None:
        self._connections: dict[WebSocket, ConnectionState] = {}
        self._lock = asyncio.Lock()
        self._heartbeat_task: asyncio.Task[None] | None = None

    async def connect(self, websocket: WebSocket, user_id: UUID) -> None:
        await websocket.accept()
        async with self._lock:
            self._connections[websocket] = ConnectionState(websocket=websocket, user_id=user_id)
        await self._safe_send(websocket, {"type": "timeline.connected"})

    async def disconnect(self, websocket: WebSocket) -> None:
        async with self._lock:
            self._connections.pop(websocket, None)
        with suppress(Exception):
            await websocket.close()

    async def touch(self, websocket: WebSocket) -> None:
        async with self._lock:
            state = self._connections.get(websocket)
            if state is not None:
                state.last_seen = monotonic()

    async def broadcast(self, payload: dict, *, user_id: UUID | None = None) -> None:
        async with self._lock:
            connections = [
                connection
                for connection in self._connections.values()
                if user_id is None or connection.user_id == user_id
            ]
        stale: list[WebSocket] = []
        for connection in connections:
            try:
                await self._safe_send(connection.websocket, payload)
            except Exception:
                stale.append(connection.websocket)
        for connection in stale:
            await self.disconnect(connection)

    async def start(self) -> None:
        if self._heartbeat_task is None:
            self._heartbeat_task = asyncio.create_task(self._heartbeat_loop())

    async def stop(self) -> None:
        if self._heartbeat_task is not None:
            self._heartbeat_task.cancel()
            with suppress(asyncio.CancelledError):
                await self._heartbeat_task
            self._heartbeat_task = None
        async with self._lock:
            sockets = list(self._connections)
        for websocket in sockets:
            await self.disconnect(websocket)

    async def _safe_send(self, websocket: WebSocket, payload: dict) -> None:
        try:
            await websocket.send_json(payload)
        except Exception:
            logger.warning("websocket_send_failed")
            raise

    async def _heartbeat_loop(self) -> None:
        while True:
            await asyncio.sleep(25)
            async with self._lock:
                connections = list(self._connections.values())
            for connection in connections:
                try:
                    await self._safe_send(connection.websocket, {"type": "ping"})
                except Exception:
                    await self.disconnect(connection.websocket)


timeline_hub = TimelineHub()
