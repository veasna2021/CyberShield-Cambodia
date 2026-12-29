import logging
import time
import uuid
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from sqlalchemy import text

from .api.v1 import admin, auth, organizations, public, reports, scans
from .core import errors
from .core.cache import get_redis
from .core.config import get_settings
from .core.database import engine
from .integrations import storage

s = get_settings()
logging.basicConfig(level=s.log_level, format='{"t":"%(asctime)s","level":"%(levelname)s","log":"%(name)s","msg":"%(message)s"}')
for noisy in ("httpx", "httpcore", "anthropic"):
    logging.getLogger(noisy).setLevel(logging.WARNING)  # these can log full URLs
log = logging.getLogger("cybershield")

REQUESTS = Counter("http_requests_total", "Requests", ["method", "route", "status"])
LATENCY = Histogram("http_request_seconds", "Latency", ["route"])


@asynccontextmanager
async def lifespan(app: FastAPI):
    if s.s3_access_key:
        try:
            storage.ensure_buckets()
        except Exception as e:
            log.error("storage not ready: %s", type(e).__name__)
    yield


app = FastAPI(title="CyberShield KH API", version=s.app_version, lifespan=lifespan,
              docs_url="/api/docs" if s.is_dev else None, redoc_url=None,
              openapi_url="/api/openapi.json" if s.is_dev else None)
errors.install(app)
if s.cors_origins:
    app.add_middleware(CORSMiddleware, allow_origins=[o.strip() for o in s.cors_origins.split(",")],
                       allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"], allow_headers=["authorization", "content-type"])


@app.middleware("http")
async def context(request: Request, call_next):
    request.state.request_id = uuid.uuid4().hex
    start = time.perf_counter()
    response = await call_next(request)
    route = getattr(request.scope.get("route"), "path", "unmatched")
    REQUESTS.labels(request.method, route, response.status_code).inc()
    LATENCY.labels(route).observe(time.perf_counter() - start)
    response.headers["X-Request-ID"] = request.state.request_id
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers.setdefault("Cache-Control", "no-store")
    return response


for r in (auth.router, scans.router, reports.router, public.router, organizations.router, admin.router):
    app.include_router(r, prefix="/api/v1")


@app.get("/", include_in_schema=False)
def root():
    return {"service": "CyberShield KH API", "version": s.app_version, "status": "ok"}


@app.get("/health/live", include_in_schema=False)
def live():
    return {"status": "ok"}


@app.get("/health/ready", include_in_schema=False)
def ready():
    checks = {}

    def database():
        with engine.connect() as conn:
            conn.execute(text("select 1"))
    for name, fn in {"database": database,
                     "redis": lambda: get_redis().ping()}.items():
        try:
            fn()
            checks[name] = "ok"
        except Exception:
            checks[name] = "error"
    good = all(v == "ok" for v in checks.values())
    return JSONResponse({"status": "ok" if good else "degraded", "checks": checks}, 200 if good else 503)


@app.get("/metrics", include_in_schema=False)
def metrics():
    """Reachable only inside the Docker network; Nginx does not forward it."""
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)
