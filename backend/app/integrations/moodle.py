"""Optional link to an existing Moodle site through its official web-service API."""
import httpx

from ..core.config import get_settings


def configured() -> bool:
    s = get_settings()
    return bool(s.moodle_url and s.moodle_token)


def list_courses() -> list[dict]:
    """Needs a token limited to core_course_get_courses. The operator configures the address."""
    s = get_settings()
    r = httpx.post(s.moodle_url.rstrip("/") + "/webservice/rest/server.php", timeout=10, trust_env=False, data={
        "wstoken": s.moodle_token, "moodlewsrestformat": "json", "wsfunction": "core_course_get_courses"})
    r.raise_for_status()
    data = r.json()
    if isinstance(data, dict):
        raise RuntimeError(data.get("errorcode", "moodle_error"))
    return [{"id": c["id"], "name": c["fullname"], "visible": bool(c.get("visible", 1))} for c in data]
