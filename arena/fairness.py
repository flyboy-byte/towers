"""Summarize win rates, army cost, orders, wakes, and side balance from saved battles.

    python3 -m arena.fairness
    python3 -m arena.fairness 50
    python3 -m arena.fairness --json
"""
import argparse
import json
from collections import defaultdict
from pathlib import Path

from .journal import HOME, roll

SIDES = ("red", "blue")


def _new_bucket():
    return {
        "battles": 0,
        "wins": 0,
        "losses": 0,
        "draws": 0,
        "cost_sum": 0,
        "cost_n": 0,
        "men_sum": 0,
        "men_n": 0,
        "orders": 0,
        "wakes_sum": 0,
        "wakes_n": 0,
        "dead": 0,
    }


def _load_battles(home, limit=None):
    if not home.is_dir():
        return [], 0
    paths = sorted(home.glob("*.json"), reverse=True)
    if limit is not None:
        paths = paths[: max(0, limit)]
    battles, skipped = [], 0
    for path in paths:
        try:
            b = json.loads(path.read_text())
        except (OSError, ValueError):
            skipped += 1
            continue
        if not isinstance(b, dict) or not b.get("result"):
            skipped += 1
            continue
        battles.append(b)
    return battles, skipped


def _side_cost_and_men(b, side):
    stats = b.get("summary_stats") or {}
    armies = b.get("armies") or {}
    a = armies.get(side) or {}
    cost = (stats.get("army_cost") or {}).get(side)
    if cost is None and "cost" in a:
        cost = a["cost"]
    men = (stats.get("army_men") or {}).get(side)
    if men is None and a.get("units"):
        men = sum(roll(a["units"]).values())
    return cost, men


def _side_orders(b, side):
    stats = b.get("summary_stats") or {}
    oc = (stats.get("order_counts") or {}).get(side)
    if oc is not None:
        return int(oc)
    return sum(1 for e in b.get("events", []) if e.get("side") == side and "order" in e)


def _side_wakes(b, side):
    w = b.get("wakes") or (b.get("summary_stats") or {}).get("wakes") or {}
    if isinstance(w, dict) and side in w and isinstance(w[side], (int, float)):
        return int(w[side])
    return None


def _is_siege(b):
    r = b.get("result") or {}
    return b.get("map") == "keep" or r.get("how") in ("keep", "time")


def _is_relief(b):
    r = b.get("result") or {}
    return b.get("scenario") == "relief" or r.get("scenario") == "relief" or bool(r.get("relief")) or r.get("how") in ("overrun", "relieved")


def _is_excluded(b):
    return _is_siege(b) or _is_relief(b)


def summarize(battles):
    by_general = defaultdict(_new_bucket)
    by_side = {s: _new_bucket() for s in SIDES}
    matchups = defaultdict(lambda: {"a_wins": 0, "b_wins": 0, "draws": 0})
    for b in battles:
        if _is_excluded(b):
            continue
        r = b.get("result") or {}
        winner = r.get("winner")
        leads = b.get("leads") or {}
        dead = r.get("dead") or {}
        for side in SIDES:
            who = str(leads.get(side) or "unknown")
            cost, men = _side_cost_and_men(b, side)
            orders = _side_orders(b, side)
            wakes = _side_wakes(b, side)
            d = int(dead.get(side, 0))
            for bucket in (by_general[who], by_side[side]):
                bucket["battles"] += 1
                if not winner:
                    bucket["draws"] += 1
                elif winner == side:
                    bucket["wins"] += 1
                else:
                    bucket["losses"] += 1
                if cost is not None:
                    bucket["cost_sum"] += cost
                    bucket["cost_n"] += 1
                if men is not None:
                    bucket["men_sum"] += men
                    bucket["men_n"] += 1
                bucket["orders"] += orders
                if wakes is not None:
                    bucket["wakes_sum"] += wakes
                    bucket["wakes_n"] += 1
                bucket["dead"] += d
        red, blue = str(leads.get("red") or "unknown"), str(leads.get("blue") or "unknown")
        if red != blue:
            a, bname = sorted((red, blue))
            m = matchups[(a, bname)]
            if not winner:
                m["draws"] += 1
            elif leads.get(winner) == a:
                m["a_wins"] += 1
            else:
                m["b_wins"] += 1
    return dict(by_general), by_side, dict(matchups)


