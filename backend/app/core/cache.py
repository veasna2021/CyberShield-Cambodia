from functools import lru_cache

import redis

from .config import get_settings


def _normalize_redis_url(url: str) -> str:
    url = url.strip().strip('"').strip("'")
    if ".upstash.io" in url and url.startswith("redis://"):
        url = "rediss://" + url[len("redis://"):]
    return url


@lru_cache
def get_redis() -> redis.Redis:
    return redis.Redis.from_url(
        _normalize_redis_url(get_settings().redis_url),
        decode_responses=True,
        socket_timeout=5,
        socket_connect_timeout=5,
        retry_on_timeout=True,
    )
