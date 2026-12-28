"""Separate, honest comparison report from saved Towers battles.

Never pools across setups (draft, command, learning, swarm, rule, exhibition),
builds, rules versions, model versions, or siege roles. Reports interruptions
and draws separately from wins and losses.

    python3 -m arena.compare
    python3 -m arena.compare 100
    python3 -m arena.compare --dir /path/to/battles --json
"""
import argparse
import json
from collections import defaultdict
from pathlib import Path

from .journal import HOME

SIDES = ("red", "blue")
DRAW_HOWS = {"draw", "truce", "standoff"}
INTERRUPT_HOWS = {"rematch", "crash", "timeout", "dull", "interrupted", "aborted"}
SCREENING_BATTLES = 12      # 3 seeds x 2 symmetric maps x 2 sides swapped


def _is_siege(b):
    r = b.get("result") or {}
    return b.get("map") == "keep" or r.get("how") in ("keep", "time")


def _is_relief(b):
    r = b.get("result") or {}
    return b.get("scenario") == "relief" or r.get("scenario") == "relief" or bool(r.get("relief")) or r.get("how") in ("overrun", "relieved")


def _has_swarm(b):
    if b.get("swarm") or b.get("setup") == "swarm":
        return True
    wakes = b.get("wakes") or (b.get("summary_stats") or {}).get("wakes") or {}
    by_seat = wakes.get("by_seat") if isinstance(wakes, dict) else None
    if isinstance(by_seat, dict):
        if any(s.endswith(("-left", "-centre", "-right")) for s in by_seat):
            return True
    for e in b.get("events") or []:
        order = e.get("order")
        if isinstance(order, dict) and (order.get("wing") or order.get("cancelled_captains")):
            return True
    return False


def _is_learning(b):
    mem = str(b.get("memory") or "").lower()
    if mem == "studied":
        return True
    if b.get("study") is True:
        studied = b.get("studied")
        if isinstance(studied, dict) and any(v for v in studied.values()):
            return True
    return False


def classify_setup(b):
    """Classify one battle into a single setup bucket without mixing questions."""
    explicit = b.get("setup")
    if explicit in ("draft", "command", "learning", "swarm", "rule", "exhibition"):
        return explicit
    if _is_siege(b) or _is_relief(b):
        return "rule"
    tags = []
    if _has_swarm(b):
        tags.append("swarm")
    if _is_learning(b):
        tags.append("learning")
    if b.get("same"):
        tags.append("command")
    if len(tags) > 1:
        return "exhibition"
    if tags:
        return tags[0]
    return "draft"


def siege_role_key(b):
    if _is_siege(b):
        return "red:defend/blue:attack"
    if _is_relief(b):
        return "red:defend_relief/blue:attack_relief"
    return "symmetric"


def model_key(b):
    models = b.get("models")
    if isinstance(models, dict) and models:
        return "|".join(f"{s}:{models[s]}" for s in SIDES if s in models)
    leads = b.get("leads") or {}
    return f"red:{leads.get('red', 'unknown')}|blue:{leads.get('blue', 'unknown')}"


def rules_key(b):
    if _is_siege(b):
        return f"siege:{b.get('rules_version', 'default')}"
    if _is_relief(b):
        return f"relief:{b.get('rules_version', 'default')}"
    return f"duel:{b.get('rules_version', 'default')}"


def load_records(home, limit=None):
    """Return (finished, interrupted, unreadable) lists/counts from home."""
    if not home.is_dir():
        return [], [], 0
    paths = sorted(home.glob("*.json"), reverse=True)
    if limit is not None:
        paths = paths[: max(0, limit)]
    finished, interrupted, unreadable = [], [], 0
    for path in paths:
        try:
            b = json.loads(path.read_text())
        except (OSError, ValueError):
            unreadable += 1
            continue
        if not isinstance(b, dict):
            unreadable += 1
            continue
        r = b.get("result")
        if not isinstance(r, dict):
            interrupted.append({"file": path.name, "reason": b.get("interrupted_reason") or "unfinished", "build": b.get("build") or "unknown"})
            continue
        how = str(r.get("how") or "")
        if how in INTERRUPT_HOWS or b.get("interrupted"):
            interrupted.append({"file": path.name, "reason": how or str(b.get("interrupted")), "build": b.get("build") or "unknown"})
            continue
        finished.append(b)
    return finished, interrupted, unreadable


