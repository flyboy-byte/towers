"""Optional three-round rematch series: blind draft, mirror (diagnostic), adapt.

Nothing here forces a series; a quick local duel works completely without it.
Competitors are tracked by stable ID rather than side colour (red/blue).
"""
import copy
import re

SIDES = ("red", "blue")
ID_RE = re.compile(r"^[a-z0-9][a-z0-9_.-]{0,47}$")

# Maps whose geometry is symmetric under a 180-degree rotation around (0, 0),
# so swapping sides preserves terrain as well as each commander's left/right.
# Verified against fight/world.gd: ridge, village, hillfort, sunken_road.
SYMMETRIC_MAPS = frozenset(("ridge", "village", "hillfort", "sunken_road"))

ROUND_KINDS = ("blind_draft", "mirror", "adapt")


def clean_competitor_id(raw, fallback="unknown"):
    """Normalize a competitor identifier to a safe, colour-independent slug."""
    if not isinstance(raw, str):
        return fallback
    slug = re.sub(r"[^a-z0-9_.-]+", "-", raw.strip().lower()).strip("-.")[:48]
    return slug if slug and ID_RE.fullmatch(slug) else fallback


def is_symmetric_map(name):
    return isinstance(name, str) and name.strip().lower() in SYMMETRIC_MAPS


def swap_plan_side(plan):
    """Return a deep copy of a plan for the opposite side.

    In Towers (fight/fight.gd, fight/works.gd, fight/command.gd), plan coordinates
    are already commander-local: x < 0 is the commander's left, z > 0 is behind
    the centre line, move.side < 0 is left, and wing names are from the
    commander's own view. Keeping them unchanged preserves left and right when
    assigned to the opposite colour.
    """
    if not isinstance(plan, dict):
        return None
    out = copy.deepcopy(plan)
    out["perspective"] = "commander-local"
    return out


def _plan_summary(plan):
    if not isinstance(plan, dict):
        return {}
    units = plan.get("units") or []
    by_kind = {}
    for u in units:
        if isinstance(u, dict) and u.get("type"):
            by_kind[u["type"]] = by_kind.get(u["type"], 0) + int(u.get("count", 1))
    works = sorted({w.get("type") for w in (plan.get("works") or []) if isinstance(w, dict) and w.get("type")})
    return {
        "commander": str(plan.get("commander") or ""),
        "says": str(plan.get("says") or ""),
        "expects": str(plan.get("expects") or ""),
        "men": sum(by_kind.values()),
        "by_kind": by_kind,
        "works": works,
        "rules_count": len(plan.get("rules") or []),
    }


def mirror_round(first):
    """Build round 2 (diagnostic mirror) from round 1's locked plans and seed."""
    plans = first.get("plans") or {}
    comps = first.get("competitors") or {}
    map_name = first.get("map") or "meadow"
    symmetric = is_symmetric_map(map_name)
    note = (
        "Diagnostic mirror: same locked plans and seed, swapped sides (left and right kept from each commander's view)."
        if symmetric else
        f"Diagnostic mirror on {map_name}: same locked plans and seed, swapped sides (left and right kept from each commander's view; note that this map's terrain/roles are not strictly symmetric)."
    )
    return {
        "round": 2,
        "kind": "mirror",
        "diagnostic": True,
        "map": map_name,
        "size": first.get("size") or "medium",
        "purse": first.get("purse"),
        "seed": first.get("seed"),
        "competitors": {"red": comps.get("blue", "blue"), "blue": comps.get("red", "red")},
        "plans": {
            "red": swap_plan_side(plans.get("blue")),
            "blue": swap_plan_side(plans.get("red")),
        },
        "note": note,
        "symmetric_map": symmetric,
    }


def public_recap(rounds):
    """Deterministic public recap identical for both competitors before adapt.

    Never includes private thoughts, tokens, local paths, or unpublished history.
    """
    items = []
    for r in rounds:
        res = r.get("result") or {}
        comps = r.get("competitors") or {}
        winner_side = res.get("winner")
        winner_id = comps.get(winner_side) if winner_side in SIDES else None
        sides = {}
        for s in SIDES:
            ps = _plan_summary((r.get("plans") or {}).get(s))
            sides[comps.get(s, s)] = {
                "as_side": s,
                "dead": int((res.get("dead") or {}).get(s, 0)),
                "standing": int((res.get("standing") or {}).get(s, 0)),
                **ps,
            }
        items.append({
            "round": r.get("round"),
            "kind": r.get("kind"),
            "diagnostic": bool(r.get("diagnostic")),
            "map": r.get("map"),
            "seed": r.get("seed"),
            "winner_id": winner_id,
            "winner_side": winner_side,
            "how": res.get("how"),
            "seconds": res.get("seconds"),
            "story": list((res.get("story") or [])[:6]),
            "competitors": sides,
        })
    return {
        "schema": "towers-recap/v1",
        "rounds": items,
        "note": "Same public recap for both sides. Redraft privately for the adapt round and state one change in expects.",
    }


