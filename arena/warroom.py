"""War room: serve the battle, and give each side one seat over MCP or a web page.

The host's own browser runs the battle. It sends each side a filtered report and
collects that side's plan and orders. Plain HTTP: use --lan on a trusted network only.
"""
import argparse
import json
import mimetypes
import secrets
import socket
import time
from pathlib import Path

from .security import AuthGate, digest, principal

GAME = Path(__file__).resolve().parent.parent / "game"
SIDES = ("red", "blue")
WHO = {"all", "knights", "squires", "horse", "infantry", "crossbows", "reserve", "left", "right", "centre"}
DO = {"hold", "advance", "charge", "fall_back"}
ORDER_GAP, ORDER_MAX = 8.0, 40


def text(value, name, limit=240):
    if not isinstance(value, str) or not value.strip() or len(value) > limit:
        raise ValueError(f"{name} must be 1-{limit} characters")
    return value.strip()


def rule(raw):
    if not isinstance(raw, dict) or set(raw) - {"who", "do", "target", "when", "say"}:
        raise ValueError("a rule has only who, do, target, when, say")
    who = raw.get("who", "all")
    who = who if isinstance(who, list) else [who]
    if not who or len(who) > 8 or not all(isinstance(w, str) and w in WHO for w in who):
        raise ValueError(f"who must be from {sorted(WHO)}")
    if raw.get("do") not in DO:
        raise ValueError(f"do must be from {sorted(DO)}")
    out = {"who": who, "do": raw["do"], "say": text(raw.get("say") or f"{', '.join(who)}: {raw['do']}", "say")}
    if raw.get("target") is not None:
        if raw["target"] not in ("archers", "horse"):
            raise ValueError("target is archers or horse")
        out["target"] = raw["target"]
    when = raw.get("when") or {}
    if not isinstance(when, dict) or set(when) - {"time", "enemy_within", "enemy_wavering", "losses"}:
        raise ValueError("when has only time, enemy_within, enemy_wavering, losses")
    for key, value in when.items():
        if key == "enemy_wavering":
            if value is not True:
                raise ValueError("enemy_wavering is true or absent")
        elif isinstance(value, bool) or not isinstance(value, (int, float)) or not 0 <= value <= 3600:
            raise ValueError(f"{key} must be a number from 0 to 3600")
    out["when"] = when
    return out


def plan(raw):
    if not isinstance(raw, dict):
        raise ValueError("plan must be an object")
    rules = raw.get("rules")
    if not isinstance(rules, list) or not 1 <= len(rules) <= 20:
        raise ValueError("plan needs 1-20 rules")
    return {"general": text(raw.get("general"), "general", 60), "says": text(raw.get("says"), "says"),
            "expects": text(raw.get("expects"), "expects"), "rules": [rule(r) for r in rules]}


class Room:
    def __init__(self):
        # 128-bit tokens (22 URL-safe chars): stronger than 9 bytes, still short enough for phone links.
        self.tokens = {side: secrets.token_urlsafe(16) for side in SIDES}
        self.plans = dict.fromkeys(SIDES)
        self.new_battle()

    def new_battle(self):
        # Keep self.plans across rematches so players do not have to re-submit them.
        self.phase, self.reports, self.queue = "lobby", {}, {s: [] for s in SIDES}
        self.sent, self.last = dict.fromkeys(SIDES, 0), dict.fromkeys(SIDES, 0.0)

    def briefing(self, side):
        return {"side": side, "how": (GAME / "public/plans/README.md").read_text(),
                "example": json.loads((GAME / "public/plans/anvil.json").read_text()),
                "flow": "submit_plan before the host presses Fight; then observe, and order only when it matters."}

    def submit_plan(self, side, raw):
        if self.phase != "lobby":
            raise ValueError("the battle has started; use order")
        self.plans[side] = plan(raw)
        return {"accepted": True, "general": self.plans[side]["general"]}

    def observe(self, side):
        return {"phase": self.phase, "plan_received": bool(self.plans[side]),
                "orders_left": ORDER_MAX - self.sent[side], **self.reports.get(side, {})}

    def order(self, side, raw):
        if self.phase != "battle":
            raise ValueError("no battle is running")
        if self.sent[side] >= ORDER_MAX:
            raise ValueError("no orders left")
        wait = ORDER_GAP - (time.monotonic() - self.last[side])
        if wait > 0:
            raise ValueError(f"your runner is still out; wait {wait:.0f}s")
        new = rule(raw)
        self.queue[side].append(new)
        self.sent[side] += 1
        self.last[side] = time.monotonic()
        return {"accepted": True, "orders_left": ORDER_MAX - self.sent[side]}


def build_mcp(room, hosts):
    from mcp.server.fastmcp import FastMCP
    from mcp.server.transport_security import TransportSecuritySettings
    mcp = FastMCP("Towers war room", stateless_http=True, json_response=True, max_request_body_size=32768,
                  transport_security=TransportSecuritySettings(
                      enable_dns_rebinding_protection=True,
                      allowed_hosts=[f"{h}:*" for h in hosts], allowed_origins=[]))

    @mcp.tool()
    async def briefing() -> dict:
        """Read your side, how to write a plan, and an example. Start here."""
        return room.briefing(principal.get())

    @mcp.tool()
    async def submit_plan(plan: dict) -> dict:
        """Before the battle: your general's name, says, expects and rules."""
        return room.submit_plan(principal.get(), plan)

    @mcp.tool()
    async def observe() -> dict:
        """Your regiments, the enemies your men can see, and recent events."""
        return room.observe(principal.get())

    @mcp.tool()
    async def order(who: list[str], do: str, say: str, target: str | None = None) -> dict:
        """During battle: send one order. It takes time to arrive."""
        return room.order(principal.get(), {"who": who, "do": do, "say": say, "target": target})

    return mcp