def group_battles(battles):
    """Group battles strictly by (setup, build, rules, siege_role, models)."""
    buckets = defaultdict(lambda: {
        "setup": "",
        "build": "",
        "rules": "",
        "siege_role": "",
        "models": "",
        "battles": 0,
        "red_wins": 0,
        "blue_wins": 0,
        "draws": 0,
        "draw_reasons": defaultdict(int),
        "seat_appearances": 0,
        "maps": set(),
        "seeds": set(),
        "purses": set(),
        "independent_drafts": 0,
    })
    seen_drafts = set()
    for b in battles:
        setup = classify_setup(b)
        build = str(b.get("build") or "unknown")
        rules = rules_key(b)
        role = siege_role_key(b)
        models = model_key(b)
        key = (setup, build, rules, role, models)
        g = buckets[key]
        g["setup"] = setup
        g["build"] = build
        g["rules"] = rules
        g["siege_role"] = role
        g["models"] = models
        g["battles"] += 1
        g["seat_appearances"] += 2
        if b.get("map"):
            g["maps"].add(str(b["map"]))
        if b.get("seed") is not None:
            g["seeds"].add(str(b["seed"]))
        purse = b.get("purse", b.get("credits"))
        if purse is not None:
            g["purses"].add(int(purse))
        r = b.get("result") or {}
        winner = r.get("winner")
        how = str(r.get("how") or "")
        if winner == "red":
            g["red_wins"] += 1
        elif winner == "blue":
            g["blue_wins"] += 1
        elif winner is None or how in DRAW_HOWS:
            g["draws"] += 1
            g["draw_reasons"][how or "draw"] += 1
        # Count distinct plans so reused drafts across seeds are not overstated.
        plans = b.get("plans") or {}
        draft_sig = json.dumps(
            {s: (plans.get(s) or {}).get("by_kind") for s in SIDES},
            sort_keys=True,
        )
        if draft_sig not in seen_drafts:
            seen_drafts.add(draft_sig)
            g["independent_drafts"] += 1
    out = []
    for g in buckets.values():
        g["draw_reasons"] = dict(g["draw_reasons"])
        g["maps"] = sorted(g["maps"])
        g["seeds"] = sorted(g["seeds"])
        g["purses"] = sorted(g["purses"])
        g["sample_status"] = "enough_for_screen" if g["battles"] >= SCREENING_BATTLES else "below_screen"
        out.append(g)
    out.sort(key=lambda x: (x["setup"], x["build"], x["rules"], x["siege_role"], -x["battles"], x["models"]))
    return out


def _format_text(groups, interrupted, unreadable, home):
    lines = [
        f"Comparison report from {home}",
        f"  Completed: {sum(g['battles'] for g in groups)} | Interrupted/unfinished: {len(interrupted)} | Unreadable skipped: {unreadable}",
        "  Never pools: setup, build, rules, siege role, or model pair.",
        "  Screening floor: 12 battles (3 seeds x 2 symmetric maps x 2 sides swapped).",
    ]
    if interrupted:
        by_reason = defaultdict(int)
        for item in interrupted:
            by_reason[item["reason"]] += 1
        reasons = ", ".join(f"{k}: {v}" for k, v in sorted(by_reason.items()))
        lines.append(f"  Interruptions by reason: {reasons}")
    by_setup = defaultdict(list)
    for g in groups:
        by_setup[g["setup"]].append(g)
    for setup in ("draft", "command", "learning", "swarm", "rule", "exhibition"):
        rows = by_setup.get(setup)
        if not rows:
            continue
        lines.append("")
        lines.append(f"[{setup.upper()}]")
        for g in rows:
            draw_note = f", draws {g['draws']}" + (
                f" ({', '.join(f'{k}:{v}' for k, v in sorted(g['draw_reasons'].items()))})" if g["draw_reasons"] else ""
            )
            sample = "screen OK" if g["sample_status"] == "enough_for_screen" else f"small ({g['battles']}/{SCREENING_BATTLES})"
            lines.append(
                f"  build={g['build']}  rules={g['rules']}  role={g['siege_role']}  models={g['models']}"
            )
            lines.append(
                f"    battles={g['battles']} (seats={g['seat_appearances']}, unique_drafts={g['independent_drafts']})  "
                f"red={g['red_wins']} blue={g['blue_wins']}{draw_note}  [{sample}]"
            )
    if not groups:
        lines.append("")
        lines.append("  No completed battles found.")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(prog="python3 -m arena.compare")
    parser.add_argument("limit", nargs="?", type=int, help="only inspect the newest N battle files")
    parser.add_argument("--dir", type=Path, default=HOME, help="battle log directory")
    parser.add_argument("--json", action="store_true", help="print JSON instead of text")
    args = parser.parse_args()

    finished, interrupted, unreadable = load_records(args.dir, args.limit)
    groups = group_battles(finished)
    if args.json:
        print(json.dumps({
            "dir": str(args.dir),
            "completed": len(finished),
            "interrupted_count": len(interrupted),
            "interrupted": interrupted,
            "unreadable_skipped": unreadable,
            "screening_floor": SCREENING_BATTLES,
            "groups": groups,
        }, indent=2))
        return
    print(_format_text(groups, interrupted, unreadable, args.dir))


if __name__ == "__main__":
    main()