class Series:
    """Tracks an optional blind_draft -> mirror (diagnostic) -> adapt rivalry."""

    def __init__(self, competitors, *, map_name="meadow", size="medium", purse=1000, seed=None, study=False):
        if not isinstance(competitors, dict) or not all(s in competitors for s in SIDES):
            raise ValueError("competitors needs both 'red' and 'blue' ids")
        self.base_competitors = {s: clean_competitor_id(competitors[s], s) for s in SIDES}
        self.competitors = dict(self.base_competitors)
        self.map_name = str(map_name)
        self.size = str(size)
        self.purse = purse
        self.seed = seed
        self.study = bool(study)
        self.round_index = 0
        self.kind = "blind_draft"
        self.locked = {}          # side -> plan for current round
        self.rounds = []          # completed rounds
        self.recap = None
        self.mirror_skipped = False
        self.note = "Round 1 (blind draft): both plans stay hidden until both are locked."

    def current_kind(self):
        return self.kind

    def hides_plans(self):
        """True during blind_draft or adapt until both sides have locked."""
        return self.kind in ("blind_draft", "adapt") and not all(self.locked.get(s) for s in SIDES)

    def lock_plan(self, side, plan):
        if side not in SIDES:
            raise ValueError("side must be red or blue")
        if self.kind == "done":
            raise ValueError("series is already finished")
        if self.kind == "mirror":
            raise ValueError("mirror round uses the locked round-1 plans")
        self.locked[side] = copy.deepcopy(plan)

    def record_result(self, result, *, plans=None, seed=None, map_name=None, size=None):
        if self.kind == "done":
            return None
        if self.rounds and self.rounds[-1]["kind"] == self.kind:
            return self.rounds[-1]      # the same ending, told twice
        used_plans = copy.deepcopy(plans if plans is not None else self.locked)
        used_seed = seed if seed is not None else self.seed
        entry = {
            "round": len(self.rounds) + 1,
            "kind": self.kind,
            "diagnostic": self.kind == "mirror",
            "map": map_name or self.map_name,
            "size": size or self.size,
            "purse": self.purse,
            "seed": used_seed,
            "competitors": dict(self.competitors),
            "plans": used_plans,
            "result": {k: result.get(k) for k in ("winner", "how", "seconds", "dead", "standing", "story") if isinstance(result, dict) and k in result},
        }
        self.rounds.append(entry)
        if self.kind == "adapt":        # nothing comes after it
            self.kind = "done"
            self.note = "Series complete."
        return entry

    def next_round(self):
        if self.kind == "blind_draft":
            if not self.rounds:
                raise ValueError("finish round 1 before starting mirror")
            spec = mirror_round(self.rounds[0])
            self.round_index = 1
            self.kind = "mirror"
            self.competitors = dict(spec["competitors"])
            self.locked = spec["plans"]
            self.seed = spec["seed"]
            self.note = spec["note"]
            return spec
        if self.kind == "mirror":
            return self._start_adapt()
        self.kind = "done"
        self.note = "Series complete."
        return {"kind": "done", "summary": self.summary()}

    def skip_mirror(self):
        if self.kind != "blind_draft":
            raise ValueError("skip_mirror only applies after blind_draft")
        if not self.rounds:
            raise ValueError("finish round 1 before advancing to adapt")
        self.mirror_skipped = True
        return self._start_adapt()

    def _start_adapt(self):
        self.round_index = 2
        self.kind = "adapt"
        self.competitors = dict(self.base_competitors)
        self.locked = {}
        self.recap = public_recap(self.rounds)
        self.note = "Round 3 (adapt): both receive the same public recap and redraft privately."
        return {
            "round": 3,
            "kind": "adapt",
            "diagnostic": False,
            "map": self.map_name,
            "size": self.size,
            "purse": self.purse,
            "competitors": dict(self.competitors),
            "recap": self.recap,
            "note": self.note,
        }

    def summary(self):
        """Aggregate wins by stable competitor ID; mirror rounds are kept separate."""
        ids = sorted({cid for cid in self.base_competitors.values()})
        strategic = {cid: 0 for cid in ids}
        diagnostic = {cid: 0 for cid in ids}
        draws = 0
        for r in self.rounds:
            w = (r.get("result") or {}).get("winner")
            wid = r.get("competitors", {}).get(w) if w in SIDES else None
            if wid is None:
                draws += 1
            elif r.get("diagnostic"):
                diagnostic[wid] = diagnostic.get(wid, 0) + 1
            else:
                strategic[wid] = strategic.get(wid, 0) + 1
        return {
            "kind": self.kind,
            "round_number": self.round_index + 1,
            "competitors": dict(self.competitors),
            "locked": {s: bool(self.locked.get(s)) for s in SIDES},
            "hides_plans": self.hides_plans(),
            "mirror_skipped": self.mirror_skipped,
            "strategic_wins": strategic,
            "diagnostic_mirror_wins": diagnostic,
            "draws": draws,
            "rounds_completed": len(self.rounds),
            "note": self.note,
            "study": self.study,
        }

    def to_dict(self):
        return {
            "schema": "towers-series/v1",
            "base_competitors": dict(self.base_competitors),
            "competitors": dict(self.competitors),
            "map": self.map_name,
            "size": self.size,
            "purse": self.purse,
            "seed": self.seed,
            "study": self.study,
            "kind": self.kind,
            "mirror_skipped": self.mirror_skipped,
            "rounds": copy.deepcopy(self.rounds),
            "recap": copy.deepcopy(self.recap),
            "summary": self.summary(),
        }
