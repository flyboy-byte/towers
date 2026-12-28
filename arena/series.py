"""Optional three-round rematch series: blind draft, swap (other side, new plans), adapt (first side, new plans).

Nothing here forces a series; a quick local duel works completely without it.
Competitors are tracked by stable ID rather than side colour (red/blue).
"""
import copy
import re

SIDES = ("red", "blue")
ID_RE = re.compile(r"^[a-z0-9][a-z0-9_.-]{0,47}$")

ROUND_KINDS = ("blind_draft", "swap", "adapt")


def clean_competitor_id(raw, fallback="unknown"):
    """Normalize a competitor identifier to a safe, colour-independent slug."""
    if not isinstance(raw, str):
        return fallback
    slug = re.sub(r"[^a-z0-9_.-]+", "-", raw.strip().lower()).strip("-.")[:48]
    return slug if slug and ID_RE.fullmatch(slug) else fallback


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


def public_recap(rounds):
    """Deterministic public recap identical for both competitors before each new round.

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
        "note": "Same public recap for both sides. Plan privately and state one change in expects.",
    }


class Series:
    """Tracks an optional blind_draft -> swap -> adapt rivalry."""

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
        self.note = "Round 1 (blind draft): both plans stay hidden until both are locked."

    def current_kind(self):
        return self.kind

    def hides_plans(self):
        """True until both sides have locked."""
        return self.kind != "done" and not all(self.locked.get(s) for s in SIDES)

    def lock_plan(self, side, plan):
        if side not in SIDES:
            raise ValueError("side must be red or blue")
        if self.kind == "done":
            raise ValueError("series is already finished")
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
        if self.kind in ("adapt", "done"):
            self.kind = "done"
            self.note = "Series complete."
            return {"kind": "done", "summary": self.summary()}
        if not self.rounds or self.rounds[-1]["kind"] != self.kind:
            raise ValueError("finish this round before starting the next")
        base = self.base_competitors
        if self.kind == "blind_draft":
            self.round_index, self.kind = 1, "swap"
            self.competitors = {"red": base["blue"], "blue": base["red"]}
            self.note = "Round 2 (swap): each takes the other's side and plans afresh from the same public recap."
        else:
            self.round_index, self.kind = 2, "adapt"
            self.competitors = dict(base)
            self.note = "Round 3 (adapt): back to the first sides; both plan afresh from the same public recap."
        self.locked = {}
        self.recap = public_recap(self.rounds)
        return {"round": self.round_index + 1, "kind": self.kind, "map": self.map_name, "size": self.size, "purse": self.purse,
                "competitors": dict(self.competitors), "recap": self.recap, "note": self.note}

    def summary(self):
        """Aggregate wins by stable competitor ID."""
        ids = sorted({cid for cid in self.base_competitors.values()})
        strategic = {cid: 0 for cid in ids}
        draws = 0
        for r in self.rounds:
            w = (r.get("result") or {}).get("winner")
            wid = r.get("competitors", {}).get(w) if w in SIDES else None
            if wid is None:
                draws += 1
            else:
                strategic[wid] = strategic.get(wid, 0) + 1
        return {
            "kind": self.kind,
            "round_number": self.round_index + 1,
            "competitors": dict(self.competitors),
            "locked": {s: bool(self.locked.get(s)) for s in SIDES},
            "hides_plans": self.hides_plans(),
            "strategic_wins": strategic,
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
            "rounds": copy.deepcopy(self.rounds),
            "recap": copy.deepcopy(self.recap),
            "summary": self.summary(),
        }
