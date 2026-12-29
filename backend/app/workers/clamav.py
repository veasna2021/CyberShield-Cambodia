import socket
import struct

from ..core.config import get_settings


def scan(data: bytes) -> dict:
    """clamd INSTREAM. Returns status clean | infected | unavailable; never raises."""
    s = get_settings()
    try:
        with socket.create_connection((s.clamav_host, s.clamav_port), timeout=90) as sock:
            sock.sendall(b"zINSTREAM\0")
            for i in range(0, len(data), 65536):
                chunk = data[i:i + 65536]
                sock.sendall(struct.pack("!I", len(chunk)) + chunk)
            sock.sendall(struct.pack("!I", 0))
            reply = b""
            while not reply.endswith(b"\0"):
                part = sock.recv(4096)
                if not part:
                    break
                reply += part
    except OSError:
        return {"status": "unavailable", "signature": None}
    text = reply.rstrip(b"\0").decode("utf-8", "replace")
    if text.endswith("FOUND"):
        return {"status": "infected", "signature": text.removeprefix("stream: ").removesuffix(" FOUND")[:200]}
    return {"status": "clean" if text.endswith("OK") else "unavailable", "signature": None}
