"""Offline compatibility exercise for a new model or guest client.

Runs completely offline with no paid model calls, no game window, and no network.
Exercises the exact FightRoom / Room contract for both general and wing captain seats:
  1. briefing (role, limits, captain rules, timeout policy)
  2. illegal request rejection (bad unit, wrong wing, forbidden tool role)
  3. submit_plan (general only; captain rejected)
  4. wait_for_news & filtered observe
  5. legal order, cooldown rejection, and general override notifying BOTH sides
  6. disconnect/reconnect recovery (standing orders continue; no seat leakage)

    python3 -m arena.compat
    python3 -m arena.compat --mode captain
    python3 -m arena.compat --json
"""
import argparse
import asyncio
import json
import time
from unittest.mock import patch

from .fightroom import FightRoom
from .warroom import CAPTAIN_ORDER_GAP, ORDER_GAP, OVERRIDE_LOCK


def _sample_plan(general="Guest General"):
    return {
        "general": general,
        "says": "Hold the line and protect the bows.",
        "expects": "Enemy horse break on the spears.",
        "army": [
            {"type": "shield", "group": "wall", "x": 0, "z": 8, "count": 10, "gap": 1.05},
            {"type": "archer", "group": "bows", "x": 0, "z": 14, "count": 8, "gap": 1.6},
            {"type": "horse", "group": "left_horse", "x": -14, "z": 12, "count": 6, "gap": 1.9},
        ],
        "rules": [
            {"who": "wall", "do": "hold", "say": "Stand firm."},
            {"who": "bows", "do": "hold", "say": "Wait for range."},
        ],
    }


def _sample_report(t=10, news=None):
    return {
        "time": t,
        "own": [
            {"name": "left_horse", "wing": "left", "men": 6, "mood": "steady", "order": "hold", "ahead": -12, "side": -14},
            {"name": "wall", "wing": "centre", "men": 10, "mood": "steady", "order": "hold", "ahead": -8, "side": 0},
            {"name": "bows", "wing": "centre", "men": 8, "mood": "steady", "order": "hold", "ahead": -14, "side": 0},
        ],
        "enemy": [
            {"kind": "horse", "wing": "left", "men": 6, "ahead": 10, "side": -14, "mood": "fighting on"},
            {"kind": "archer", "wing": "right", "men": 8, "ahead": 14, "side": 16, "mood": "fighting on"},
        ],
        "news": news if news is not None else [
            f"{t}s: left_horse spotted enemy horse",
            f"{t}s: wall holds centre",
        ],
    }


def _step(steps, name, fn):
    t0 = time.monotonic()
    try:
        detail = fn()
        steps.append({"step": name, "ok": True, "ms": round((time.monotonic() - t0) * 1000, 2), "detail": detail})
    except Exception as exc:  # noqa: BLE001 - report exact check failure
        steps.append({"step": name, "ok": False, "ms": round((time.monotonic() - t0) * 1000, 2), "detail": str(exc)})


