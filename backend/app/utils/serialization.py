from __future__ import annotations

from datetime import date, datetime
from typing import TypeVar

import orjson
from pydantic import BaseModel

T = TypeVar("T", bound=BaseModel)


def encode_datetime(value: datetime | date | None) -> str | None:
    if value is None:
        return None
    return value.isoformat()


def encode_model(model: BaseModel) -> str:
    return orjson.dumps(model.model_dump(mode="json")).decode("utf-8")


def decode_model(raw: str, model_type: type[T]) -> T:
    return model_type.model_validate(orjson.loads(raw))
