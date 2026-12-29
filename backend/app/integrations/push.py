"""Firebase Cloud Messaging HTTP v1 (Android directly, iOS through APNs)."""
import logging

import google.auth.transport.requests
import httpx
from google.oauth2 import service_account

from ..core.config import get_settings

log = logging.getLogger("cybershield")
SCOPE = "https://www.googleapis.com/auth/firebase.messaging"


def configured() -> bool:
    s = get_settings()
    return bool(s.fcm_project_id and s.fcm_credentials_file)


def send_many(messages: list[tuple[str, str, str, dict]]) -> list[str]:
    """messages: (token, title, body, data). Returns tokens that are no longer valid."""
    if not messages:
        return []
    if not configured():
        log.info("push disabled (FCM not configured); %d message(s) kept in-app only", len(messages))
        return []
    s = get_settings()
    creds = service_account.Credentials.from_service_account_file(s.fcm_credentials_file, scopes=[SCOPE])
    creds.refresh(google.auth.transport.requests.Request())
    dead = []
    with httpx.Client(timeout=10, trust_env=False, headers={"Authorization": f"Bearer {creds.token}"}) as c:
        for token, title, body, data in messages:
            try:
                r = c.post(f"https://fcm.googleapis.com/v1/projects/{s.fcm_project_id}/messages:send", json={
                    "message": {"token": token, "notification": {"title": title, "body": body}, "data": data,
                                "android": {"notification": {"channel_id": "alerts"}}}})
                if r.status_code == 404 or "UNREGISTERED" in r.text:
                    dead.append(token)
                elif r.status_code >= 400:
                    log.warning("push failed with status %s", r.status_code)
            except httpx.HTTPError as e:
                log.warning("push failed: %s", type(e).__name__)
    return dead
