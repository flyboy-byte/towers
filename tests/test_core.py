import json
import tempfile
import unittest
from pathlib import Path
from arena.core import Arena, ArenaError, make_seats, Seat
from arena.engine import GridEngine
from arena.security import issue, digest
from arena.worker import baseline, check_endpoint


class CoreTests(unittest.TestCase):
    def setUp(self):
        self.engine = GridEngine(7)
        self.arena = Arena(self.engine, make_seats(self.engine))

    def test_visibility(self):
        view = self.arena.observe("red")
        self.assertTrue(all(u["team"] == "red" for u in view["units"]))
        self.assertEqual(len(self.engine.snapshot()["units"]), 6)

    def test_cannot_control_enemy(self):
        with self.assertRaises(ArenaError):
            self.arena.submit("red", 0, [{"unit":"blue-1", "action":"hold"}])

    def test_invalid_batch_atomic(self):
        with self.assertRaises(ArenaError):
            self.arena.submit("red", 0, [{"unit":"red-1","action":"hold"},
                                        {"unit":"red-2","action":"move","x":99,"y":0}])
        self.assertFalse(self.arena.pending)

    def test_stale_future_and_bool(self):
        for epoch in (-1, 1, True):
            with self.assertRaises(ArenaError):
                self.arena.submit("red", epoch, [])

    def test_duplicate_idempotent_conflict(self):
        self.arena.submit("red", 0, [])
        self.assertTrue(self.arena.submit("red", 0, [])["duplicate"])
        with self.assertRaises(ArenaError):
            self.arena.submit("red", 0, [{"unit": "red-1", "action": "hold"}])
        self.assertFalse(self.arena.advance())
        self.arena.submit("blue", 0, [])
        self.assertTrue(self.arena.advance())
        self.assertEqual(self.engine.epoch, 1)
        self.assertFalse(self.arena.pending)

    def test_timeout_host_only(self):
        self.assertTrue(self.arena.advance(force=True))
        self.assertEqual(self.engine.epoch, 1)

    def test_split_permissions(self):
        a = Arena(self.engine, make_seats(self.engine, True))
        with self.assertRaises(ArenaError):
            a.submit("red-1", 0, [{"unit":"red-2","action":"hold"}])
        a.submit("red-1", 0, [{"unit":"red-1","action":"hold"}])

    def test_no_overlap_or_unassigned(self):
        with self.assertRaises(ArenaError):
            Arena(self.engine, make_seats(self.engine) + [Seat("extra","red",("red-1",))])
        with self.assertRaises(ArenaError):
            Arena(self.engine, make_seats(self.engine)[:1])

    def test_schema_rejects_extra_and_bool(self):
        for order in (
            {"unit":"red-1","action":"hold","shell":"x"},
            {"unit":"red-1","action":"move","x":True,"y":1},
            {"unit":"red-1","action":"move","x":0.5,"y":1}):
            with self.assertRaises(ArenaError):
                self.arena.submit("red", 0, [order])

    def test_replay_and_determinism(self):
        with tempfile.TemporaryDirectory() as temp:
            paths = [Path(temp) / p for p in ("one.jsonl", "two.jsonl")]
            for replay in paths:
                e = GridEngine(7)
                a = Arena(e, make_seats(e), replay)
                while not e.done:
                    for name in a.seats:
                        a.submit(name, e.epoch, baseline(a.observe(name)))
                    a.advance()
                self.assertEqual(e.winner, "draw")
            self.assertEqual(paths[0].read_bytes(), paths[1].read_bytes())
            last = json.loads(paths[0].read_text().splitlines()[-1])
            self.assertTrue(last["state"]["done"])

    def test_benchmark(self):
        from arena.benchmark import benchmark
        summary = benchmark(4)
        self.assertEqual(summary["matches"], 8)
        self.assertEqual(sum(summary["outcomes"].values()), 8)
        self.assertEqual(summary["model_calls"], 0)

    def test_verify_replay_and_detect_tampering(self):
        from arena.benchmark import verify_replay
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "replay.jsonl"
            a = Arena(self.engine, make_seats(self.engine), path)
            a.advance(force=True)
            self.assertEqual(verify_replay(path)["verified_frames"], 2)
            rows = path.read_text().splitlines()
            frame = json.loads(rows[1])
            frame["state"]["scores"]["red"] += 1
            path.write_text(rows[0] + "\n" + json.dumps(frame) + "\n")
            with self.assertRaises(ValueError):
                verify_replay(path)

    def test_tokens(self):
        with tempfile.TemporaryDirectory() as d:
            run = Path(d) / "new"
            issue(run, list(self.arena.seats.values()))
            red = (run / "red.token").read_text().strip()
            blue = (run / "blue.token").read_text().strip()
            auth = json.loads((run / "auth.json").read_text())
            self.assertNotEqual(red, blue)
            self.assertEqual(auth["red"], digest(red))
            self.assertNotIn(red, (run / "auth.json").read_text())
            self.assertEqual((run / "red.token").stat().st_mode & 0o777, 0o600)

    def test_endpoint_guard(self):
        for url in ("http://192.168.1.1:8765/mcp", "http://example.com", "https://user:pw@example.com"):
            with self.assertRaises(ValueError):
                check_endpoint(url)
        check_endpoint("http://127.0.0.1:8765/mcp")
        check_endpoint("https://example.com/mcp")
