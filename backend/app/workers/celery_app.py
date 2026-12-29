from celery import Celery
from celery.schedules import crontab

from ..core.config import get_settings

s = get_settings()
celery = Celery("cybershield", broker=s.celery_broker_url, backend=s.celery_result_url,
                include=["app.workers.isolated"] + ([] if s.worker_role == "isolated" else ["app.workers.tasks"]))
celery.conf.update(
    task_serializer="json", result_serializer="json", accept_content=["json"], result_expires=900,
    timezone="Asia/Phnom_Penh", enable_utc=True, task_acks_late=True, worker_prefetch_multiplier=1,
    task_time_limit=600, task_soft_time_limit=540, broker_connection_retry_on_startup=True,
    task_default_queue="default",
    task_routes={"isolated.*": {"queue": "isolated"}},
    beat_schedule={
        "feeds": {"task": "tasks.sync_due_feeds", "schedule": crontab(minute="*/15")},
        "retention": {"task": "tasks.enforce_retention", "schedule": crontab(hour=2, minute=30)},
        "stuck-files": {"task": "tasks.expire_stuck_files", "schedule": crontab(minute="*/10")},
    },
)
