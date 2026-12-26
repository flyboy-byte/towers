"""Focused tests for arena.warroom auth, host-only routes and plan/order limits."""
import asyncio
import importlib.util
import json
import unittest
from unittest.mock import patch

from arena.warroom import ORDER_GAP, ORDER_MAX, Room, build_app

MCP_AVAILABLE = importlib.util.find_spec("mcp") is not None


def sample_plan(name="Test General"):
    return {
        "general": name,
        "says": "Hold the ridge.",
        "expects": "Their horse tire out.",
        "rules": [{"who": "infantry", "do": "hold", "say": "Hold!"}],
    }


async def asgi_call(app, method, path, *, client="127.0.0.1", host="127.0.0.1:8000", headers=None, body=b""):
    hdrs = [(b"host", host.encode("latin1"))]
    for k, v in (headers or {}).items():
        hdrs.append((k.lower().encode("latin1"), v.encode("latin1")))
    scope = {
        "type": "http",
        "asgi": {"version": "3.0"},
        "http_version": "1.1",
        "method": method,
        "scheme": "http",
        "path": path,
        "raw_path": path.encode("ascii"),
        "query_string": b"",
        "headers": hdrs,
        "client": (client, 50000),
        "server": ("127.0.0.1", 8000),
    }
    sent = []
    delivered = False

    async def receive():
        nonlocal delivered
        if delivered:
            return {"type": "http.disconnect"}
        delivered = True
        return {"type": "http.request", "body": body, "more_body": False}

    async def send(message):
        sent.append(message)

    await app(scope, receive, send)
    start = next(m for m in sent if m["type"] == "http.response.start")
    payload = b"".join(m.get("body", b"") for m in sent if m["type"] == "http.response.body")
    return start["status"], payload


class WarroomUnitTests(unittest.TestCase):
    def test_token_strength_and_plans_persist_on_rematch(self):
        room = Room()
        self.assertGreaterEqual(len(room.tokens["red"]), 22)
        self.assertNotEqual(room.tokens["red"], room.tokens["blue"])
        room.submit_plan("red", sample_plan())
        room.phase = "battle"
        room.reports = {"red": {"time": 10}}
        room.new_battle()
        self.assertEqual(room.phase, "lobby")
        self.assertEqual(room.reports, {})
        self.assertEqual(room.plans["red"]["general"], "Test General")

    def test_plan_and_order_limits(self):
        room = Room()
        bad = sample_plan()
        bad["rules"] = [{"who": "all", "do": "hold"}] * 21
        with self.assertRaises(ValueError):
            room.submit_plan("red", bad)
        with self.assertRaises(ValueError):
            room.order("red", {"who": "all", "do": "hold"})

        room.phase = "battle"
        with self.assertRaises(ValueError):
            room.submit_plan("red", sample_plan())
        with self.assertRaises(ValueError):
            room.order("red", {"who": "dragons", "do": "charge"})
        with self.assertRaises(ValueError):
            room.order("red", {"who": "all", "do": "charge", "when": {"enemy_wavering": "yes"}})

        clock = [100.0]
        with patch("arena.warroom.time.monotonic", side_effect=lambda: clock[0]):
            first = room.order("red", {"who": "infantry", "do": "advance"})
            self.assertEqual(first["orders_left"], ORDER_MAX - 1)
            with self.assertRaises(ValueError):
                room.order("red", {"who": "infantry", "do": "hold"})
            clock[0] += ORDER_GAP
            for _ in range(ORDER_MAX - 1):
                room.order("red", {"who": "infantry", "do": "hold"})
                clock[0] += ORDER_GAP
            with self.assertRaises(ValueError):
                room.order("red", {"who": "infantry", "do": "hold"})


@unittest.skipUnless(MCP_AVAILABLE, "install network extra")
class WarroomHttpTests(unittest.TestCase):
    def setUp(self):
        self.room = Room()
        self.app = build_app(self.room, {"127.0.0.1", "localhost", "192.0.2.10"}, "192.0.2.10", 8000)

    def test_seat_auth_requires_bearer_prefix(self):
        token = self.room.tokens["red"]
        for header in (None, token, f"Basic {token}", f"Bearer {token}x", "Bearer \xe9"):
            hdrs = {"Authorization": header} if header is not None else {}
            status, _ = asyncio.run(asgi_call(self.app, "GET", "/api/seat/observe", headers=hdrs))
            self.assertEqual(status, 401, f"expected 401 for {header!r}")

        status, body = asyncio.run(
            asgi_call(self.app, "GET", "/api/seat/observe", headers={"Authorization": f"Bearer {token}"})
        )
        self.assertEqual(status, 200)
        self.assertEqual(json.loads(body)["side"], "red")

    def test_host_routes_require_local_and_json(self):
        status, _ = asyncio.run(asgi_call(self.app, "GET", "/api/host/setup", client="192.0.2.20"))
        self.assertEqual(status, 403)
        status, _ = asyncio.run(asgi_call(self.app, "GET", "/api/host/setup", host="evil.invalid:8000"))
        self.assertEqual(status, 421)
        status, _ = asyncio.run(
            asgi_call(self.app, "POST", "/api/host/phase", headers={"Content-Type": "text/plain"}, body=b'{"phase":"battle"}')
        )
        self.assertEqual(status, 415)
        status, body = asyncio.run(
            asgi_call(self.app, "POST", "/api/host/phase", headers={"Content-Type": "application/json"}, body=b'{"phase":"battle"}')
        )
        self.assertEqual(status, 200)
        self.assertEqual(json.loads(body)["phase"], "battle")
        self.room.order("blue", {"who": "horse", "do": "charge", "say": "Ride!"})
        status, body = asyncio.run(
            asgi_call(self.app, "POST", "/api/host/report", headers={"Content-Type": "application/json"}, body=b'{"red":{},"blue":{}}')
        )
        self.assertEqual(status, 200)
        self.assertEqual(len(json.loads(body)["orders"]["blue"]), 1)
        self.assertEqual(self.room.queue["blue"], [])

    def test_mcp_rejects_missing_or_unprefixed_auth(self):
        token = self.room.tokens["red"]
        for hdrs in ({}, {"Authorization": token}):
            status, _ = asyncio.run(asgi_call(self.app, "POST", "/mcp", headers=hdrs, body=b"{}"))
            self.assertEqual(status, 401)