def run_exercise(mode="both"):
    room = FightRoom(credits=1000)
    room.set_land({
        "red": {"map": "ford", "half_width": 30, "half_depth": 30, "features": []},
        "blue": {"map": "ford", "half_width": 30, "half_depth": 30, "features": []},
    })
    steps = []
    rejected = 0

    if mode in ("both", "general"):
        def gen_brief():
            b = room.briefing("red")
            assert b["role"] == "general" and "captain_rules" in b and "timeout_policy" in b
            return f"credits={b['your_army']['credits']}, orders_max={b['limits']['orders_max']}"

        def gen_reject():
            nonlocal rejected
            for bad in (
                {"who": "dragons", "do": "charge"},
                {"who": "all", "do": "move"},
            ):
                try:
                    room.order("red", bad)
                except ValueError:
                    rejected += 1
                    continue
                raise AssertionError(f"expected rejection for {bad}")
            return "invalid pre-battle/bad orders rejected"

        def gen_plan():
            res = room.submit_plan("red", _sample_plan())
            assert res["accepted"] is True
            room.submit_plan("blue", _sample_plan("Rival General"))
            return f"men={res['men']}, credits_left={res['credits_left']}"

        _step(steps, "general.briefing", gen_brief)
        _step(steps, "general.reject_illegal", gen_reject)
        _step(steps, "general.submit_plan", gen_plan)

    if mode in ("both", "captain"):
        def cap_brief():
            b = room.briefing("red-left")
            assert b["role"] == "captain" and b["wing"] == "left"
            assert b["limits"]["allowed_who"] == ["left"]
            assert "on_timeout" in b["captain_rules"]
            return f"owns={b['captain_rules']['owns']}, orders_max={b['limits']['orders_max']}"

        def cap_no_plan():
            nonlocal rejected
            try:
                room.submit_plan("red-left", _sample_plan())
            except ValueError:
                rejected += 1
                return "captain blocked from submit_plan"
            raise AssertionError("captain must not submit_plan")

        _step(steps, "captain.briefing", cap_brief)
        _step(steps, "captain.reject_submit_plan", cap_no_plan)

    # Start battle for live order, wait, override, and reconnect checks.
    if not room.plans["red"]:
        room.submit_plan("red", _sample_plan())
    if not room.plans["blue"]:
        room.submit_plan("blue", _sample_plan("Rival General"))
    room.set_phase("battle")
    room.ingest_report({"red": _sample_report(10), "blue": _sample_report(10)})

    clock = [100.0]
    with patch("arena.warroom.time.monotonic", side_effect=lambda: clock[0]):
        if mode in ("both", "general"):
            def gen_wait():
                obs = asyncio.run(room.wait_for_news("red", timeout_seconds=0.2, since_seq=0))
                assert obs["woke"] is True and obs["phase"] == "battle"
                assert "on_timeout" in obs
                return f"seq={obs['seq']}, woke={obs['woke']}"

            def gen_order_and_cooldown():
                nonlocal rejected
                r = room.order("red", {"who": "bows", "do": "hold", "say": "Hold fire!"})
                assert r["accepted"] is True
                try:
                    room.order("red", {"who": "bows", "do": "advance", "say": "Too soon!"})
                except ValueError:
                    rejected += 1
                    clock[0] += ORDER_GAP
                    return f"orders_left={r['orders_left']}, cooldown enforced"
                raise AssertionError("expected cooldown rejection")

            _step(steps, "general.wait_for_news", gen_wait)
            _step(steps, "general.order_and_cooldown", gen_order_and_cooldown)

        if mode in ("both", "captain"):
            def cap_scope_and_order():
                nonlocal rejected
                obs = room.observe("red-left")
                assert all(c["name"] == "left_horse" for c in obs["own"])
                assert "on_timeout" in obs
                try:
                    room.order("red-left", {"who": ["right"], "do": "charge", "say": "Wrong wing!"})
                except ValueError:
                    rejected += 1
                else:
                    raise AssertionError("captain must not order right wing")
                r = room.order("red-left", {"who": ["left"], "do": "charge", "say": "Ride!"})
                assert r["accepted"] is True
                return f"filtered_own={len(obs['own'])}, orders_left={r['orders_left']}"

            def override_both_told():
                gen_res = room.order("red", {"who": ["left"], "do": "fall_back", "say": "Back, left wing!"})
                assert "left" in gen_res.get("override_wings", []), "general must be told override_wings"
                assert gen_res.get("cancelled_captains"), "general must be told cancelled_captains"
                cap_obs = room.observe("red-left")
                assert cap_obs.get("overridden"), "captain must be told overridden"
                # Simulate disconnect/timeout recovery: missed ticks, observe returns current state & policy.
                clock[0] += max(CAPTAIN_ORDER_GAP, OVERRIDE_LOCK) + 1.0
                room.ingest_report({"red": _sample_report(24, news=["24s: left_horse regrouped"])})
                recovered = room.observe("red-left")
                assert recovered["phase"] == "battle" and "on_timeout" in recovered
                assert recovered.get("next_order_in_seconds", 0) == 0
                return f"both_told=True, recovered_seq={recovered['seq']}"

            _step(steps, "captain.scope_and_order", cap_scope_and_order)
            _step(steps, "captain.override_and_reconnect", override_both_told)

    passed = all(s["ok"] for s in steps)
    return {
        "passed": passed,
        "mode": mode,
        "rejected_orders": rejected,
        "usage": "unknown (offline scripted check)",
        "steps": steps,
    }


def main():
    parser = argparse.ArgumentParser(prog="python3 -m arena.compat")
    parser.add_argument("--mode", choices=("both", "general", "captain"), default="both")
    parser.add_argument("--json", action="store_true", help="print JSON output")
    args = parser.parse_args()

    result = run_exercise(args.mode)
    if args.json:
        print(json.dumps(result, indent=2))
    else:
        status = "PASS" if result["passed"] else "FAIL"
        print(f"Compatibility exercise ({result['mode']}): {status}  [usage: {result['usage']}]")
        for s in result["steps"]:
            mark = "OK  " if s["ok"] else "FAIL"
            print(f"  {mark} {s['step']:<30} {s['ms']:>6.2f} ms  {s['detail']}")
    raise SystemExit(0 if result["passed"] else 1)


if __name__ == "__main__":
    main()
