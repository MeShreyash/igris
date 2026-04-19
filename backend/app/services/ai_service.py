from __future__ import annotations

import json

from openai import OpenAI

from app.core.config import settings


class AIService:
    def __init__(self) -> None:
        self.client = OpenAI(api_key=settings.openai_api_key) if settings.openai_api_key else None

    def parse_progress_summary(self, text: str) -> dict:
        if not self.client:
            return self._fallback_parse(text)

        response = self.client.responses.create(
            model=settings.openai_model,
            input=[
                {
                    "role": "system",
                    "content": [
                        {
                            "type": "input_text",
                            "text": (
                                "Extract completed, skipped, and partial task mentions from the user update. "
                                "Return strict JSON with keys completed, skipped, partial."
                            ),
                        }
                    ],
                },
                {
                    "role": "user",
                    "content": [{"type": "input_text", "text": text}],
                },
            ],
        )
        content = response.output_text
        return json.loads(content)

    def optimize_schedule(self, task_snapshot: list[dict], context: dict) -> dict:
        if not self.client:
            return {"recommendations": [], "reasoning": "AI optimization unavailable without OPENAI_API_KEY."}

        response = self.client.responses.create(
            model=settings.openai_model,
            input=[
                {
                    "role": "system",
                    "content": [
                        {
                            "type": "input_text",
                            "text": (
                                "Optimize a daily schedule for workload balance, deadlines, and deep-work placement. "
                                "Return concise JSON with recommendations and reasoning."
                            ),
                        }
                    ],
                },
                {
                    "role": "user",
                    "content": [
                        {"type": "input_text", "text": json.dumps({"tasks": task_snapshot, "context": context})}
                    ],
                },
            ],
        )
        return json.loads(response.output_text)

    def _fallback_parse(self, text: str) -> dict:
        normalized = text.lower()
        separators = [",", " and ", " but "]
        for separator in separators:
            normalized = normalized.replace(separator, "|")

        parts = [part.strip() for part in normalized.split("|") if part.strip()]
        result = {"completed": [], "skipped": [], "partial": []}

        for part in parts:
            if "completed" in part or "done" in part:
                result["completed"].append(part.replace("completed", "").replace("done", "").strip())
            elif "skipped" in part:
                result["skipped"].append(part.replace("skipped", "").strip())
            elif "partial" in part or "started" in part:
                cleaned = part.replace("partial", "").replace("started", "").strip()
                result["partial"].append(cleaned)

        return {key: [item for item in value if item] for key, value in result.items()}