def _row_view(name, b):
    n = max(1, b["battles"])
    win_pct = 100.0 * b["wins"] / n
    avg_cost = f"{b['cost_sum'] / b['cost_n']:.0f}" if b["cost_n"] else "-"
    avg_men = f"{b['men_sum'] / b['men_n']:.1f}" if b["men_n"] else "-"
    avg_orders = f"{b['orders'] / n:.1f}"
    avg_wakes = f"{b['wakes_sum'] / b['wakes_n']:.1f}" if b["wakes_n"] else "-"
    avg_dead = f"{b['dead'] / n:.1f}"
    return (name, str(b["battles"]), f"{b['wins']}-{b['losses']}-{b['draws']}", f"{win_pct:.0f}%", avg_cost, avg_men, avg_orders, avg_wakes, avg_dead)


def _table(title, buckets):
    cols = ("Name", "Seat appearances", "W-L-D", "Win%", "AvgCost", "AvgMen", "AvgOrd", "AvgWake", "AvgDead")
    rows = [_row_view(k, v) for k, v in sorted(buckets.items(), key=lambda kv: (-kv[1]["battles"], -kv[1]["wins"], kv[0]))]
    widths = [max(len(cols[i]), *(len(r[i]) for r in rows)) if rows else len(cols[i]) for i in range(len(cols))]
    lines = [title]
    lines.append("  " + "  ".join(cols[i].ljust(widths[i]) if i == 0 else cols[i].rjust(widths[i]) for i in range(len(cols))))
    lines.append("  " + "  ".join("-" * w for w in widths))
    for r in rows:
        lines.append("  " + "  ".join(r[i].ljust(widths[i]) if i == 0 else r[i].rjust(widths[i]) for i in range(len(cols))))
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(prog="python3 -m arena.fairness")
    parser.add_argument("limit", nargs="?", type=int, help="only inspect the newest N battle files")
    parser.add_argument("--dir", type=Path, default=HOME, help="battle log directory")
    parser.add_argument("--json", action="store_true", help="print JSON instead of tables")
    args = parser.parse_args()

    battles, skipped = _load_battles(args.dir, args.limit)
    siege_excluded = sum(1 for b in battles if _is_siege(b))
    relief_excluded = sum(1 for b in battles if _is_relief(b) and not _is_siege(b))
    excluded = siege_excluded + relief_excluded
    by_general, by_side, matchups = summarize(battles)
    if args.json:
        print(json.dumps({
            "finished": len(battles),
            "siege_excluded": siege_excluded,
            "relief_excluded": relief_excluded,
            "skipped": skipped,
            "by_general": by_general,
            "by_side": by_side,
            "matchups": {f"{a}_vs_{b}": v for (a, b), v in matchups.items()},
        }, indent=2))
        return
    parts = []
    if siege_excluded:
        parts.append(f"{siege_excluded} siege")
    if relief_excluded:
        parts.append(f"{relief_excluded} relief")
    excl_note = f", {' and '.join(parts)} excluded from general ranking" if parts else ""
    print(f"Saved battles: {len(battles)} finished ({skipped} unfinished/unreadable skipped{excl_note}) from {args.dir}")
    if len(battles) == excluded:
        return
    print()
    print(_table("By general:", by_general))
    print()
    print(_table("By side:", by_side))
    if matchups:
        print()
        print("Head-to-head:")
        for (a, bname), m in sorted(matchups.items()):
            print(f"  {a} vs {bname}: {m['a_wins']}-{m['b_wins']}" + (f" ({m['draws']} draw)" if m["draws"] else ""))


if __name__ == "__main__":
    main()
