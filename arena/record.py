"""Shareable match records, plain event timelines, and same-build headless replay.

    python3 -m arena.record export <journal.json> <record.json>
    python3 -m arena.record timeline <record.json>
    python3 -m arena.record replay <record.json>

Private logs (tokens, local paths, private thoughts, studied history) stay out
of exported match records. A replay runs Godot headless with no models and no
war room when build/rules/content match; if they differ, it prints the plain
event timeline instead of silently simulating a different battle.
"""
import argparse
import copy
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from .journal import RULES_VERSION, build_rev, content_version

SCHEMA = "towers-match/v1"
SIDES = ("red", "blue")
ROOT = Path(__file__).resolve().parent.parent
FIGHT_DIR = ROOT / "fight"
TICK_SECONDS = 1.0 / 30.0

PRIVATE_KEYS = frozenset((
    "token", "tokens", "secret", "password", "authorization", "bearer",
    "path", "home", "studied", "your_enemy_before", "thought", "thoughts",
))

RESULT_RE = re.compile(
    r"^RESULT\s+(?P<title>.+?)\s+how=(?P<how>\S+)\s+left=(?P<left>\d+)\s+dead=\[(?P<d0>\d+),\s*(?P<d1>\d+)\]\s+t=(?P<t>\d+)"
)
CHECK_RE = re.compile(r"^CHECK\s+(?P<tick>\d+)\s+(?P<hash>-?\d+)\s*$")


def _strip_private(obj, include_private=False):
    if isinstance(obj, dict):
        out = {}
        for k, v in obj.items():
            kl = str(k).lower()
            if not include_private and kl in PRIVATE_KEYS:
                continue
            if kl in ("token", "tokens", "secret", "password", "authorization", "bearer", "path", "home"):
                continue
            out[k] = _strip_private(v, include_private)
        return out
    if isinstance(obj, list):
        return [_strip_private(x, include_private) for x in obj]
    return obj


def _extract_plans(battle):
    """Build replayable locked plans for red/blue without local paths."""
    armies = battle.get("armies") or {}
    plans = battle.get("plans") or {}
    out = {}
    for side in SIDES:
        a = armies.get(side) or {}
        p = plans.get(side) or {}
        if a.get("units"):
            out[side] = {
                "commander": str(p.get("general") or a.get("name") or side.capitalize()),
                "says": str(p.get("says") or ""),
                "expects": str(p.get("expects") or ""),
                "advance_after": 0.0,
                "units": copy.deepcopy(a["units"]),
                "works": copy.deepcopy(a.get("works") or []),
                "rules": copy.deepcopy(a.get("rules") or []),
                **({"tent": copy.deepcopy(p["tent"])} if isinstance(p.get("tent"), dict) else {}),
            }
        elif p.get("units"):
            out[side] = _strip_private(p)
    return out


def _extract_inputs(battle, competitors):
    """Combine exact tick-stamped inputs (with effective arrival ticks) or journal events."""
    result = battle.get("result") or {}
    raw_inputs = result.get("inputs") or battle.get("inputs")
    arrivals = {}
    out = []
    if isinstance(raw_inputs, list) and raw_inputs:
        for item in raw_inputs:
            if isinstance(item, dict) and item.get("kind") == "order_arrived":
                key = (item.get("side"), int(item.get("order_no", 0)))
                arrivals[key] = item
        seq = 0
        for item in raw_inputs:
            if not isinstance(item, dict):
                continue
            kind = item.get("kind")
            if kind not in ("order", "parley"):
                continue
            seq += 1
            side = item.get("side")
            tick = item.get("tick")
            order_no = int(item.get("order_no", 0)) if item.get("order_no") is not None else 0
            arr = arrivals.get((side, order_no)) if kind == "order" and order_no else None
            eff_tick = arr.get("effective_tick") if arr else None
            delivery = round((eff_tick - tick) * TICK_SECONDS, 2) if (isinstance(tick, int) and isinstance(eff_tick, int)) else None
            out.append({
                "order_id": f"{side}-{kind}-{order_no or seq}",
                "tick": tick,
                "effective_tick": eff_tick,
                "delivery_seconds": delivery,
                "side": side,
                "competitor_id": (competitors.get(side) or {}).get("id", side),
                "kind": kind,
                "status": arr.get("status") if arr else ("recorded" if isinstance(tick, int) else "approx"),
                "data": _strip_private(item.get("data") or {}),
            })
        return out
    seq = 0
    for e in battle.get("events") or []:
        if not isinstance(e, dict):
            continue
        side = e.get("side")
        for kind in ("order", "parley"):
            if kind in e:
                seq += 1
                out.append({
                    "order_id": f"{side}-{kind}-{seq}",
                    "tick": None,
                    "effective_tick": None,
                    "delivery_seconds": None,
                    "t": e.get("t"),
                    "side": side,
                    "competitor_id": (competitors.get(side) or {}).get("id", side),
                    "kind": kind,
                    "status": "time_only",
                    "data": _strip_private(e[kind] if isinstance(e[kind], dict) else {"value": e[kind]}),
                })
    return out


