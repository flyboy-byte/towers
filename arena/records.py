"""What each lasting competitor has done, counted from the battle logs on this computer: for the
shield and the two lines beside it on screen. Nothing here is told to any general.

A competitor is who plays ("me", "sol", "sonnet", "opus", or an id given by name), never the name a
general takes for one battle. The computer's armies and whoever comes by a link have no record.
"""
import re
from collections import Counter
from pathlib import Path

from .fairness import _load_battles
from .journal import HOME, roll

SIDES = ("red", "blue")
KNOWN = {"me": "you", "sol": "Sol", "sonnet": "Sonnet", "opus": "Opus"}
NOBODY = ("computer", "friend", "agent", "guest-", "unassigned:")
PLURAL = {"axe": "axemen", "horse": "horsemen", "sword": "swordsmen", "spearman": "spearmen", "heavy_spear": "heavy spearmen",
          "levy": "levies", "netman": "net fighters", "firepot": "fire-pot throwers", "ballista": "ballistae", "standard": "standard bearers"}


def lasting(cid):
    """The id a record is kept under, or "" for one that has none. Two seats of one model share it."""
    if not isinstance(cid, str) or not cid or cid.startswith(NOBODY):
        return ""
    seat = re.fullmatch(r"(me|sol|sonnet|opus)-[12]", cid)
    return seat.group(1) if seat else cid


def _who(battle, side):
    comps, leads = battle.get("competitors") or {}, battle.get("leads") or {}
    if side in comps:
        return lasting(comps[side])
    return leads[side] if leads.get(side) in KNOWN else ""      # logs from before competitors were written


def _units(battle, side):
    army = (battle.get("armies") or {}).get(side) or (battle.get("plans") or {}).get(side) or {}
    if army.get("units"):
        return roll(army["units"])
    return army.get("by_kind") or {}


def count(home=Path(HOME)):
    """Returns ({id: two short lines at most}, {"a|b": the last meeting of the two})."""
    battles, _ = _load_battles(Path(home))
    seen = {}       # id -> counts
    meetings = {}
    for b in reversed(battles):     # oldest first, so that the last meeting wins
        try:
            result = b["result"]
            winner = result.get("winner")
            ids = {s: _who(b, s) for s in SIDES}
            broke = Counter(((result.get("accord") or {}).get("broken") or {}).values())
            for side in SIDES:
                if not ids[side]:
                    continue
                c = seen.setdefault(ids[side], {"battles": 0, "won": 0, "bought": Counter(), "broke": 0})
                c["battles"] += 1
                c["won"] += winner == side
                c["broke"] += broke[side]
                c["bought"].update(_units(b, side))
            a, z = ids["red"], ids["blue"]
            if a and z and a != z:
                field = str(b.get("map") or "").replace("_", " ")[:24]
                end = "neither won" if winner not in SIDES else f"{KNOWN.get(ids[winner], ids[winner])} won"
                meetings["|".join(sorted((a, z)))] = f"Last met{' on the ' + field if field else ''}; {end}."
        except (KeyError, TypeError, ValueError, AttributeError):
            continue        # an old or odd log teaches nothing
    lines = {}
    for cid, c in seen.items():
        words = f"Won {c['won']} of {c['battles']}."
        if c["bought"]:
            kind = c["bought"].most_common(1)[0][0]
            words += f" Buys {PLURAL.get(kind, kind.replace('_', ' ') + 's')} above all."
        if c["broke"]:
            words += f"\nHas broken its word {c['broke']} time{'s' if c['broke'] > 1 else ''}."
        lines[cid] = words
    return lines, meetings
