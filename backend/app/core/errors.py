"""One error envelope for the whole API: {"error": {code, message, details, request_id}}."""
import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

log = logging.getLogger("cybershield")


class ApiError(Exception):
    def __init__(self, status: int, code: str, message: str, details=None, headers=None):
        self.status, self.code, self.message = status, code, message
        self.details, self.headers = details, headers


def not_found(what: str = "Resource") -> ApiError:
    return ApiError(404, "not_found", f"{what} not found")


def _body(request: Request, code: str, message: str, details=None):
    return {"error": {"code": code, "message": message, "details": details,
                      "request_id": getattr(request.state, "request_id", None)}}


def install(app: FastAPI) -> None:
    @app.exception_handler(ApiError)
    async def _api(request, exc: ApiError):
        return JSONResponse(_body(request, exc.code, exc.message, exc.details), exc.status, exc.headers)

    @app.exception_handler(StarletteHTTPException)
    async def _http(request, exc):
        code = {404: "not_found", 405: "method_not_allowed"}.get(exc.status_code, "http_error")
        return JSONResponse(_body(request, code, str(exc.detail)), exc.status_code)

    @app.exception_handler(RequestValidationError)
    async def _validation(request, exc: RequestValidationError):
        # Never echo the submitted value back: it may hold a password or private message.
        details = [{"field": ".".join(str(p) for p in e["loc"][1:]), "message": e["msg"]} for e in exc.errors()]
        return JSONResponse(_body(request, "validation_error", "Some fields are not valid", details), 422)

    @app.exception_handler(Exception)
    async def _unhandled(request, exc):
        log.error("unhandled %s on %s", type(exc).__name__, request.url.path, exc_info=exc)
        return JSONResponse(_body(request, "internal_error", "Something went wrong"), 500)
