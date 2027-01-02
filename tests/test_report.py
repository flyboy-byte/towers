import importlib.util
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPORT_PY = ROOT / "scripts" / "report.py"

_spec = importlib.util.spec_from_file_location("report_mod", REPORT_PY)
report = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(report)


def sample(*, pos=(12.0, 20.0), orders=None, tick=600, seconds=20.0,
           picked=None, trace_target=(12.0, 20.0), order_side=-12.0, order_ahead=20.0,
           order_no=3, order_tick=300, include_pos=True, include_orders=True,
           include_inputs=True, include_time=True):
    picked = ["Spears"] if picked is None else picked
    c = {"side": "red", "name": "Spears", "men": 10, "standing": 10, "fleeing": 0, "heard": {str(order_no): 10}, "goal": list(pos), "told_ground": None}
    if include_pos:
        c["at"] = list(pos)
        c["standing_at"] = list(pos)
    if include_orders:
        c["orders"] = {"move": 10} if orders is None else orders
    rep = {
        "schema": "report-v2", "build": "b1aadaf", "seed": 7, "map": "hill", "size": "medium",
        "companies": [c], "runners": [], "reins_queue": [], "picked": picked, "everyone": False,
        "trace": [{"t": 6.0, "tick": 295, "side": "red", "picked": picked, "who": picked, "target": list(trace_target), "order_no": 0, "verb": "move", "camera": None}],
        "trace_meta": {"window_s": 20.0, "max_entries": 120, "recorded": 1},
    }
    if include_time:
        rep["tick"], rep["seconds"] = tick, seconds
    if include_inputs:
        rep["inputs"] = [{"tick": order_tick, "side": "red", "kind": "order", "order_no": order_no, "data": {"who": ["Spears"], "do": "move", "side": order_side, "ahead": order_ahead}}]
    return rep


class ReportTests(unittest.TestCase):
    def test_same_survivors_different_destination_is_mismatch(self):
        res = report.compare_reports(sample(pos=(12.0, 20.0)), sample(pos=(12.0, -8.0)))
        self.assertEqual(res["verdict"], "MISMATCH")
        self.assertEqual(res["earliest"]["stage"], "result")
        self.assertIn("28.0 m", res["earliest"]["detail"])

    def test_match_within_tolerance(self):
        res = report.compare_reports(sample(pos=(12.0, 20.0)), sample(pos=(12.3, 20.2)), pos_tol_m=0.5)
        self.assertEqual(res["verdict"], "MATCH")
        self.assertIn("pos_tol=0.5m", report.format_diagnosis(res))

    def test_incomplete_and_no_data_never_match(self):
        full = sample()
        for bad in (sample(include_pos=False), sample(include_orders=False), sample(include_inputs=False), sample(include_time=False)):
            self.assertEqual(report.compare_reports(full, bad)["verdict"], "INCOMPLETE")
        self.assertEqual(report.compare_reports({}, {})["verdict"], "NO_DATA")

    def test_no_fuzzy_blame_on_other_company_order(self):
        # Other company's order arrives 2 ticks later: must stay unknown, never blame Spears
        rep = sample(pos=(12.0, 20.0))
        rep["inputs"] = [{"tick": 297, "side": "red", "kind": "order", "order_no": 4, "data": {"who": ["Bows"], "do": "charge", "side": 0.0, "ahead": 0.0}}]
        exp = report.explain_report(rep)
        self.assertEqual(exp["issues"], [])
        self.assertTrue(any("unknown" in n for n in exp["notes"]))

    def test_earliest_disagreement_and_legacy_gaps(self):
        # world_target disagrees before result
        res = report.compare_reports(sample(trace_target=(12.0, 20.0), order_side=-12.0, order_ahead=-8.0), sample(pos=(12.0, -8.0), order_side=-12.0, order_ahead=-8.0))
        self.assertEqual(res["earliest"]["stage"], "world_target")
        # older report gaps stated plainly
        old = {"seed": 7, "map": "meadow", "tick": 300, "seconds": 10.0, "inputs": [], "companies": [{"side": "red", "name": "Spears", "men": 10, "at": [0, 0], "orders": {"hold": 10}}]}
        text = report.format_explanation(report.explain_report(old))
        self.assertIn("no order trace", text)
        self.assertIn("fleeing", text)

    def test_completed_move_holding_near_target_is_not_mismatch(self):
        rep = sample(pos=(13.2, 20.5), orders={"hold": 10}, order_side=-12.0, order_ahead=20.0)
        exp = report.explain_report(rep)
        self.assertEqual(exp["issues"], [])
        self.assertTrue(any("away" in n for n in exp["notes"]))

    def test_cli_without_godot(self):
        with tempfile.TemporaryDirectory() as tmp:
            a, b = Path(tmp) / "hill.json", Path(tmp) / "valley.json"
            a.write_text(json.dumps(sample(pos=(12.0, 20.0))))
            b.write_text(json.dumps(sample(pos=(12.0, -8.0))))
            self.assertEqual(subprocess.run([sys.executable, str(REPORT_PY), "--compare", str(a), str(b)], capture_output=True).returncode, 1)
            self.assertEqual(subprocess.run([sys.executable, str(REPORT_PY), "--explain", str(a)], capture_output=True).returncode, 2)


if __name__ == "__main__":
    unittest.main()