def build_record(battle, *, competitors=None, challenge_id=None, fallbacks=None, usage=None, include_private=False):
    """Build a sanitized towers-match/v1 record from a journal battle dict."""
    if not isinstance(battle, dict):
        raise ValueError("battle must be a dict")
    leads = battle.get("leads") or {}
    plans_raw = battle.get("plans") or {}
    armies_raw = battle.get("armies") or {}
    comp_ids = competitors or battle.get("competitors") or {}
    comps = {}
    for side in SIDES:
        role = str(leads.get(side) or "unknown")
        cid = str(comp_ids.get(side) or role or side)
        name = str((plans_raw.get(side) or {}).get("general") or (armies_raw.get(side) or {}).get("name") or "")
        comps[side] = {"id": cid, "role": role, "name": name}

    raw_res = battle.get("result") or {}
    winner_side = raw_res.get("winner")
    result = None
    if raw_res:
        result = {
            "winner": winner_side,
            "winner_id": comps[winner_side]["id"] if winner_side in SIDES else None,
            "how": raw_res.get("how"),
            "seconds": raw_res.get("seconds"),
            "dead": raw_res.get("dead"),
            "standing": raw_res.get("standing"),
            "story": list(raw_res.get("story") or []),
            "kills": raw_res.get("kills"),
            "support": raw_res.get("support"),
            "accord": raw_res.get("accord"),
        }

    events = []
    for e in battle.get("events") or []:
        if not isinstance(e, dict):
            continue
        if not include_private and "thought" in e:
            continue
        events.append(_strip_private(e, include_private))

    out = {
        "schema": SCHEMA,
        "when": battle.get("when"),
        "build": battle.get("build") or "unknown",
        "engine": battle.get("engine"),
        "rules_version": battle.get("rules_version") or RULES_VERSION,
        "content_version": battle.get("content_version") or content_version(),
        "map": battle.get("map") or "meadow",
        "size": battle.get("size") or "medium",
        "seed": battle.get("seed"),
        "purse": battle.get("purse", battle.get("credits")),
        "same": bool(battle.get("same", False)),
        "memory": battle.get("memory") or "unknown",
        "challenge_id": challenge_id or battle.get("challenge_id"),
        "competitors": comps,
        "plans": _extract_plans(battle),
        "inputs": _extract_inputs(battle, comps),
        "checkpoints": copy.deepcopy(raw_res.get("checkpoints") or battle.get("checkpoints") or []),
        "fallbacks": list(fallbacks if fallbacks is not None else (battle.get("fallbacks") or [])),
        "usage": {
            "wakes": copy.deepcopy(battle.get("wakes") or {}),
            "reported": usage if usage is not None else "unknown",
        },
        "result": result,
        "events": events,
    }
    return _strip_private(out, include_private)


def from_journal(path_or_dict, **kwargs):
    if isinstance(path_or_dict, dict):
        return build_record(path_or_dict, **kwargs)
    data = json.loads(Path(path_or_dict).read_text(encoding="utf-8"))
    return build_record(data, **kwargs)


