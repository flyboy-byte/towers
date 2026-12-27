"""Every battle, kept as one readable file on this computer: who led, what they brought, what they
ordered and when, how it went, how it ended. For learning from. Nothing is sent anywhere.

    python -m arena.journal          the last battles in plain words
    python -m arena.journal 20       more of them
"""
import json
import os
import sys
import time
from pathlib import Path

HOME = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "towers-saves/battles"
EVERY = 10          # battle seconds between two looks at the field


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
        self.now = {"when": stamp, **known, "result": None, "events": [], "field": []}
        self.clock, self.look = 0, -EVERY
        self.heard = {}
        self.write()

    def event(self, side, what, data):
        if self.now:
            self.now["events"].append({"t": self.clock, "side": side, what: data})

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
    lines = [f"{b['when']}  {b.get('map', '?')} {b.get('size', '')}  seed {b.get('seed', '?')}"]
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
    else:
        lines.append("  -> not finished")
    return "\n".join(lines)


if __name__ == "__main__":
    for battle in reversed(last(int(sys.argv[1]) if len(sys.argv) > 1 else 5)):
        print(tell(battle), end="\n\n")
