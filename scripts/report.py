#!/usr/bin/env python3
"""Read and compare Towers F9 report.json files without starting Godot.

  scripts/report.py --explain PATH              inspect one F9 folder or report.json
  scripts/report.py --compare EXPECTED ACTUAL   compare two report JSON files
"""
import argparse, json, math, sys
from pathlib import Path

TICK_S, POS_TOL_M, TARGET_TOL_M, TIME_TOL_S, TICK_TOL = 1.0 / 30.0, 0.5, 1.0, 0.05, 0
STAGES = ("selected_company", "world_target", "submitted_order", "result")
CORE_KEYS = ("who", "do", "target", "wing", "side", "ahead", "via", "turn", "width", "form", "keep", "then", "when", "by")


def load_report(path):
    p = Path(path)
    return json.loads((p / "report.json" if p.is_dir() else p).read_text())


def local_to_world(side, across_m, ahead_m):
    """Inverse of Command.across/ahead (fight/command.gd): team-local -> world (x, z)."""
    x, z = float(across_m), float(ahead_m)
    return (-x, z) if side == "red" else (x, -z)


def _num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def _pt(v):
    return (float(v[0]), float(v[1])) if isinstance(v, (list, tuple)) and len(v) == 2 and _num(v[0]) and _num(v[1]) else None


