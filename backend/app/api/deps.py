from app.storage.memory_store import MemoryStore, memory_store


def get_store() -> MemoryStore:
    return memory_store
