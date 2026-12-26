"""Bearer capabilities for trusted private tunnels, not public OAuth."""
import hashlib
import hmac
import json
import os
from pathlib import Path
import secrets
import time
from collections import deque
from contextvars import ContextVar

principal = ContextVar("arena_principal", default=None)


def digest(token):
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def private_write(path: Path, contents: str):
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(contents)


def issue(run: Path, seats):
    """One high-entropy capability per seat; hashes only in server registry."""
    run.mkdir(mode=0o700, parents=True, exist_ok=False)
    entries = {}
    for seat in seats:
        token = secrets.token_urlsafe(32)
        private_write(run / f"{seat.name}.token", token + "\n")
        entries[seat.name] = digest(token)
    private_write(run / "auth.json", json.dumps(entries, indent=2) + "\n")


class AuthGate:
    """ASGI middleware: every HTTP request authenticated, no identity in tools."""
    def __init__(self, app, hashes, max_per_minute=180):
        self.app = app
        self.hashes = hashes.copy()
        self.max_per_minute = max_per_minute
        self.requests = {seat: deque() for seat in hashes}

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            return await self.app(scope, receive, send)
        async def refuse(status, message):
            headers = [(b"content-type", b"text/plain")]
            if status == 401:
                headers.append((b"www-authenticate", b"Bearer"))
            await send({"type": "http.response.start", "status": status, "headers": headers})
            await send({"type": "http.response.body", "body": message.encode()})
        headers = [v for k, v in scope["headers"] if k == b"authorization"]
        if len(headers) != 1 or len(headers[0]) > 256:
            return await refuse(401, "Unauthorized")
        try:
            scheme, token = headers[0].decode("ascii").split(" ", 1)
        except (ValueError, UnicodeError):
            return await refuse(401, "Unauthorized")
        if scheme.lower() != "bearer" or not token:
            return await refuse(401, "Unauthorized")
        candidate = digest(token)
        seat = next((s for s, hashed in self.hashes.items()
                     if hmac.compare_digest(candidate, hashed)), None)
        if seat is None:
            return await refuse(401, "Unauthorized")
        now = time.monotonic()
        queue = self.requests[seat]
        while queue and now - queue[0] >= 60:
            queue.popleft()
        if len(queue) >= self.max_per_minute:
            return await refuse(429, "Rate limit")
        queue.append(now)
        ctx = principal.set(seat)
        try:
            return await self.app(scope, receive, send)
        finally:
            principal.reset(ctx)
