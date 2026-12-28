"""Every battle, kept as one readable file on this computer: who led, what they brought, what they
ordered and when, how it went, how it ended. For learning from. Nothing is sent anywhere.

    python -m arena.journal          the last battles in plain words
    python -m arena.journal 20       more of them
"""
import hashlib
import json
import os
import subprocess
import sys
import time
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HOME = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "towers-saves/battles"
RULES_VERSION = "fight-rules/v1"
PRICES_PATH = ROOT / "fight/prices.json"


@lru_cache(maxsize=1)
def content_version():
    """Short deterministic version tag derived from fight/prices.json."""
    try:
        raw = PRICES_PATH.read_bytes()
    except OSError:
        return "fight-content/unknown"
    return f"fight-content/{hashlib.sha256(raw).hexdigest()[:12]}"


@lru_cache(maxsize=1)
def build_rev():
    """Short git commit hash for this checkout, or 'unknown'."""
    try:
        out = subprocess.run(
            ["git", "rev-parse", "--short", "HEAD"],
            cwd=ROOT, capture_output=True, text=True, timeout=2, check=False,
        )
        rev = out.stdout.strip()
        return rev if out.returncode == 0 and rev else "unknown"
    except (OSError, subprocess.SubprocessError):
        return "unknown"


@lru_cache(maxsize=1)
def engine_version():
    """Installed Godot version string if available, else None."""
    for cmd in ("godot", "godot4"):
        try:
            out = subprocess.run(
                [cmd, "--version"],
                capture_output=True, text=True, timeout=2, check=False,
            )
            ver = out.stdout.strip().splitlines()[0] if out.stdout.strip() else ""
            if out.returncode == 0 and ver:
                return ver
        except (OSError, subprocess.SubprocessError):
            continue
    return None
EVERY = 10          # battle seconds between two looks at the field
TURNING_MARKS = (
    "charged in the flank", "taken in the flank", "cut off", "breaking!", "cut down!",
    "standard has fallen", "broken through", "lull", "rally", "no one left standing",
    "lays down arms", "allowed to leave", "withdrawing", "VERDICT",
)


def _kills_by_kind(result):
    """Parse fight.gd combat.tally ({'0 halberd': [dmg, kills]}) into {side: {kind: kills}}."""
    out = {"red": {}, "blue": {}}
    raw = (result or {}).get("kills")
    if not isinstance(raw, dict):
        return out
    for key, val in raw.items():
        if not isinstance(key, str) or not isinstance(val, (list, tuple)) or len(val) < 2:
            continue
        team, _, kind = key.partition(" ")
        side = "red" if team == "0" else ("blue" if team == "1" else None)
        if side and kind and isinstance(val[1], (int, float)) and val[1] > 0:
            k = kind.removesuffix(" charge")
            out[side][k] = out[side].get(k, 0) + int(val[1])
    return out


def _army_stats(now):
    """Build compact per-side army cost and headcount from plans or host armies."""
    costs, men = {}, {}
    plans = now.get("plans") or {}
    armies = now.get("armies") or {}
    for side in ("red", "blue"):
        p = plans.get(side) or {}
        a = armies.get(side) or {}
        if "cost" in a:
            costs[side] = int(a["cost"])
        elif "cost" in p:
            costs[side] = int(p["cost"])
        units = a.get("units") or []
        if units:
            men[side] = sum(roll(units).values())
        elif "men" in p:
            men[side] = int(p["men"])
    return costs, men


def roll(units):
    men = {}
    for u in units or []:
        men[u["type"]] = men.get(u["type"], 0) + int(u.get("count", 1))
    return men


class Journal:
    def __init__(self, home=HOME):
        self.home, self.now = home, None

    def start(self, **known):
        stamp = time.strftime("%Y-%m-%d_%H-%M-%S")
        self.path = self.home / f"{stamp}.json"
        n = 1
        while self.path.exists():
            n += 1
            self.path = self.home / f"{stamp}_{n}.json"
        build = known.pop("build", None) or build_rev()
        engine = known.pop("engine", None) or engine_version()
        rules_ver = known.pop("rules_version", None) or RULES_VERSION
        content_ver = known.pop("content_version", None) or content_version()
        purse = known.get("purse", known.get("credits"))
        memory = known.get("memory") or (("studied" if known["study"] else "fresh") if "study" in known else "unknown")
        self.now = {
            "when": stamp,
            "build": build,
            "engine": engine,
            "rules_version": rules_ver,
            "content_version": content_ver,
            "purse": purse,
            "memory": memory,
            **known,
            "result": None,
            "events": [],
            "turning_events": [],
            "field": [],
            "wakes": {},
            "losses_by_kind": {},
            "winner_summary": None,
        }
        self.clock, self.look = 0, -EVERY
        self.heard = {}
        self.write()

    def event(self, side, what, data):
        if self.now:
            self.now["events"].append({"t": self.clock, "side": side, what: data})
            if what == "news" and isinstance(data, str) and any(m in data for m in TURNING_MARKS):
                self.now.setdefault("turning_events", []).append({"t": self.clock, "side": side, "event": data[:200]})

    def wakes(self, counts):
        if self.now and isinstance(counts, dict):
            self.now["wakes"] = counts

    def losses_by_kind(self, data):
        if self.now and isinstance(data, dict):
            self.now["losses_by_kind"] = data
            if self.now.get("result") is not None:
                self._refresh_stats()
            self.write()

    def summary(self, side, text):
        if self.now:
            self.now["winner_summary"] = {"side": side, "text": text}
            self.write()

    def _refresh_stats(self):
        if not self.now:
            return
        costs, men = _army_stats(self.now)
        orders = {"red": 0, "blue": 0}
        for e in self.now.get("events", []):
            if "order" in e and e.get("side") in orders:
                orders[e["side"]] += 1
        leads = self.now.get("leads") or {}
        armies = self.now.get("armies") or {}
        plans = self.now.get("plans") or {}
        self.now["summary_stats"] = {
            "generals": {
                s: {"who": leads.get(s, "?"), "name": (plans.get(s) or {}).get("general") or (armies.get(s) or {}).get("name", "")}
                for s in ("red", "blue")
            },
            "army_cost": costs,
            "army_men": men,
            "kills_by_kind": _kills_by_kind(self.now.get("result")),
            "losses_by_kind": self.now.get("losses_by_kind") or {},
            "order_counts": orders,
            "wakes": self.now.get("wakes") or {},
            "turning_count": len(self.now.get("turning_events") or []),
        }

    def report(self, reports):
        if not self.now or self.now["result"]:
            return
        self.clock = max([r.get("time", 0) for r in reports.values()] or [0])
        for side, r in reports.items():
            news, old = r.get("news", []), self.heard.get(side, [])
            for line in news:
                if line not in old:
                    self.event(side, "news", line)
            self.heard[side] = news
        if self.clock >= self.look + EVERY:
            self.look = self.clock
            self.now["field"].append({"t": self.clock, **{side: [{k: c.get(k) for k in ("name", "men", "mood", "order", "side", "ahead", "hurt_resting")} for c in r.get("own", [])]
                                                          for side, r in reports.items()}})
            self.write()

    def end(self, result):
        if self.now:
            self.now["result"] = result
            self._refresh_stats()
            self.write()

    def close(self):
        if self.now:
            self.write()
        self.now = None

    def write(self):
        try:
            self.home.mkdir(parents=True, exist_ok=True)
            part = self.path.with_suffix(".part")
            part.write_text(json.dumps(self.now, indent=1))
            part.replace(self.path)
        except OSError as error:        # a full disk must not stop a battle
            print(f"battle log not written: {error}", file=sys.stderr)


