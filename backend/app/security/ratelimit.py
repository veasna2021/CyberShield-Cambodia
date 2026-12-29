import logging
import time

import redis
from fastapi import Request

from ..core.cache import get_redis
from ..core.errors import ApiError
from .crypto import keyed_hash

log = logging.getLogger("cybershield")


def client_ip(request: Request) -> str:
    return request.client.host if request.client else "unknown"


def hit(bucket: str, key: str, limit: int, window: int, fail_closed: bool = False) -> None:
    """Fixed-window counter. Keys are hashed so raw IPs and emails are not kept in Redis."""
    name = f"rl:{bucket}:{keyed_hash(key)[:32]}:{int(time.time()) // window}"
    try:
        pipe = get_redis().pipeline()
        pipe.incr(name)
        pipe.expire(name, window)
        count = pipe.execute()[0]
    except redis.RedisError as e:
        log.error("rate limiter unavailable for bucket %s: %s", bucket, type(e).__name__)
        if fail_closed:
            raise ApiError(503, "temporarily_unavailable", "Please try again shortly") from None
        return
    if count > limit:
        raise ApiError(429, "rate_limited", "Too many requests. Please wait and try again.",
                       headers={"Retry-After": str(window)})


def limit(bucket: str, count: int, window: int = 60, fail_closed: bool = False):
    def dependency(request: Request) -> None:
        hit(bucket, client_ip(request), count, window, fail_closed)
    return dependency
