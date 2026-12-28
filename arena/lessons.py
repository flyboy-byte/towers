"""What a battle teaches, worked out from its own record: no model is asked, so it costs nobody anything.

A general gets the few lines that would change the next plan, not the log."""
import re

SIDES = ("red", "blue")
KEEP = 6                # battles kept for each general
ANSWERS = {
    "archer": "shield roofs on the way in, mantlets, or get there sooner",
    "crossbow": "shield roofs or mantlets on the way in; reach them while they reload",
    "ballista": "come in loose, or send something quick at it",
    "pike": "shoot them first or go round; never straight on, never with horses",
    "halberd": "shoot them first, or tie them up with shields and hit the side",
    "spearman": "shoot them first or go round the end of their line",
    "horse": "pikes or stakes where they came from",
    "lancer": "pikes or stakes where they came from",
    "knight": "halberds and maces, or two companies on them at once",
    "axe": "shoot them on the way in: they have almost no guard",
}
TOLD = re.compile(r"breaking!|cut down!|taken in the flank|cut off|gate broken|at the wall!|in the courtyard|is wrecked|way in is open|standard has fallen|laid down arms|sounds the withdrawal")


def mark(marks, news):
    """Keep the lines that mattered: a report only carries the last ten."""
    for line in news if isinstance(news, list) else []:
        if isinstance(line, str) and TOLD.search(line) and line not in marks and len(marks) < 24:
            marks.append(line[:140])


def _when(line):
    m = re.match(r"(\d+)s: ", line)
    return int(m.group(1)) if m else None


def lessons(side, name, role, result, report, marks, men):
    """At most five plain lines for one general."""
    foe = SIDES[1 - SIDES.index(side)]
    out = []
    won = result.get("winner") == side
    dead, up = result.get("dead") or {}, result.get("standing") or {}
    if result:
        out.append(f"You {'won' if won else 'lost' if result.get('winner') else 'drew'} ({result.get('how')}, {result.get('seconds')} s): "
                   f"{dead.get(side, 0)} of yours and {dead.get(foe, 0)} of theirs dead; {up.get(side, 0)} against {up.get(foe, 0)} still up.")
    way = next((_when(m) for m in marks if "gate broken" in m or "at the wall!" in m), None)
    fell = [m for m in marks if name and m.partition(": ")[2].startswith(f"{name}'s ") and ("breaking!" in m or "cut down!" in m)]
    if fell:
        first = fell[0]
        what = first.partition(f"{name}'s ")[2].replace(" breaking!", "").replace(" cut down!", "")
        t = _when(first)
        line = f"Your {what} broke first, at {t} s; {len(fell)} of your companies broke in all."
        if role == "attack" and way is not None and t is not None and t < way + 12:
            line += f" The first way in opened at {way} s: they were spent before the rest came. Send the assault as one, with when {{\"way_open\": true}}."
        out.append(line)
    if role == "attack" and not won:
        got_in = any("in the courtyard" in m for m in marks)
        if way is None:
            out.append("No way in ever opened: guard the engines' crews and shoot the wall clear above them.")
        elif not got_in:
            out.append("A way in opened but nobody reached the courtyard: put your heaviest foot first through one door, not a few men through each.")
        else:
            out.append("You reached the courtyard but could not keep more men in it than they had: follow the first company in at once with everything.")
    if role == "defend" and not won:
        out.append("They took the courtyard: keep a bigger fresh company in the yard and send it to the first way that opens.")
    killers = sorted((report.get("your_dead_by") or {}).items(), key=lambda kv: -kv[1] if isinstance(kv[1], (int, float)) else 0)
    if killers and isinstance(killers[0][1], (int, float)) and killers[0][1] >= 5:
        kind, n = killers[0]
        out.append(f"{kind} killed most of your men ({int(n)})" + (f": {ANSWERS[kind]}." if kind in ANSWERS else "."))
    idle = [c for c in report.get("own") or [] if isinstance(c, dict) and isinstance(c.get("men"), int) and isinstance(c.get("of"), int)
            and c["of"] >= 8 and c["men"] >= c["of"] * 0.9]
    if idle and not won and result:
        out.append(f"{', '.join(str(c.get('name')) for c in idle[:3])} ended almost untouched: men who never fought cannot win it. Use them sooner.")
    return out[:5]


def keep(entries):
    """Finished battles outlast ones cut short."""
    ended = [e for e in entries if e.get("ended", True)]
    short = [e for e in entries if not e.get("ended", True)][-1:]
    chosen = ended[-(KEEP - len(short)):] + short
    return [e for e in entries if any(e is c for c in chosen)]


def choose(entries, field, role, most=3):
    """The ones most like the battle to come, newest last."""
    def like(i):
        e = entries[i]
        return (e.get("ended", True), e.get("role", "") == role, e.get("map") == field, i)
    return [entries[i] for i in sorted(sorted(range(len(entries)), key=like)[-most:])]


def record(entries):
    """Won and lost, by what was asked of him."""
    out = {}
    for e in entries:
        if e.get("ended") and "won" in e:
            key = f"{e.get('role') + ' ' if e.get('role') else ''}{e.get('map') or 'field'}"
            row = out.setdefault(key, {"won": 0, "lost": 0})
            row["won" if e["won"] else "lost"] += 1
    return out