def last(n, home=HOME):
    """The newest n battles, newest first; a file that cannot be read is passed over."""
    out = []
    for path in sorted(home.glob("*.json"), reverse=True) if home.is_dir() else []:
        try:
            out.append(json.loads(path.read_text()))
        except (OSError, ValueError):
            continue
        if len(out) >= n:
            break
    return out


def about_player(n=5, home=HOME):
    """How the player at this computer has fought, for an agent about to face them."""
    out = []
    for b in last(60, home):
        side = next((s for s, who in b.get("leads", {}).items() if who == "me"), None)
        if not side or not b.get("result") or side not in b.get("armies", {}):
            continue
        a, r = b["armies"][side], b["result"]
        out.append({"map": b.get("map"), "men": roll(a["units"]), "works": sorted({w["type"] for w in a["works"]}),
                    "where": [{k: u.get(k) for k in ("type", "count", "x", "z")} for u in a["units"]],
                    "opening": [{k: v for k, v in rule.items() if k in ("who", "do", "target", "when", "form")} for rule in a["rules"]][:12],
                    "orders": [{"t": e["t"], **{k: v for k, v in e["order"].items() if k in ("who", "do", "target", "wing")}} for e in b["events"] if e["side"] == side and "order" in e][:12],
                    "ended": "draw" if not r["winner"] else "they won" if r["winner"] == side else "they lost", "how": r["how"], "seconds": r["seconds"]})
        if len(out) >= n:
            break
    return out


def tell(b):
    r = b.get("result")
    meta = []
    if b.get("build"):
        meta.append(f"build {b['build']}")
    if b.get("engine"):
        meta.append(f"engine {b['engine']}")
    purse = b.get("purse", b.get("credits"))
    if purse is not None:
        meta.append(f"purse {purse}")
    if b.get("memory"):
        meta.append(str(b["memory"]))
    if b.get("deployment_only"):
        meta.append("deployment-only")
    head = f"{b['when']}  {b.get('map', '?')} {b.get('size', '')}  seed {b.get('seed', '?')}"
    if meta:
        head += "  [" + " · ".join(meta) + "]"
    lines = [head]
    for side in ("red", "blue"):
        a = b.get("armies", {}).get(side)
        if a:
            who = b.get("leads", {}).get(side, "?")
            tag = ""
            if who in ("agent", "sol", "sonnet", "opus") and ("study" in b or "studied" in b):
                n = (b.get("studied") or {}).get(side, 0)
                tag = f" [studied {n}]" if b.get("study", True) else " [fresh]"
            men = ", ".join(f"{n} {k}" for k, n in roll(a["units"]).items())
            lines.append(f"  {side} ({who}{tag}) {a['name']}: {men}" + (f" + {', '.join(w['type'] for w in a['works'])}" if a["works"] else ""))
    for e in b.get("events", []):
        for what in ("order", "parley"):
            if what in e:
                lines.append(f"  {e['t']:>4}s {e['side']} {what}: " + json.dumps({k: v for k, v in e[what].items() if v not in ("", {}, None)}))
    if r:
        lines.append(f"  -> {r['winner'] or 'nobody'} wins ({r['how']}) after {r['seconds']} s, dead {r['dead']['red']} red, {r['dead']['blue']} blue")
        lines += [f"     {s}" for s in r.get("story", [])[1:]]
        ws = b.get("winner_summary")
        if isinstance(ws, dict) and ws.get("text"):
            lines.append(f"     Summary ({ws.get('side', '?')}): {ws['text']}")
    else:
        lines.append("  -> not finished")
    return "\n".join(lines)


if __name__ == "__main__":
    for battle in reversed(last(int(sys.argv[1]) if len(sys.argv) > 1 else 5)):
        print(tell(battle), end="\n\n")
