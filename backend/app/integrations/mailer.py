import logging
import smtplib
from email.message import EmailMessage

from ..core.config import get_settings

log = logging.getLogger("cybershield")


def send(to: str, subject: str, body: str) -> bool:
    s = get_settings()
    if not s.smtp_host:
        log.error("email not sent: SMTP_HOST is not configured")
        return False
    msg = EmailMessage()
    msg["From"], msg["To"], msg["Subject"] = s.mail_from, to, subject
    msg.set_content(body)
    try:
        with smtplib.SMTP(s.smtp_host, s.smtp_port, timeout=10) as smtp:
            if s.smtp_tls:
                smtp.starttls()
            if s.smtp_user:
                smtp.login(s.smtp_user, s.smtp_password)
            smtp.send_message(msg)
        return True
    except (OSError, smtplib.SMTPException) as e:
        log.error("email not sent: %s", type(e).__name__)
        return False
