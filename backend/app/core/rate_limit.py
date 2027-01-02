from collections import defaultdict, deque
from threading import Lock
import time
from typing import Protocol


class RateLimiter(Protocol):
    """Modular rate-limiter interface (in-memory default; replaceable with Redis)."""

    def check_and_record(self, key: str, max_attempts: int, window_seconds: int) -> tuple[bool, int]:
        """Return (allowed, retry_after_seconds)."""
        ...

    def reset(self, key: str | None = None) -> None:
        ...


class InMemoryRateLimiter:
    """Thread-safe sliding-window rate limiter for single-instance dev/test deployments."""

    def __init__(self) -> None:
        self._events: dict[str, deque[float]] = defaultdict(deque)
        self._lock = Lock()

    def check_and_record(self, key: str, max_attempts: int, window_seconds: int) -> tuple[bool, int]:
        now = time.monotonic()
        cutoff = now - window_seconds
        with self._lock:
            bucket = self._events[key]
            while bucket and bucket[0] <= cutoff:
                bucket.popleft()
            if len(bucket) >= max_attempts:
                retry_after = max(1, int(bucket[0] + window_seconds - now) + 1)
                return False, retry_after
            bucket.append(now)
            return True, 0

    def reset(self, key: str | None = None) -> None:
        with self._lock:
            if key is None:
                self._events.clear()
            else:
                self._events.pop(key, None)


_default_rate_limiter = InMemoryRateLimiter()


def get_rate_limiter() -> RateLimiter:
    return _default_rate_limiter