def timeline(record):
    """Plain-text chronological event timeline for humans (also used when build differs)."""
    comps = record.get("competitors") or {}
    r_info = comps.get("red") or {}
    b_info = comps.get("blue") or {}
    lines = [
        f"Match record ({record.get('schema', SCHEMA)})  {record.get('map', '?')} {record.get('size', '')}  seed {record.get('seed', '?')}",
        f"  build {record.get('build', 'unknown')}  rules {record.get('rules_version', '?')}  content {record.get('content_version', '?')}  purse {record.get('purse', '?')}",
        f"  red:  {r_info.get('id', '?')} ({r_info.get('name', '')})  vs  blue: {b_info.get('id', '?')} ({b_info.get('name', '')})",
    ]
    if record.get("fallbacks"):
        lines.append(f"  fallbacks: {record['fallbacks']}")
    for inp in record.get("inputs") or []:
        when = f"tick {inp['tick']}" if isinstance(inp.get("tick"), int) else f"{inp.get('t', '?')}s"
        if isinstance(inp.get("effective_tick"), int):
            when += f" -> eff {inp['effective_tick']}"
        lines.append(f"  [{when}] {inp.get('competitor_id', inp.get('side', '?'))} {inp.get('kind', '?')}: {json.dumps(inp.get('data') or {})}")
    if not record.get("inputs"):
        for e in record.get("events") or []:
            if "news" in e:
                lines.append(f"  [{e.get('t', '?')}s] {e.get('side', '?')}: {e['news']}")
    res = record.get("result")
    if res:
        lines.append(f"  -> {res.get('winner_id') or res.get('winner') or 'draw'} ({res.get('how', '?')}) after {res.get('seconds', '?')}s, dead {res.get('dead')}")
        for s in (res.get("story") or [])[:4]:
            lines.append(f"     {s}")
    else:
        lines.append("  -> unfinished")
    return "\n".join(lines)


def _check_compat(record, cur_build=None, cur_rules=None, cur_content=None):
    cur_build = cur_build or build_rev()
    cur_rules = cur_rules or RULES_VERSION
    cur_content = cur_content or content_version()
    reasons = []
    rec_build = record.get("build") or "unknown"
    if rec_build == "unknown" or cur_build == "unknown" or rec_build != cur_build:
        reasons.append(f"build mismatch (record {rec_build}, local {cur_build})")
    if record.get("rules_version") != cur_rules:
        reasons.append(f"rules mismatch (record {record.get('rules_version')}, local {cur_rules})")
    if record.get("content_version") != cur_content:
        reasons.append(f"content mismatch (record {record.get('content_version')}, local {cur_content})")
    if record.get("seed") is None:
        reasons.append("missing seed")
    if not all((record.get("plans") or {}).get(s) for s in SIDES):
        reasons.append("missing locked plans for both sides")
    return (len(reasons) == 0), reasons


def _find_godot(godot_bin=None):
    if godot_bin:
        return godot_bin
    return shutil.which("godot") or shutil.which("godot4")


def _parse_replay_stdout(text_out, plans):
    actual = {"winner": None, "how": None, "left": None, "dead": None, "seconds": None}
    checks = []
    red_name = str((plans.get("red") or {}).get("commander") or "")
    blue_name = str((plans.get("blue") or {}).get("commander") or "")
    for line in text_out.splitlines():
        m = CHECK_RE.match(line.strip())
        if m:
            checks.append({"tick": int(m.group("tick")), "hash": int(m.group("hash"))})
            continue
        rm = RESULT_RE.match(line.strip())
        if rm:
            title = rm.group("title")
            winner = None
            if title.endswith(" wins"):
                wname = title[:-5]
                if wname == red_name and wname != blue_name:
                    winner = "red"
                elif wname == blue_name and wname != red_name:
                    winner = "blue"
                else:
                    winner = wname
            actual = {
                "winner": winner,
                "how": rm.group("how"),
                "left": int(rm.group("left")),
                "dead": {"red": int(rm.group("d0")), "blue": int(rm.group("d1"))},
                "seconds": int(rm.group("t")),
            }
    return actual, checks