async def reply(send, status, body, kind="application/json"):
    if not isinstance(body, bytes):
        body = json.dumps(body).encode()
    await send({"type": "http.response.start", "status": status,
                "headers": [(b"content-type", kind.encode()), (b"cache-control", b"no-store"),
                            (b"x-content-type-options", b"nosniff")]})
    await send({"type": "http.response.body", "body": body})


async def read_json(receive):
    body = b""
    while True:
        message = await receive()
        body += message.get("body", b"")
        if len(body) > 65536:
            raise ValueError("request too large")
        if not message.get("more_body"):
            return json.loads(body or b"{}")


def build_app(room, hosts, join_host, port):
    mcp_app = build_mcp(room, hosts).streamable_http_app()
    gate = AuthGate(mcp_app, {s: digest(t) for s, t in room.tokens.items()}, max_per_minute=240)
    dist = (GAME / "dist").resolve()

    async def app(scope, receive, send):
        if scope["type"] == "lifespan":
            return await mcp_app(scope, receive, send)
        if scope["type"] != "http":
            return
        path, method = scope["path"], scope["method"]
        if path == "/mcp":
            return await gate(scope, receive, send)
        headers = dict(scope["headers"])
        host = headers.get(b"host", b"").decode("latin1").rsplit(":", 1)[0]
        if host not in hosts:
            return await reply(send, 421, {"error": "unknown host name"})
        local = scope["client"][0] == "127.0.0.1" and host in ("127.0.0.1", "localhost")
        try:
            if path.startswith("/api/host/"):
                if not local:
                    return await reply(send, 403, {"error": "host screen only"})
                if method == "POST":
                    # a JSON content type cannot be sent cross-site without a preflight, which we refuse
                    if headers.get(b"content-type") != b"application/json":
                        return await reply(send, 415, {"error": "send JSON"})
                    data = await read_json(receive)
                if path == "/api/host/setup":
                    return await reply(send, 200, {"plans": room.plans, "join": {
                        s: {"page": f"http://{join_host}:{port}/join.html#{t}",
                            "mcp": f"claude mcp add --transport http towers-{s} http://{join_host}:{port}/mcp "
                                   f'--header "Authorization: Bearer {t}"'}
                        for s, t in room.tokens.items()}})
                if method != "POST":
                    return await reply(send, 405, {"error": "use POST"})
                if path == "/api/host/phase":
                    if data.get("phase") == "lobby":
                        room.new_battle()
                    elif data.get("phase") in ("battle", "over"):
                        room.phase = data["phase"]
                    return await reply(send, 200, {"phase": room.phase})
                if path == "/api/host/report":
                    room.reports = {s: data[s] for s in SIDES if isinstance(data.get(s), dict)}
                    orders, room.queue = room.queue, {s: [] for s in SIDES}
                    return await reply(send, 200, {"orders": orders})
            elif path.startswith("/api/seat/"):
                try:
                    scheme, token = headers.get(b"authorization", b"").decode("ascii").split(" ", 1)
                except (ValueError, UnicodeError):
                    return await reply(send, 401, {"error": "wrong or old join link"})
                if scheme.lower() != "bearer" or not token:
                    return await reply(send, 401, {"error": "wrong or old join link"})
                side = next((s for s, t in room.tokens.items() if secrets.compare_digest(token, t)), None)
                if side is None:
                    return await reply(send, 401, {"error": "wrong or old join link"})
                if path == "/api/seat/observe":
                    return await reply(send, 200, {"side": side, **room.observe(side)})
                if method == "POST" and path == "/api/seat/plan":
                    return await reply(send, 200, room.submit_plan(side, await read_json(receive)))
                if method == "POST" and path == "/api/seat/order":
                    return await reply(send, 200, room.order(side, await read_json(receive)))
            elif method == "GET":
                file = (dist / (path.lstrip("/") or "index.html")).resolve()
                if file.is_relative_to(dist) and file.is_file():
                    kind = mimetypes.guess_type(file.name)[0] or "application/octet-stream"
                    return await reply(send, 200, file.read_bytes(), kind)
        except (ValueError, KeyError, TypeError, AttributeError) as error:
            return await reply(send, 400, {"error": str(error)})
        return await reply(send, 404, {"error": "not found"})

    return app


def lan_address():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        try:
            probe.connect(("192.0.2.1", 9))  # no packet is sent; this only picks the outgoing interface
            return probe.getsockname()[0]
        except OSError:
            return "127.0.0.1"


def main():
    import uvicorn
    parser = argparse.ArgumentParser(prog="towers-warroom")
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--lan", action="store_true", help="let friends on your network join (plain HTTP)")
    args = parser.parse_args()
    if not (GAME / "dist/index.html").is_file():
        raise SystemExit("Build the game first: game/play.sh")
    join_host = lan_address() if args.lan else "127.0.0.1"
    hosts = {"127.0.0.1", "localhost", join_host}
    print(f"Host screen: http://127.0.0.1:{args.port}   (join links are on that screen)")
    if args.lan:
        print("LAN joining is on. Traffic is not encrypted: trusted networks only.")
    uvicorn.run(build_app(Room(), hosts, join_host, args.port), host="0.0.0.0" if args.lan else "127.0.0.1",
                port=args.port, access_log=False, log_level="warning")


if __name__ == "__main__":
    main()
