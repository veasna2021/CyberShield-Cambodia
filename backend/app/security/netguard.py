"""Outbound HTTP that cannot be steered into private networks.

DNS is resolved once, every address is checked, and the socket connects to the checked
address. This closes the DNS-rebinding gap between a check and the connection.
CyberShield never fetches a URL submitted by a citizen; this client is for provider APIs,
threat feeds and RDAP servers only.
"""
import ipaddress
import socket

import httpcore
import httpx


class BlockedAddress(httpx.ConnectError):
    pass


def is_public_ip(value: str) -> bool:
    try:
        ip = ipaddress.ip_address(value.split("%")[0])
    except ValueError:
        return False
    mapped = getattr(ip, "ipv4_mapped", None) or getattr(ip, "sixtofour", None)
    if mapped is not None:
        return is_public_ip(str(mapped))
    return ip.is_global and not ip.is_multicast


def resolve_public(host: str, port: int) -> str:
    infos = socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)
    addresses = [i[4][0] for i in infos]
    if not addresses or not all(is_public_ip(a) for a in addresses):
        raise BlockedAddress(f"refusing to connect to non-public address for {host}")
    return next((a for a in addresses if ":" not in a), addresses[0])


class _PinnedBackend(httpcore.SyncBackend):
    def connect_tcp(self, host, port, timeout=None, local_address=None, socket_options=None):
        return super().connect_tcp(resolve_public(host, port), port, timeout, local_address, socket_options)


class PublicOnlyTransport(httpx.HTTPTransport):
    def __init__(self):
        super().__init__(retries=1)
        self._pool = httpcore.ConnectionPool(
            ssl_context=httpx.create_ssl_context(), network_backend=_PinnedBackend(), retries=1)

    def handle_request(self, request):
        if request.url.scheme != "https":
            raise BlockedAddress("only https is allowed")
        return super().handle_request(request)


def safe_client(timeout: float = 8.0) -> httpx.Client:
    return httpx.Client(transport=PublicOnlyTransport(), timeout=timeout, follow_redirects=True,
                        max_redirects=4, trust_env=False, headers={"User-Agent": "security-research-client/1.0"})