def replay_record(record, *, godot_bin=None, timeout=180, current_build=None, current_rules=None, current_content=None):
    """Rerun a same-build match headlessly without models; else return plain timeline."""
    ok, reasons = _check_compat(record, current_build, current_rules, current_content)
    if not ok:
        return {
            "mode": "timeline",
            "compatible": False,
            "reasons": reasons,
            "timeline": timeline(record),
        }
    godot = _find_godot(godot_bin)
    if not godot:
        return {
            "mode": "timeline",
            "compatible": False,
            "reasons": ["godot executable not found"],
            "timeline": timeline(record),
        }
    plans = record["plans"]
    replay_inputs = [
        {"tick": i["tick"], "side": i["side"], "kind": i["kind"], "data": i["data"]}
        for i in (record.get("inputs") or [])
        if isinstance(i, dict) and isinstance(i.get("tick"), int) and i.get("kind") in ("order", "parley")
    ]
    with tempfile.TemporaryDirectory(prefix="towers-replay-") as tmp:
        td = Path(tmp)
        red_p, blue_p, inp_p = td / "red.json", td / "blue.json", td / "inputs.json"
        red_p.write_text(json.dumps(plans["red"]), encoding="utf-8")
        blue_p.write_text(json.dumps(plans["blue"]), encoding="utf-8")
        inp_p.write_text(json.dumps({"inputs": replay_inputs}), encoding="utf-8")
        cmd = [
            godot, "--headless", "--path", str(FIGHT_DIR), "--fixed-fps", "30", "--",
            "--quick", f"--seed={int(record['seed'])}", f"--map={record['map']}", f"--size={record['size']}",
            f"--replay={inp_p}", str(red_p), str(blue_p),
        ]
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, check=False)
    actual, actual_checks = _parse_replay_stdout(proc.stdout, plans)
    expected = record.get("result") or {}
    exp_checks = {int(c["tick"]): int(c["hash"]) for c in (record.get("checkpoints") or []) if isinstance(c, dict) and "tick" in c and "hash" in c}
    act_checks = {c["tick"]: c["hash"] for c in actual_checks}
    mismatches = [
        {"tick": t, "expected": exp_checks[t], "actual": act_checks.get(t)}
        for t in sorted(exp_checks)
        if act_checks.get(t) != exp_checks[t]
    ]
    outcome_match = (
        proc.returncode == 0
        and actual.get("winner") == expected.get("winner")
        and actual.get("how") == expected.get("how")
        and actual.get("dead") == expected.get("dead")
    )
    return {
        "mode": "replay",
        "compatible": True,
        "returncode": proc.returncode,
        "matched": outcome_match and not mismatches,
        "outcome_match": outcome_match,
        "checkpoint_mismatches": mismatches,
        "expected": {k: expected.get(k) for k in ("winner", "how", "dead")},
        "actual": actual,
        "checkpoints_actual": actual_checks,
    }


def main(argv=None):
    parser = argparse.ArgumentParser(prog="python3 -m arena.record")
    sub = parser.add_subparsers(dest="cmd", required=True)
    ex = sub.add_parser("export", help="export a private journal JSON to a shareable match record")
    ex.add_argument("journal", type=Path)
    ex.add_argument("out", type=Path)
    ex.add_argument("--challenge", default=None)
    tl = sub.add_parser("timeline", help="print plain event timeline for a match record")
    tl.add_argument("record", type=Path)
    rp = sub.add_parser("replay", help="replay a same-build match record headlessly without models")
    rp.add_argument("record", type=Path)
    args = parser.parse_args(argv)
    if args.cmd == "export":
        rec = from_journal(args.journal, challenge_id=args.challenge)
        args.out.write_text(json.dumps(rec, indent=1), encoding="utf-8")
        print(f"Wrote {args.out} ({rec['schema']}, {len(rec['inputs'])} inputs, build {rec['build']})")
        return 0
    rec = json.loads(args.record.read_text(encoding="utf-8"))
    if args.cmd == "timeline":
        print(timeline(rec))
        return 0
    out = replay_record(rec)
    if out["mode"] == "timeline":
        print("Cannot replay (" + "; ".join(out["reasons"]) + "). Plain timeline:")
        print(out["timeline"])
        return 0
    status = "MATCH" if out["matched"] else "DIFF"
    print(f"{status} expected={out['expected']} actual={out['actual']} checkpoint_mismatches={len(out['checkpoint_mismatches'])}")
    return 0 if out["matched"] else 1


if __name__ == "__main__":
    sys.exit(main())
