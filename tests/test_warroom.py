"""Focused tests for arena.warroom: auth, host-only routes, captains, wait_for_news and protections."""
import asyncio
import importlib.util
import json
import unittest
from unittest.mock import patch

from arena.warroom import (
    CAPTAIN_ORDER_GAP,
    CAPTAIN_ORDER_MAX,
    ORDER_GAP,
    ORDER_MAX,
    OVERRIDE_LOCK,
    SEAT_RATE_LIMIT,
    Room,
    build_app,
)

MCP_AVAILABLE = importlib.util.find_spec("mcp") is not None


def sample_plan(name="Test General"):
    return {
        "general": name,
        "says": "Hold the ridge.",
        "expects": "Their horse tire out.",
        "rules": [{"who": "infantry", "do": "hold", "say": "Hold!"}],
    }


def sample_report(time_s=10, news=None):
    return {
        "time": time_s,
        "own": [
            {"name": "Knights left", "type": "eu_knight", "men": 24, "mood": "steady", "order": "hold", "ahead": -52, "side": -60},
            {"name": "Men-at-arms I", "type": "eu_heavyinf", "men": 90, "mood": "steady", "order": "hold", "ahead": -46, "side": 0},
            {"name": "Knights right", "type": "eu_knight", "men": 24, "mood": "steady", "order": "hold", "ahead": -52, "side": 60},
        ],
        "enemy": [
            {"kind": "Knight", "men": 20, "ahead": 10, "side": -60},  # near left wing only (~62 m)
            {"kind": "Crossbowman", "men": 40, "ahead": 20, "side": 150},  # near right wing only (~115 m)
        ],
        "news": news if news is not None else [
            "10s Knights left charge",
            "10s Men-at-arms I waver: losing",
            "10s VERDICT: draw",
        ],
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
        self.assertEqual(len(room.tokens), 8)
        self.assertEqual(len(set(room.tokens.values())), 8)
        self.assertTrue(all(len(t) >= 22 for t in room.tokens.values()))
        room.submit_plan("red", sample_plan())
        room.set_phase("battle")
        room.reports = {"red": sample_report()}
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

        room.set_phase("battle")
        with self.assertRaises(ValueError):
            room.submit_plan("red", sample_plan())
        with self.assertRaises(ValueError):
            room.order("red", {"who": "dragons", "do": "charge"})
        with self.assertRaises(ValueError):
            room.order("red", {"who": "all", "do": "hold", "target": "archers"})
        with self.assertRaises(ValueError):
            room.order("red", {"who": "all", "do": "charge", "say": "bad\x00say"})
        with self.assertRaises(ValueError):
            room.order("red", {"who": "all", "do": "charge", "when": {"time": float("nan")}})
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

    def test_captain_scope_filtering_and_general_override(self):
        room = Room()
        brief = room.briefing("red-left")
        self.assertEqual(brief["role"], "captain")
        self.assertEqual(brief["wing"], "left")
        self.assertIn("units", brief)
        self.assertIn("ground", brief)
        self.assertIn("subagents", brief)
        self.assertEqual(brief["limits"]["allowed_who"], ["left"])
        self.assertEqual(brief["limits"]["orders_max"], CAPTAIN_ORDER_MAX)

        with self.assertRaises(ValueError):
            room.submit_plan("red-left", sample_plan())

        room.set_phase("battle")
        room.ingest_report({"red": sample_report()})
        left_obs = room.observe("red-left")
        self.assertEqual([r["name"] for r in left_obs["own"]], ["Knights left"])
        self.assertEqual([e["kind"] for e in left_obs["enemy"]], ["Knight"])
        self.assertTrue(any("Knights left" in n for n in left_obs["news"]))
        self.assertTrue(all("Men-at-arms" not in n for n in left_obs["news"]))
        self.assertTrue(any("VERDICT:" in n for n in left_obs["news"]))

        with self.assertRaises(ValueError):
            room.order("red-left", {"who": ["right"], "do": "charge"})
        with self.assertRaises(ValueError):
            room.order("red-left", {"who": ["left", "centre"], "do": "charge"})

        clock = [200.0]
        with patch("arena.warroom.time.monotonic", side_effect=lambda: clock[0]):
            first_cap = room.order("red-left", {"who": "left", "do": "charge", "say": "Go left!"})
            self.assertEqual(first_cap["next_order_in_seconds"], int(CAPTAIN_ORDER_GAP))
            self.assertEqual(room.observe("red-left")["next_order_in_seconds"], int(CAPTAIN_ORDER_GAP))
            room.order("red-right", {"who": ["right"], "do": "hold", "say": "Hold right!"})
            # General orders crossbows (centre only) -> must not drop left or right.
            room.order("red", {"who": ["crossbows"], "do": "charge", "say": "Loose!"})
            clock[0] += max(ORDER_GAP, 2.5)
            # General orders left -> drops red-left's queued order, leaves red-right intact.
            room.order("red", {"who": ["left"], "do": "fall_back", "say": "Back left!"})
            self.assertIn("overridden", room.observe("red-left"))
            # Advance close to captain gap expiry so override lock is the longer wait.
            clock[0] += CAPTAIN_ORDER_GAP - OVERRIDE_LOCK + 0.1
            with self.assertRaisesRegex(ValueError, r"general overrode left; wait [1-9]\d*s"):
                room.order("red-left", {"who": ["left"], "do": "charge"})
            # Invalid wing fails immediately even while cooling down.
            with self.assertRaisesRegex(ValueError, r"captain of left may only order"):
                room.order("red-left", {"who": ["right"], "do": "charge"})

            drained = room.ingest_report({"red": sample_report(11)})
            says = [o["say"] for o in drained["red"]]
            self.assertEqual(says, ["[right] Hold right!", "Loose!", "Back left!"])

    def test_wait_for_news_wakes_on_change_and_ignores_time_only(self):
        room = Room()
        room.set_phase("battle")
        room.ingest_report({"red": sample_report(10)})
        seq_after_first = room.observe("red")["seq"]

        # Immediate wake when caller is behind.
        immediate = asyncio.run(room.wait_for_news("red", timeout_seconds=0.2, since_seq=0))
        self.assertTrue(immediate["woke"])

        # Time-only report does not advance seq.
        room.ingest_report({"red": sample_report(11)})
        self.assertEqual(room.observe("red")["seq"], seq_after_first)
        timed_out = asyncio.run(room.wait_for_news("red", timeout_seconds=0.12, since_seq=seq_after_first))
        self.assertFalse(timed_out["woke"])

        async def wake_later():
            task = asyncio.create_task(room.wait_for_news("red", timeout_seconds=2.0, since_seq=seq_after_first))
            await asyncio.sleep(0.03)
            room.ingest_report({"red": sample_report(12, news=["12s Knights left break: losing"])})
            return await task

        woke = asyncio.run(wake_later())
        self.assertTrue(woke["woke"])
        self.assertGreater(woke["seq"], seq_after_first)


@unittest.skipUnless(MCP_AVAILABLE, "install network extra")
class WarroomHttpTests(unittest.TestCase):
    def setUp(self):
        self.room = Room()
        self.app = build_app(self.room, {"127.0.0.1", "localhost", "192.0.2.10"}, "192.0.2.10", 8000)

    def test_seat_auth_requires_bearer_prefix_and_rate_limits(self):
        token = self.room.tokens["red"]
        for header in (None, token, f"Basic {token}", f"Bearer {token}x", "Bearer \xe9"):
            hdrs = {"Authorization": header} if header is not None else {}
            status, _ = asyncio.run(asgi_call(self.app, "GET", "/api/seat/observe", headers=hdrs))
            self.assertEqual(status, 401, f"expected 401 for {header!r}")

        hdrs = {"Authorization": f"Bearer {self.room.tokens['red-left']}"}
        status, body = asyncio.run(asgi_call(self.app, "GET", "/api/seat/observe", headers=hdrs))
        self.assertEqual(status, 200)
        data = json.loads(body)
        self.assertEqual((data["seat"], data["side"], data["role"], data["wing"]), ("red-left", "red", "captain", "left"))
        self.assertNotIn("own", data)

        # Reject non-dict JSON and NaN payloads.
        for raw in (b"[]", b'{"who":"left","do":"charge","when":{"time":NaN}}'):
            status, _ = asyncio.run(asgi_call(self.app, "POST", "/api/seat/order", headers=hdrs, body=raw))
            self.assertEqual(status, 400)

        # Rate limit applies per seat on /api/seat/*.
        last_status = 200
        for _ in range(SEAT_RATE_LIMIT):
            last_status, _ = asyncio.run(asgi_call(self.app, "GET", "/api/seat/observe", headers=hdrs))
        self.assertEqual(last_status, 429)

    def test_host_routes_require_local_json_and_expose_captains(self):
        status, _ = asyncio.run(asgi_call(self.app, "GET", "/api/host/setup", client="192.0.2.20"))
        self.assertEqual(status, 403)
        status, _ = asyncio.run(asgi_call(self.app, "GET", "/api/host/setup", host="evil.invalid:8000"))
        self.assertEqual(status, 421)
        status, body = asyncio.run(asgi_call(self.app, "GET", "/api/host/setup"))
        self.assertEqual(status, 200)
        setup = json.loads(body)
        self.assertEqual(set(setup["join"]["red"]["captains"]), {"left", "centre", "right"})

        status, _ = asyncio.run(
            asgi_call(self.app, "POST", "/api/host/phase", headers={"Content-Type": "text/plain"}, body=b'{"phase":"battle"}')
        )
        self.assertEqual(status, 415)
        status, body = asyncio.run(
            asgi_call(self.app, "POST", "/api/host/phase", headers={"Content-Type": "application/json"}, body=b'{"phase":"battle"}')
        )
        self.assertEqual(status, 200)
        self.assertEqual(json.loads(body)["phase"], "battle")
        self.room.order("blue-right", {"who": "right", "do": "charge", "say": "Ride!"})
        status, body = asyncio.run(
            asgi_call(self.app, "POST", "/api/host/report", headers={"Content-Type": "application/json"}, body=b'{"red":{},"blue":{}}')
        )
        self.assertEqual(status, 200)
        self.assertEqual(json.loads(body)["orders"]["blue"][0]["say"], "[right] Ride!")
        self.assertEqual(self.room.queue["blue"], [])

    def test_mcp_rejects_missing_or_unprefixed_auth(self):
        token = self.room.tokens["red"]
        for hdrs in ({}, {"Authorization": token}):
            status, _ = asyncio.run(asgi_call(self.app, "POST", "/mcp", headers=hdrs, body=b"{}"))
            self.assertEqual(status, 401)