def _dist(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def _who(raw):
    return raw if isinstance(raw, list) else ([str(raw)] if raw else [])


def _who_eq(a, b):
    sa, sb = {str(x) for x in _who(a)}, {str(x) for x in _who(b)}
    return bool(sa and sb and ("all" in sa or "all" in sb or sa == sb))


def _core(d):
    if not isinstance(d, dict):
        return {}
    return {k: round(float(v), 1) if k in ("side", "ahead", "turn", "width") and _num(v) else (_who(v) if k == "who" else v)
            for k in CORE_KEYS if (v := d.get(k)) not in (None, "", [], {}, False)}


def _order_world(item):
    d = item.get("data") if isinstance(item.get("data"), dict) else item
    return local_to_world(str(item.get("side", "red")), d["side"], d["ahead"]) if _num(d.get("side")) and _num(d.get("ahead")) else None


def _counts(d):
    return {str(k): int(v) for k, v in d.items() if _num(v) and int(v) > 0} if isinstance(d, dict) else None


def _companies(report):
    raw = report.get("companies")
    if not isinstance(raw, list):
        return {}
    return {
        f"{c['side']}:{c['name']}": {
            "side": str(c["side"]), "name": str(c["name"]),
            "men": int(c["men"]) if _num(c.get("men")) else None,
            "standing": int(c["standing"]) if _num(c.get("standing")) else None,
            "fleeing": int(c["fleeing"]) if _num(c.get("fleeing")) else None,
            "at": _pt(c.get("at")), "standing_at": _pt(c.get("standing_at")), "goal": _pt(c.get("goal")),
            "orders": _counts(c.get("orders")), "heard": _counts(c.get("heard")),
        } for c in raw if isinstance(c, dict) and "side" in c and "name" in c
    }


def _gaps(report):
    if not isinstance(report, dict):
        return ["report is not a JSON object"]
    gaps = [] if report.get("schema") == "report-v2" else [f"older report format ({report.get('schema') or 'no schema'})"]
    trace = report.get("trace")
    gaps.append("no order trace: cannot prove selected company or world target before submission" if not isinstance(trace, list) else
                "order trace is empty (Reins._order hook not wired, or no player orders in last 20 s)" if not trace else
                "trace records Reins._order (picked, target, camera), not raw pre-snap pointer pixels")
    cs = report.get("companies")
    if isinstance(cs, list) and cs:
        gaps += [msg for f, msg in (("standing", "older men counts include fleeing soldiers"), ("goal", "no per-company goal recorded"),
                                    ("heard", "no per-company heard order number recorded")) if any(isinstance(c, dict) and f not in c for c in cs)]
    if "reins_queue" not in report:
        gaps.append("no reins_queue snapshot")
    return gaps


def _sort(issues):
    return sorted(issues, key=lambda x: (STAGES.index(x["stage"]) if x["stage"] in STAGES else 99, float(x.get("t", 1e9))))


def _chain(report, pos_tol_m=POS_TOL_M, target_tol_m=TARGET_TOL_M):
    issues, notes, used = [], [], set()
    add = lambda st, t, msg: issues.append({"stage": st, "t": t, "detail": msg})
    inputs = report.get("inputs") if isinstance(report.get("inputs"), list) else []
    orders = [x for x in inputs if isinstance(x, dict) and x.get("kind") == "order"]
    by_no = {int(o["order_no"]): o for o in orders if _num(o.get("order_no")) and int(o["order_no"]) > 0}
    arrivals = {int(x["order_no"]): x for x in inputs if isinstance(x, dict) and x.get("kind") == "order_arrived" and _num(x.get("order_no"))}
    queue = report.get("reins_queue") if isinstance(report.get("reins_queue"), list) else []
    cmap = _companies(report)

    for e in (report.get("trace") if isinstance(report.get("trace"), list) else []):
        if not isinstance(e, dict):
            continue
        t, etick, side = e.get("t", 0.0), (int(e["tick"]) if _num(e.get("tick")) else 0), str(e.get("side", ""))
        picked, who, verb = _who(e.get("picked")), _who(e.get("who")), str(e.get("verb", ""))
        ono, target = (int(e["order_no"]) if _num(e.get("order_no")) else 0), _pt(e.get("target"))
        if not picked:
            add("selected_company", t, f"t={t}s order had no company selected")
            continue
        if who and not _who_eq(picked, who):
            add("selected_company", t, f"t={t}s picked {picked}, settled o.who {who}")
        who, matched = (who or picked), (by_no.get(ono) if ono > 0 else None)
        if matched is None:
            if ono == 0 and any(isinstance(q, dict) and _who_eq(who, q.get("who")) and (not verb or q.get("do") == verb) for q in queue):
                notes.append(f"t={t}s {who} ({verb}) still waiting in reins_queue")
                continue
            for i, o in enumerate(orders):
                if i not in used and (not side or str(o.get("side", "")) == side) and int(o.get("tick", 0)) >= etick and _who_eq(who, (o.get("data") or {}).get("who")):
                    matched = o
                    used.add(i)
                    break
        if matched is None:
            notes.append(f"t={t}s {who} ({verb}) link to submitted order is unknown")
            continue
        d, ot = (matched.get("data") or {}), _order_world(matched)
        if verb and d.get("do") and verb != str(d["do"]):
            add("submitted_order", t, f"t={t}s queued '{verb}' for {who}, order #{matched.get('order_no', 0)} submitted '{d['do']}'")
        if target and ot and _dist(target, ot) > target_tol_m:
            add("world_target", t, f"t={t}s queued target {list(target)} != order #{matched.get('order_no', 0)} world {[round(ot[0], 1), round(ot[1], 1)]} ({_dist(target, ot):.1f} m > {target_tol_m} m tol)")
        if e.get("target_name") and d.get("target") and str(e["target_name"]) != str(d["target"]):
            add("world_target", t, f"t={t}s named target '{e['target_name']}' != order #{matched.get('order_no', 0)} '{d['target']}'")

    for ono, arr in sorted(arrivals.items()):
        if arr.get("status") not in (None, "", "ok"):
            d = by_no.get(ono, {}).get("data", {})
            add("submitted_order", arr.get("tick", 0) * TICK_S, f"order #{ono} ({d.get('who')} {d.get('do')}) {arr.get('status')}: {arr.get('detail', '')}".strip())

    latest = {k: o for o in orders for k, c in cmap.items() if c["side"] == str(o.get("side", "red")) and ("all" in _who((o.get("data") or {}).get("who")) or c["name"] in _who((o.get("data") or {}).get("who")))}
    for key, o in sorted(latest.items()):
        c, d, ono = cmap[key], (o.get("data") or {}), (int(o["order_no"]) if _num(o.get("order_no")) else 0)
        verb, ot, pos = str(d.get("do", "")), _order_world(o), (c["standing_at"] or c["at"])
        if ono in arrivals and arrivals[ono].get("status") != "ok":
            continue
        if verb and c["orders"] and verb not in c["orders"]:
            if not (verb == "move" and "hold" in c["orders"]):
                add("result", report.get("seconds", 0.0), f"{key}: order #{ono} was '{verb}', now doing {c['orders']}")
        if verb == "move" and ot and pos and _dist(pos, ot) > pos_tol_m:
            dist = _dist(pos, ot)
            msg = f"{key}: order #{ono} targeted {[round(ot[0], 1), round(ot[1], 1)]}, currently {[round(pos[0], 1), round(pos[1], 1)]} ({dist:.1f} m away)"
            holding_near = bool(c["orders"] and "hold" in c["orders"] and dist <= 6.0)
            notes.append(msg) if ((c["orders"] and "move" in c["orders"]) or holding_near) else add("result", report.get("seconds", 0.0), msg)
    return _sort(issues), notes


def compare_reports(expected, actual, pos_tol_m=POS_TOL_M, target_tol_m=TARGET_TOL_M, time_tol_s=TIME_TOL_S, tick_tol=TICK_TOL, replay_echoes_inputs=True):
    tols = {"pos_tol_m": pos_tol_m, "target_tol_m": target_tol_m, "time_tol_s": time_tol_s, "tick_tol": tick_tol}
    if not isinstance(expected, dict) or not isinstance(actual, dict):
        return {"verdict": "NO_DATA", "earliest": None, "issues": [], "missing": ["invalid report object"], "gaps": [], "tolerances": tols, "notes": []}
    ec, ac = _companies(expected), _companies(actual)
    gaps = list(dict.fromkeys(_gaps(expected) if not replay_echoes_inputs else (_gaps(expected) + _gaps(actual))))
    missing = [m for ok, m in (
        (ec, "expected has no companies list"), (ac, "actual has no companies list"),
        (isinstance(expected.get("inputs"), list), "expected has no inputs list"),
        (isinstance(actual.get("inputs"), list), "actual has no inputs list"),
        (_num(expected.get("tick")) or _num(expected.get("seconds")), "expected has no tick/seconds"),
        (_num(actual.get("tick")) or _num(actual.get("seconds")), "actual has no tick/seconds"),
    ) if not ok]
    if not ec and not ac and not isinstance(expected.get("inputs"), list) and not isinstance(actual.get("inputs"), list):
        return {"verdict": "NO_DATA", "earliest": None, "issues": [], "missing": missing, "gaps": gaps, "tolerances": tols, "notes": []}

    chain, notes = _chain(expected, pos_tol_m, target_tol_m)
    issues, t_now = [x for x in chain if x["stage"] != "result"], float(expected.get("seconds", 0.0))
    add = lambda st, t, msg: issues.append({"stage": st, "t": t, "detail": msg})
    if not replay_echoes_inputs and actual.get("inputs") == [] and expected.get("inputs"):
        notes.append("non-live --replay does not echo replayed orders into input_log; state compared directly")
    elif isinstance(expected.get("inputs"), list) and isinstance(actual.get("inputs"), list):
        kf = lambda x: (int(x.get("tick", 0)), str(x.get("side", "")), str(x.get("kind", "")), _core(x.get("data")) if x.get("kind") == "order" else x.get("data"))
        ei = [kf(x) for x in expected["inputs"] if isinstance(x, dict) and x.get("kind") in ("order", "parley")]
        ai = [kf(x) for x in actual["inputs"] if isinstance(x, dict) and x.get("kind") in ("order", "parley")]
        for i, (ak, bk) in enumerate(zip(ei, ai)):
            if ak != bk:
                add("submitted_order", min(ak[0], bk[0]) * TICK_S, f"input[{i}] differs: expected {ak}, actual {bk}")
                break
        else:
            if len(ei) != len(ai):
                add("submitted_order", 0.0, f"input count differs: expected {len(ei)}, actual {len(ai)}")

    if _num(expected.get("tick")) and _num(actual.get("tick")) and abs(int(expected["tick"]) - int(actual["tick"])) > tick_tol:
        add("result", t_now, f"tick differs: expected {int(expected['tick'])}, actual {int(actual['tick'])}")
    elif _num(expected.get("seconds")) and _num(actual.get("seconds")) and abs(float(expected["seconds"]) - float(actual["seconds"])) > time_tol_s:
        add("result", t_now, f"time differs: expected {float(expected['seconds']):.2f}s, actual {float(actual['seconds']):.2f}s")

    if ec and ac:
        if set(ec) != set(ac):
            add("result", t_now, f"company set differs: missing={sorted(set(ec) - set(ac))} extra={sorted(set(ac) - set(ec))}")
        for key in sorted(set(ec) & set(ac)):
            e, a = ec[key], ac[key]
            ecnt, acnt = (e["standing"] if e["standing"] is not None else e["men"]), (a["standing"] if a["standing"] is not None else a["men"])
            missing.append(f"{key}: missing headcount") if (ecnt is None or acnt is None) else (add("result", t_now, f"{key}: count differs: expected {ecnt}, actual {acnt}") if ecnt != acnt else None)
            if e["fleeing"] is not None and a["fleeing"] is not None and e["fleeing"] != a["fleeing"]:
                add("result", t_now, f"{key}: fleeing differs: expected {e['fleeing']}, actual {a['fleeing']}")
            ep, ap = (e["standing_at"], a["standing_at"]) if (e["standing_at"] and a["standing_at"]) else (e["at"], a["at"])
            if not (ecnt == 0 and acnt == 0):
                missing.append(f"{key}: missing position (at)") if (ep is None or ap is None) else (add("result", t_now, f"{key}: position differs by {_dist(ep, ap):.1f} m (> {pos_tol_m} m tol): expected {list(ep)}, actual {list(ap)}") if _dist(ep, ap) > pos_tol_m else None)
            missing.append(f"{key}: missing orders") if (e["orders"] is None or a["orders"] is None) else (add("result", t_now, f"{key}: orders differ: expected {e['orders']}, actual {a['orders']}") if e["orders"] != a["orders"] else None)
            if e["heard"] is not None and a["heard"] is not None and e["heard"] != a["heard"]:
                add("result", t_now, f"{key}: heard differs: expected {e['heard']}, actual {a['heard']}")
            if e["goal"] and a["goal"] and _dist(e["goal"], a["goal"]) > pos_tol_m:
                add("result", t_now, f"{key}: move goal differs by {_dist(e['goal'], a['goal']):.1f} m (> {pos_tol_m} m tol)")

    issues, missing = _sort(issues), list(dict.fromkeys(missing))
    verdict = "MISMATCH" if issues else ("INCOMPLETE" if missing else "MATCH")
    return {"verdict": verdict, "earliest": issues[0] if issues else None, "issues": issues, "missing": missing, "gaps": gaps, "tolerances": tols, "notes": notes}


def explain_report(report, pos_tol_m=POS_TOL_M, target_tol_m=TARGET_TOL_M):
    if not isinstance(report, dict) or not report:
        return {"verdict": "NO_DATA", "summary": {}, "earliest": None, "issues": [], "gaps": ["empty or invalid report"], "notes": []}
    issues, notes = _chain(report, pos_tol_m, target_tol_m)
    gaps = _gaps(report)
    verdict = "NO_DATA" if not any(report.get(k) for k in ("companies", "inputs", "trace")) else ("MISMATCH" if issues else ("INCOMPLETE" if gaps else "OK"))
    return {"verdict": verdict, "summary": {k: report.get(k) for k in ("schema", "build", "seed", "map", "tick", "seconds", "picked")}, "earliest": issues[0] if issues else None, "issues": issues, "gaps": gaps, "notes": notes}


def _tail(res):
    return [f"  also [{x['stage']}]: {x['detail']}" for x in res["issues"][1:]] + [f"  missing: {m}" for m in res.get("missing", ())] + [f"  cannot tell: {g}" for g in res["gaps"]] + [f"  note: {n}" for n in res["notes"]]


def format_diagnosis(res):
    t = res["tolerances"]
    head = {"MATCH": f"MATCH (pos_tol={t['pos_tol_m']}m, target_tol={t['target_tol_m']}m, time_tol={t['time_tol_s']}s, tick_tol={t['tick_tol']})",
            "MISMATCH": f"MISMATCH at {res['earliest']['stage']}: {res['earliest']['detail']}" if res["earliest"] else "MISMATCH",
            "INCOMPLETE": "INCOMPLETE: cannot confirm a match — required evidence is missing",
            "NO_DATA": "NO DATA: nothing usable to compare"}[res["verdict"]]
    return "\n".join([head] + _tail(res))


def format_explanation(exp):
    s = exp["summary"]
    head = f"REPORT {exp['verdict']} | schema={s.get('schema') or 'legacy'} build={s.get('build') or 'unknown'} seed={s.get('seed')} map={s.get('map')} tick={s.get('tick')} t={s.get('seconds')}s picked={s.get('picked') or []}"
    return "\n".join([head] + ([f"  earliest [{exp['earliest']['stage']}]: {exp['earliest']['detail']}"] if exp["earliest"] else []) + _tail(exp))


def exit_code(verdict):
    return 0 if verdict in ("MATCH", "OK") else (1 if verdict == "MISMATCH" else 2)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--explain")
    ap.add_argument("--compare", nargs=2, metavar=("EXPECTED", "ACTUAL"))
    a = ap.parse_args()
    if a.explain:
        e = explain_report(load_report(a.explain))
        print(format_explanation(e))
        sys.exit(exit_code(e["verdict"]))
    if a.compare:
        r = compare_reports(load_report(a.compare[0]), load_report(a.compare[1]))
        print(format_diagnosis(r))
        sys.exit(exit_code(r["verdict"]))
    ap.print_help()
    sys.exit(2)
