"""The war above the battles: lords, places, armies on the march, letters and pacts.

Pure rules, no network and no clock, so any front end can run it. One season goes:
council (everyone writes letters and sends orders at the same time) -> armies march ->
battles are fought one after another, elsewhere -> places change hands -> next season.
"""
import random
import re

KIND_ROOM = {"levy": 0.5, "horse": 1.5, "knight": 2, "lancer": 2, "ballista": 4}
FEW = {"standard": (1, 1), "sergeant": (1, 2), "drummer": (1, 1), "ballista": (1, 2), "firepot": (2, 6)}    # raised at once, most in one place
ARMY_ROOM = 50
SEASONS = 10
LENGTHS = {
    # a short war opens with the realm already divided and the armies raised, so the first march meets somebody
    "short": {"seasons": 5, "win_places": {2: 11, 3: 9, 4: 8}, "min_battle_heads": 20, "lopsided_ratio": 2.1, "max_played": 4, "a_season": 1},
    "long": {"seasons": 10, "win_places": {2: 9, 3: 9, 4: 9}, "min_battle_heads": 0, "lopsided_ratio": 0.0, "max_played": 0, "a_season": 0},
}
DEFAULT_LENGTH = "short"
PACT_SEASONS = 3
MAX_OPEN_PLEDGES = 2
PLEDGE_KINDS = ("take", "hold", "spare")
NAMES = ("spring", "summer", "autumn", "winter")

# Clean explicit format for public pledges inside an open letter ("all").
# Examples:
#   PLEDGE: take High Cross by season 4. Watch me.
#   PLEDGE: hold Stonebarrow until season 6
#   PLEDGE: spare Ashby through season 5
#   PLEDGE: leave Ashby alone until season 5
_PLEDGE_BODY = re.compile(
    r"^\s*(?:I\s+swear\s+to\s+|I\s+pledge\s+to\s+)?(take|hold|spare|leave)\s+(.+?)"
    r"\s+(?:alone\s+)?(?:by|until|through)\s+(?:season\s+)?(\d+)\b",
    re.IGNORECASE,
)

# name: (x, y, kind of ground, what can be raised there)
PLACES = {
    "Harrowgate": (8, 12, "village", ("shield", "sword", "knight", "sergeant", "standard")),
    "Kestrel Ridge": (26, 7, "ridge", ("pike", "axe", "berserker")),
    "Ashby": (14, 31, "meadow", ("horse", "levy", "spearman")),
    "Millford": (33, 25, "ford", ("sword", "crossbow", "drummer")),
    "Crowmere": (9, 52, "village", ("shield", "archer", "knight", "heavy_spear", "standard")),
    "Saltmarsh": (31, 47, "ford", ("javelin", "levy", "netman")),
    "High Cross": (50, 30, "village", ("knight", "halberd", "ballista", "standard")),
    "Elderwood": (49, 9, "wood", ("archer", "javelin", "berserker")),
    "Thornfield": (51, 51, "meadow", ("lancer", "levy", "spearman")),
    "Greywater": (68, 21, "ford", ("sword", "crossbow", "netman")),
    "Stonebarrow": (70, 43, "ridge", ("pike", "axe", "firepot")),
    "Winterhold": (91, 9, "village", ("shield", "halberd", "knight", "heavy_spear", "standard")),
    "Redmoor": (87, 30, "meadow", ("horse", "levy", "drummer")),
    "Eastmere": (92, 52, "village", ("shield", "crossbow", "knight", "sergeant", "standard")),
}
ROADS = [
    ("Harrowgate", "Kestrel Ridge"), ("Harrowgate", "Ashby"), ("Kestrel Ridge", "Millford"),
    ("Kestrel Ridge", "Elderwood"), ("Ashby", "Millford"), ("Ashby", "Crowmere"), ("Crowmere", "Saltmarsh"),
    ("Millford", "High Cross"), ("Millford", "Saltmarsh"), ("Saltmarsh", "Thornfield"), ("Elderwood", "High Cross"),
    ("Elderwood", "Greywater"), ("High Cross", "Thornfield"), ("High Cross", "Greywater"), ("High Cross", "Stonebarrow"),
    ("Thornfield", "Stonebarrow"), ("Greywater", "Winterhold"), ("Greywater", "Redmoor"), ("Stonebarrow", "Redmoor"),
    ("Stonebarrow", "Eastmere"), ("Winterhold", "Redmoor"), ("Redmoor", "Eastmere"),
]
# Each lord's home, then any place they hold besides. Chosen by playing computer lords against each other from
# every likely start: a lord with a side of the map to themselves won nearly nine wars in ten before this.
STARTS = {
    2: (("Harrowgate",), ("Eastmere",)),
    3: (("Harrowgate",), ("Eastmere", "Stonebarrow"), ("High Cross", "Elderwood", "Millford")),
    4: (("Harrowgate",), ("Eastmere", "Stonebarrow"), ("Winterhold", "Redmoor"), ("Crowmere",)),
}
# A short war opens with all the land taken. Chosen like STARTS: computer lords, every mix of styles, no seat favoured.
SHORT_LANDS = {
    2: (("Harrowgate", "Kestrel Ridge", "High Cross", "Elderwood", "Greywater", "Winterhold", "Redmoor"),
        ("Eastmere", "Ashby", "Millford", "Crowmere", "Saltmarsh", "Thornfield", "Stonebarrow")),
    3: (("Harrowgate", "Kestrel Ridge", "Ashby", "Elderwood", "Greywater"), ("Eastmere", "Winterhold", "Redmoor"),
        ("High Cross", "Millford", "Crowmere", "Saltmarsh", "Thornfield", "Stonebarrow")),
    4: (("Harrowgate", "Kestrel Ridge", "Elderwood"), ("Eastmere", "Stonebarrow", "Redmoor"),
        ("Winterhold", "Millford", "High Cross", "Thornfield", "Greywater"), ("Crowmere", "Ashby", "Saltmarsh")),
}
OUTPOST = 6         # men in a place that is not a home, at the start
GARRISON = (14, 10)     # the same in a short war, of the first two kinds raised there
START = {"shield": 8, "sword": 8, "pike": 6, "archer": 7, "horse": 4}

ORDER = {p: i for i, p in enumerate(PLACES)}      # the map's own order, so nothing hangs on whose orders came in first

LINKS = {p: sorted({b if a == p else a for a, b in ROADS if p in (a, b)}) for p in PLACES}


def room(men):
    return sum(n * KIND_ROOM.get(k, 1) for k, n in men.items())


def heads(men):
    return sum(men.values())


def merged(a, b):
    """b joins a; returns (together, those there was no room for)."""
    out, spare = dict(a), {}
    for kind, n in b.items():
        fits = min(n, max(0, int((ARMY_ROOM - room(out)) / KIND_ROOM.get(kind, 1))))
        if fits:
            out[kind] = out.get(kind, 0) + fits
        if n > fits:
            spare[kind] = n - fits
    return out, spare


def _place_name(raw):
    key = raw.strip().lower()
    for p in PLACES:
        if p.lower() == key:
            return p
    return None


def parse_pledge(words):
    """Parse a 'PLEDGE: ...' open letter into (kind, place, by_season), or None if not a pledge."""
    stripped = words.lstrip()
    if not stripped.upper().startswith("PLEDGE:"):
        return None
    body = stripped[7:].strip()
    m = _PLEDGE_BODY.match(body)
    if not m:
        raise ValueError(
            "pledge format: 'PLEDGE: take|hold|spare <place> by|until season <N>' "
            f"(N from 1 to {SEASONS}; places: {', '.join(PLACES)})"
        )
    verb, raw_place, raw_season = m.groups()
    kind = "spare" if verb.lower() == "leave" else verb.lower()
    place = _place_name(raw_place)
    if not place:
        raise ValueError(f"unknown place '{raw_place.strip()}' in pledge; places: {', '.join(PLACES)}")
    by_season = int(raw_season)
    return kind, place, by_season


def _pledge_phrase(kind, place, by_season):
    if kind == "take":
        return f"take {place} by season {by_season}"
    if kind == "hold":
        return f"hold {place} through season {by_season}"
    return f"spare {place} through season {by_season}"


def _clean_spared(spared_map):
    return {cid: {k: n for k, n in men.items() if n > 0} for cid, men in spared_map.items() if any(n > 0 for n in men.values())}


def _merge_spared(dest, src):
    out = {cid: dict(men) for cid, men in dest.items()}
    for cid, men in src.items():
        slot = out.setdefault(cid, {})
        for k, n in men.items():
            if n > 0:
                slot[k] = slot.get(k, 0) + n
    return _clean_spared(out)


def _split_spared(spared_map, take_men):
    """Split spared slices matching take_men; returns (taken, left) deterministically by cohort id."""
    need = dict(take_men)
    taken, left = {}, {}
    for cid in sorted(spared_map):
        men = spared_map[cid]
        t_part, l_part = {}, {}
        for k in sorted(men):
            have = men[k]
            want = min(have, max(0, need.get(k, 0)))
            if want:
                t_part[k] = want
                need[k] -= want
            if have - want > 0:
                l_part[k] = have - want
        if t_part:
            taken[cid] = t_part
        if l_part:
            left[cid] = l_part
    return taken, left


def _cap_spared(spared_map, cap_men):
    """Clamp total spared men per kind to cap_men (keeping oldest cohorts first); returns (kept, dropped)."""
    room_left = dict(cap_men)
    kept, dropped = {}, {}
    for cid in sorted(spared_map):
        men = spared_map[cid]
        k_part, d_part = {}, {}
        for k in sorted(men):
            have = men[k]
            keep = min(have, max(0, room_left.get(k, 0)))
            if keep:
                k_part[k] = keep
                room_left[k] -= keep
            if have - keep > 0:
                d_part[k] = have - keep
        if k_part:
            kept[cid] = k_part
        if d_part:
            dropped[cid] = d_part
    return kept, dropped


class Realm:
    def __init__(self, lords, seed=0, length=DEFAULT_LENGTH):
        if len(lords) not in STARTS:
            raise ValueError(f"{min(STARTS)} to {max(STARTS)} lords")
        if length not in LENGTHS:
            raise ValueError(f"war length must be one of {tuple(LENGTHS)}")
        starts = STARTS[len(lords)]
        self.rng = random.Random(seed)
        self.length = length
        self.max_seasons = LENGTHS[length]["seasons"]
        self.win_places = LENGTHS[length]["win_places"][len(lords)]
        self.big = []                   # this season's fights worth playing, biggest first
        self.played_battles = 0
        self.auto_battles = 0
        self.lords = {name: {"home": starts[i][0], "oaths_broken": 0, "oaths_kept": 0, "out": False,
                             "battles": 0, "wins": 0} for i, name in enumerate(lords)}
        self.place_wounded = {}         # place -> wounded men resting there (heal after 1 season without fighting)
        self._fought_places = set()     # places that fought this season
        self.owner = dict.fromkeys(PLACES)
        self.men = {p: {} for p in PLACES}
        self.season = 1
        self.phase = "council"          # council, war, over
        self.winner = None
        self.draw = []                  # lords who ended exactly level
        self.orders = {}
        self.pacts = {}                 # (a, b) sorted -> last season it holds
        self.offers = set()             # (from, to)
        self.letters = {name: [] for name in self.lords}
        self.chronicle = []
        self.events = []                # linked history of letters, pledges, marches, battles, mercy, outcomes
        self.pledges = []               # public promises naming a place and a season
        self.spared = []                # spared cohorts followed home and remembered by both sides
        self.companies = []             # named veteran companies carrying battle history on the map
        self.last_orders = []           # notable battle orders recorded for the end story
        self.seq_id = 0
        self.pledge_seq = 0
        self.spared_seq = 0
        self.marched = []               # last season's moves, for the map
        self.sent = []                  # every letter, for the audience
        self.contests = {}              # place -> [party]; a party is {lord, men, from, spared?, march_id?}
        self.retreats = []
        self.battle = None
        self._deal()
        self._event("war_start", f"{', '.join(self.lords)} each claim the whole realm.")

    def _deal(self):
        """Who holds what, and with how many men, when the war opens."""
        self.owner = dict.fromkeys(PLACES)
        self.men = {p: {} for p in PLACES}
        self.place_wounded = {}
        self._fought_places = set()
        starts = STARTS[len(self.lords)]
        for name, places in zip(self.lords, starts):
            self.owner[places[0]], self.men[places[0]] = name, dict(START)
        self._raise_men({})
        for name, places in zip(self.lords, starts):
            for p in places[1:]:
                self.owner[p], self.men[p] = name, {PLACES[p][3][0]: OUTPOST}
        if self.length != "short":
            return
        for name, places in zip(self.lords, SHORT_LANDS[len(self.lords)]):
            self.owner.update(dict.fromkeys(places, name))
        for p, name in self.owner.items():
            if p != self.lords[name]["home"]:
                a, b = PLACES[p][3][:2]
                self.men[p] = {a: GARRISON[0], b: GARRISON[1]}

    # ---- reading & linked ledger
    def when(self):
        return f"{NAMES[(self.season - 1) % 4]} of year {(self.season - 1) // 4 + 1}"

    def _event(self, kind, words, actor=None, target=None, place=None, links=(), data=None, public=True):
        self.seq_id += 1
        eid = f"e{self.seq_id}"
        clean_links = []
        for l in links:
            if l and l not in clean_links:
                clean_links.append(l)
        ev = {
            "id": eid, "season": self.season, "kind": kind,
            "actor": actor, "target": target, "place": place,
            "links": clean_links, "words": words, "public": bool(public),
        }
        if data:
            ev["data"] = data
        self.events.append(ev)
        if public:
            row = {"season": self.season, "words": words, "id": eid, "kind": kind}
            if place:
                row["place"] = place
            if clean_links:
                row["links"] = clean_links
            self.chronicle.append(row)
        return eid

    def tell(self, words, kind="note", place=None, links=()):
        return self._event(kind, words, place=place, links=links, public=True)

    def _event_by_id(self, eid):
        for e in self.events:
            if e["id"] == eid:
                return e
        return None

    def _pledge_by_id(self, pid):
        for p in self.pledges:
            if p["id"] == pid:
                return p
        return None

    def _spared_by_id(self, sid):
        for s in self.spared:
            if s["id"] == sid:
                return s
        return None

    def holds(self, lord):
        return [p for p, o in self.owner.items() if o == lord]

    def alive(self):
        return [n for n, d in self.lords.items() if not d["out"]]

    def pact(self, a, b):
        return self.pacts.get(tuple(sorted((a, b))), 0) >= self.season

    def sworn_to(self, lord):
        return next((n for n in self.alive() if n != lord and self.pact(lord, n)), None)

    def active_pledges(self, lord=None, place=None):
        return [p for p in self.pledges if p["status"] == "open"
                and (lord is None or p["lord"] == lord)
                and (place is None or p["place"] == place)]

    def nerve(self, lord):
        """Deterministic morale delta from kept and broken oaths."""
        d = self.lords[lord]
        return round(-0.05 * min(3, d.get("oaths_broken", 0)) + 0.04 * min(2, d.get("oaths_kept", 0)), 3)

    def _spared_summary(self, s):
        loc = s.get("location")
        if s["status"] == "home" and s.get("where"):
            best = max(sorted(s["where"]), key=lambda p: heads(s["where"][p]))
            loc = best
        return {
            "id": s["id"], "name": s["name"], "owner": s["owner"], "spared_by": s["spared_by"],
            "place_from": s["place_from"], "season": s["season"],
            "men_start": heads(s["men_start"]), "men_now": heads(s["men_now"]),
            "location": loc, "where": {p: heads(m) for p, m in sorted(s.get("where", {}).items()) if heads(m) > 0},
            "status": s["status"], "met_benefactor": bool(s.get("met_benefactor")),
            "reciprocal": bool(s.get("reciprocal")),
            "origin_battle": s.get("origin_battle"), "mercy_event": s.get("mercy_event"),
            "history": list(s.get("history", []))[-6:],
        }

    def set_length(self, length):
        """Switch between short and long war during the opening council."""
        if length not in LENGTHS:
            raise ValueError(f"war length must be one of {tuple(LENGTHS)}")
        if self.season > 1 or self.phase != "council":
            raise ValueError("war length can only be changed during the season 1 council")
        cfg = LENGTHS[length]
        if any(p["by_season"] > cfg["seasons"] for p in self.active_pledges()):
            raise ValueError(f"an open pledge extends past season {cfg['seasons']}")
        self.length = length
        self.max_seasons = cfg["seasons"]
        self.win_places = cfg["win_places"][len(self.lords)]
        self.orders = {}            # written for the other map
        self._deal()

    def _letter_for_cohort(self, cohort):
        """Return the letter linked to a spared cohort (saved snapshot or best match from sent)."""
        saved = cohort.get("letter")
        if isinstance(saved, dict) and saved.get("words"):
            return dict(saved)
        a, b = cohort.get("owner"), cohort.get("spared_by")
        season = cohort.get("season", self.season)
        place = str(cohort.get("place_from", "")).lower()
        matches = [
            x for x in self.sent
            if x.get("season", 0) <= season
            and (
                {x.get("from"), x.get("to")} == {a, b}
                or (x.get("to") == "all" and x.get("from") in (a, b))
            )
        ]
        if not matches:
            return None
        matches.sort(key=lambda x: (
            1 if place and place in str(x.get("words", "")).lower() else 0,
            1 if x.get("to") != "all" else 0,
            x.get("season", 0),
        ))
        best = matches[-1]
        return {
            "from": best["from"],
            "to": best["to"],
            "season": best["season"],
            "words": best["words"],
            "open": best.get("to") == "all",
            "event_id": best.get("event_id"),
        }

    def rematches_for_battle(self, battle):
        """List spared cohorts facing their benefactor in this battle, with the letter that was sent."""
        if not battle:
            return []
        out = []
        red, blue = battle["red"], battle["blue"]
        for side, other in ((red, blue), (blue, red)):
            for cid in sorted(side.get("spared", {})):
                n = heads(side["spared"][cid])
                if n <= 0:
                    continue
                s = self._spared_by_id(cid)
                if not s or s.get("spared_by") != other["lord"]:
                    continue
                out.append({
                    "spared_id": s["id"],
                    "name": s["name"],
                    "owner": s["owner"],
                    "spared_by": s["spared_by"],
                    "place_from": s["place_from"],
                    "season_spared": s["season"],
                    "men": n,
                    "place": battle["place"],
                    "letter": self._letter_for_cohort(s),
                })
        return out

    def should_play(self, battle=None):
        """True if this battle should be played out on the 3D field; False if settled in a line of text.
        One is kept for the last season, so a war never ends on a line of text for want of battles."""
        b = self.battle if battle is None else battle
        if not b:
            return False
        if self.length == "long":
            return True
        last = self.season >= self.max_seasons
        return self.played_battles < LENGTHS[self.length]["max_played"] - (0 if last else 1) and b["place"] in self.big and self._even(b["red"], b["blue"])

    def _even(self, one, other):
        """Big enough and close enough that it could go either way."""
        cfg = LENGTHS[self.length]
        hi, lo = max(heads(one["men"]), heads(other["men"])), min(heads(one["men"]), heads(other["men"]))
        return hi >= cfg["min_battle_heads"] and lo > 0 and hi < lo * cfg["lopsided_ratio"]

    def _pick_big(self):
        """The fights worth playing this season: a lord's own seat first, then the most men on the smaller side."""
        homes = {d["home"] for d in self.lords.values()}
        worth = [(place in homes, min(heads(f[0]["men"]), heads(f[1]["men"])), place) for place, f in self.contests.items()
                 if len(f) > 1 and self._even(f[0], f[1]) and not self.pact(f[0]["lord"], f[1]["lord"])]
        self.big = [place for *_, place in sorted(worth, reverse=True)[:LENGTHS[self.length]["a_season"]]]

    def resolve_battle(self):
        """Settle the current battle deterministically in one line, respecting quarter and spared men."""
        b = self.battle
        if not b:
            raise ValueError("no battle to resolve")
        red, blue = b["red"], b["blue"]
        place = b["place"]
        holder = self.owner.get(place)

        def strength(side_party):
            lord = side_party["lord"]
            g_mult = 1.10 if holder == lord else 1.0
            n_mult = 1.0 + self.nerve(lord)
            return room(side_party["men"]) * g_mult * n_mult

        sr, sb = strength(red), strength(blue)
        if sr > sb:
            winner, victor, loser = "red", red, blue
            ratio = sr / max(sb, 0.01)
        elif sb > sr:
            winner, victor, loser = "blue", blue, red
            ratio = sb / max(sr, 0.01)
        elif holder == red["lord"]:
            winner, victor, loser = "red", red, blue
            ratio = 1.0
        elif holder == blue["lord"]:
            winner, victor, loser = "blue", blue, red
            ratio = 1.0
        else:
            winner, victor, loser = None, None, blue
            ratio = 1.0

        def trim(men_map, frac, keep_one=False):
            out = {}
            for k in sorted(men_map):
                n = men_map[k]
                surv = max(0, n - round(n * frac))
                if surv > 0:
                    out[k] = surv
            if keep_one and not out and men_map:
                k0 = max(sorted(men_map), key=lambda k: men_map[k])
                out[k0] = 1
            return out

        if winner is None:
            left = {"red": trim(red["men"], 0.15, keep_one=True), "blue": trim(blue["men"], 0.15, keep_one=True)}
            how = "truce"
        else:
            v_key = winner
            l_key = "blue" if winner == "red" else "red"
            loser_loss = min(0.75, max(0.25, 0.30 * ratio))
            winner_loss = min(0.45, max(0.05, 0.25 / max(ratio, 1.0)))
            v_left = trim(victor["men"], winner_loss, keep_one=True)
            l_left = trim(loser["men"], loser_loss, keep_one=False)
            left = {v_key: v_left, l_key: l_left}
            reciprocal = any(x["owner"] == victor["lord"] and x["spared_by"] == loser["lord"] for x in self.spared)
            oathbreaker = self.lords[victor["lord"]].get("oaths_broken", 0) > 0
            if not l_left:
                how = "surrender"
            elif reciprocal or (ratio >= 1.5 and not oathbreaker):
                how = "quarter"
            elif ratio >= 3.0 and oathbreaker:
                how = "surrender"
            else:
                how = "field"

        before_r, before_b = heads(red["men"]), heads(blue["men"])
        victor_name = victor["lord"] if victor else None
        loser_name = loser["lord"]
        self.fought(winner, how, left, auto=True, auto_counts=(before_r, before_b))
        return {"place": place, "winner": victor_name, "loser": loser_name, "how": how,
                "before": {"red": before_r, "blue": before_b},
                "after": {"red": heads(left["red"]), "blue": heads(left["blue"])}}

    def view(self, lord):
        """What one lord knows: everything of their own, rough numbers next door, owners everywhere, public pledges & mercy."""
        near = set(self.holds(lord))
        near |= {q for p in near for q in LINKS[p]}
        places = {}
        for p, (_, _, ground, kinds) in PLACES.items():
            row = {"lord": self.owner[p], "ground": ground, "roads_to": LINKS[p], "raises": list(kinds)}
            if self.owner[p] == lord:
                row["men"] = self.men[p]
                row["room_left"] = ARMY_ROOM - room(self.men[p])
                if self.place_wounded.get(p):
                    row["wounded"] = min(heads(self.men[p]), self.place_wounded[p])
            elif p in near and self.owner[p]:
                row["men_about"] = int(round(heads(self.men[p]) / 10.0) * 10)
            places[p] = row
        pub_events = [e for e in self.events if e.get("public", True)][-16:]
        out = {
            "season": self.season, "last_season": self.max_seasons, "length": self.length,
            "win_places": self.win_places, "when": self.when(), "you": lord,
            "places": places,
            "lords": {n: {"places": len(self.holds(n)), "oaths_broken": d["oaths_broken"], "oaths_kept": d.get("oaths_kept", 0),
                          "out": d["out"], "sworn_to": self.sworn_to(n)} for n, d in self.lords.items()},
            "pact_offers_to_you": sorted(a for a, b in self.offers if b == lord),
            "pledges": [{k: p[k] for k in ("id", "lord", "kind", "place", "created_season", "by_season", "status", "resolved_season", "letter_id", "event_id", "outcome_event")}
                        for p in self.pledges if p["status"] == "open" or p.get("resolved_season", 0) >= self.season - 1],
            "spared_men": [self._spared_summary(s) for s in self.spared if s["owner"] == lord],
            "mercy_remembered": [self._spared_summary(s) for s in self.spared if s["spared_by"] == lord],
            "letters": self.letters[lord][-12:],
            "chronicle": [c["words"] for c in self.chronicle[-12:]],
            "history": [{k: e[k] for k in ("id", "season", "kind", "place", "links", "words") if k in e} for e in pub_events],
        }
        if self.phase == "over":
            out["story"] = self.story()
        return out

    def stakes_for_battle(self, battle=None):
        """Plain lines saying why this battle matters: what falls, win threat, and pledges at stake."""
        b = self.battle if battle is None else battle
        if not b:
            return []
        place = b["place"]
        red, blue = b["red"]["lord"], b["blue"]["lord"]
        lines = []
        if place not in PLACES:
            lines.append("Road clash: the winner keeps the field; the loser falls back.")
        else:
            holder = self.owner.get(place)
            if holder in (red, blue):
                foe = blue if holder == red else red
                if len(self.holds(holder)) <= 1:
                    lines.append(f"{holder}'s last place: they are out of the war if {place} falls.")
                else:
                    lines.append(f"{place} falls to {foe} if {holder} loses.")
                if len(self.holds(foe)) + 1 >= self.win_places:
                    lines.append(f"{foe} wins the realm ({self.win_places} places) by taking {place}.")
            else:
                lines.append(f"Empty {place}: the winner claims it.")
                for l in (red, blue):
                    if len(self.holds(l)) + 1 >= self.win_places:
                        lines.append(f"{l} wins the realm ({self.win_places} places) by claiming {place}.")
        for p in self.active_pledges(place=place):
            if p["kind"] == "hold":
                lines.append(f"{p['lord']}'s pledge to hold {place} (to S{p['by_season']}) breaks if lost.")
            elif p["kind"] == "take":
                lines.append(f"{p['lord']}'s pledge to take {place} (by S{p['by_season']}) is on the line.")
        for rm in self.rematches_for_battle(b):
            lines.append(f"{rm['men']} spared men ({rm['name']}) face {rm['spared_by']} again.")
        return lines

    def public(self):
        """Everything, for the people watching. Never sent to a lord."""
        b = self.battle
        out = {
            "season": self.season, "seasons": self.max_seasons, "length": self.length,
            "win_places": self.win_places, "played_battles": self.played_battles, "auto_battles": self.auto_battles,
            "when": self.when(), "phase": self.phase, "winner": self.winner, "draw": self.draw,
            "places": {p: {"x": x, "y": y, "ground": g, "lord": self.owner[p], "men": self.men[p]} for p, (x, y, g, _) in PLACES.items()},
            "roads": ROADS,
            "lords": {n: {"places": len(self.holds(n)), "men": sum(heads(self.men[p]) for p in self.holds(n)),
                          "oaths_broken": d["oaths_broken"], "oaths_kept": d.get("oaths_kept", 0),
                          "battles": d.get("battles", 0), "wins": d.get("wins", 0),
                          "out": d["out"], "ready": n in self.orders} for n, d in self.lords.items()},
            "pacts": [[*pair, until] for pair, until in self.pacts.items() if until >= self.season],
            "pledges": [dict(p) for p in self.pledges],
            "spared": [self._spared_summary(s) for s in self.spared],
            "companies": [
                {"id": c["id"], "name": c["name"], "owner": c["owner"], "kind": c["kind"],
                 "location": c["location"], "wins": c["wins"], "men_now": c["men_now"],
                 "history": list(c.get("history", []))[-4:]}
                for c in self.companies
            ],
            "chronicle": self.chronicle[-30:],
            "events": self.events[-40:],
            "letters": self.sent[-20:], "marched": self.marched,
            "battle": b and {"place": b["place"], "ground": b["ground"],
                             "stakes": self.stakes_for_battle(b),
                             **{s: {"lord": b[s]["lord"], "men": heads(b[s]["men"])} for s in ("red", "blue")}},
        }
        if self.phase == "over":
            out["story"] = self.story()
        return out

    # ---- council
    def pledge(self, lord, kind, place, by_season, letter_id=None, words=None):
        """Make a public pledge naming a place and a season. Everyone sees it kept or broken."""
        self._may_speak(lord)
        if kind not in PLEDGE_KINDS:
            raise ValueError(f"pledge kind must be one of {PLEDGE_KINDS}")
        if place not in PLACES:
            raise ValueError(f"unknown place {place}")
        if isinstance(by_season, bool) or not isinstance(by_season, int) or by_season < self.season or by_season > self.max_seasons:
            raise ValueError(f"pledge season must be from {self.season} to {self.max_seasons}")
        mine_open = self.active_pledges(lord=lord)
        if len(mine_open) >= MAX_OPEN_PLEDGES:
            raise ValueError(f"you already have {MAX_OPEN_PLEDGES} open pledges; keep or finish one first")
        if any(p["place"] == place for p in mine_open):
            raise ValueError(f"you already have an open pledge about {place}")
        if kind == "hold" and self.owner[place] != lord:
            raise ValueError(f"you cannot swear to hold {place}; you do not hold it")
        if kind in ("take", "spare") and self.owner[place] == lord:
            raise ValueError(f"you already hold {place}; swear to hold it instead")
        self.pledge_seq += 1
        pid = f"p{self.pledge_seq}"
        phrase = _pledge_phrase(kind, place, by_season)
        ev_words = f"{lord} swears publicly to {phrase}."
        eid = self._event(
            "pledge", ev_words, actor=lord, place=place,
            links=[letter_id] if letter_id else (),
            data={"pledge_id": pid, "kind": kind, "by_season": by_season, "letter_id": letter_id},
        )
        rec = {
            "id": pid, "lord": lord, "kind": kind, "place": place,
            "created_season": self.season, "by_season": by_season,
            "status": "open", "resolved_season": None,
            "letter_id": letter_id, "event_id": eid, "outcome_event": None,
            "words": words or ev_words,
        }
        self.pledges.append(rec)
        return rec

    def letter(self, lord, to, words):
        self._may_speak(lord)
        if to != "all" and (to not in self.lords or to == lord):
            raise ValueError(f"write to one of {[n for n in self.alive() if n != lord]} or all")
        parsed = parse_pledge(words) if to == "all" else None
        if parsed is not None:
            # Validate pledge before recording the letter so invalid pledges leave no stray message.
            kind, place, by_season = parsed
            mine_open = self.active_pledges(lord=lord)
            if len(mine_open) >= MAX_OPEN_PLEDGES:
                raise ValueError(f"you already have {MAX_OPEN_PLEDGES} open pledges; keep or finish one first")
            if any(p["place"] == place for p in mine_open):
                raise ValueError(f"you already have an open pledge about {place}")
            if isinstance(by_season, bool) or by_season < self.season or by_season > self.max_seasons:
                raise ValueError(f"pledge season must be from {self.season} to {self.max_seasons}")
            if kind == "hold" and self.owner[place] != lord:
                raise ValueError(f"you cannot swear to hold {place}; you do not hold it")
            if kind in ("take", "spare") and self.owner[place] == lord:
                raise ValueError(f"you already hold {place}; swear to hold it instead")
        is_open = to == "all"
        l_place = parsed[1] if parsed is not None else None
        eid = self._event(
            "letter",
            f"{lord} proclaims: “{words}”" if is_open else f"{lord} writes privately to {to}.",
            actor=lord, target=None if is_open else to, place=l_place,
            data={"open": is_open},
            public=is_open,
        )
        for name in self.lords:
            if name != lord and to in ("all", name):
                self.letters[name].append({"from": lord, "season": self.season, "words": words, "open": is_open, "event_id": eid})
        self.sent = [*self.sent, {"from": lord, "to": to, "season": self.season, "words": words, "event_id": eid}][-40:]
        if parsed is not None:
            kind, place, by_season = parsed
            self.pledge(lord, kind, place, by_season, letter_id=eid, words=words)

    def offer(self, lord, to):
        """Both must offer; then neither may march on the other without breaking their word.

        A lord is sworn to one other at most, so every alliance leaves somebody out.
        """
        self._may_speak(lord)
        if to not in self.alive() or to == lord:
            raise ValueError("no such lord")
        if self.pact(lord, to):
            raise ValueError("you already have a pact")
        if len(self.alive()) < 3:
            raise ValueError("only two of you are left; there can be no peace")
        for who in (lord, to):
            friend = self.sworn_to(who)
            if friend:
                raise ValueError(f"{who} is sworn to {friend}; nobody can be sworn to two")
        if (to, lord) in self.offers:
            self.offers.discard((to, lord))
            self.pacts[tuple(sorted((lord, to)))] = self.season + PACT_SEASONS - 1
            links = [e["id"] for e in self.events[-12:] if e["kind"] == "letter" and {e.get("actor"), e.get("target")} <= {lord, to, None}]
            self._event("pact", f"{lord} and {to} swear peace for {PACT_SEASONS} seasons.",
                        actor=lord, target=to, links=links[-2:])
            return True
        self.offers.add((lord, to))
        return False

    def _may_speak(self, lord):
        if self.lords[lord]["out"]:
            raise ValueError("you have no land left")
        if self.phase != "council":
            raise ValueError("wait for the next council")

    def submit(self, lord, moves, muster):
        self._may_speak(lord)
        left = {p: dict(self.men[p]) for p in self.holds(lord)}
        clean = []
        if not isinstance(moves, list) or len(moves) > 20:
            raise ValueError("moves is a list")
        for m in moves:
            if not isinstance(m, dict) or set(m) - {"from", "to", "men"}:
                raise ValueError("a move has only from, to, men")
            a, b = m.get("from"), m.get("to")
            if not isinstance(a, str) or a not in left:
                raise ValueError(f"you do not hold {a}")
            if b not in LINKS[a]:
                raise ValueError(f"no road from {a} to {b}; roads go to {LINKS[a]}")
            men = {k: n for k, n in left[a].items() if n}
            if "men" in m:
                men = m["men"]
                if not isinstance(men, dict) or not men:
                    raise ValueError("men is {type: count}; leave men out altogether to send everyone")
            for kind, n in men.items():
                if isinstance(n, bool) or not isinstance(n, int) or n < 1 or n > left[a].get(kind, 0):
                    raise ValueError(f"send 1 to {left[a].get(kind, 0)} {kind} from {a}, or leave {kind} out")
            if not men:
                raise ValueError(f"nobody left in {a} to send")
            for kind, n in men.items():
                left[a][kind] -= n
            clean.append({"lord": lord, "from": a, "to": b, "men": men})
        if not isinstance(muster, dict):
            raise ValueError("muster is {place: type}")
        for p, kind in muster.items():
            if self.owner.get(p) != lord or kind not in PLACES[p][3]:
                raise ValueError(f"cannot raise {kind} at {p}")
        changed = lord in self.orders
        self.orders[lord] = {"moves": clean, "muster": dict(muster)}
        return changed

    def ready(self):
        return all(n in self.orders for n in self.alive())

    # ---- spared cohorts helpers
    def _spared_at(self, place):
        out = {}
        for s in self.spared:
            part = s.get("where", {}).get(place)
            if part:
                out[s["id"]] = dict(part)
        return _clean_spared(out)

    def _take_spared_from(self, place, men):
        here = self._spared_at(place)
        if not here:
            return {}
        taken, _ = _split_spared(here, men)
        for cid, part in taken.items():
            s = self._spared_by_id(cid)
            if not s:
                continue
            slot = s["where"].get(place, {})
            for k, n in part.items():
                slot[k] = slot.get(k, 0) - n
            slot = {k: n for k, n in slot.items() if n > 0}
            if slot:
                s["where"][place] = slot
            else:
                s["where"].pop(place, None)
            if s["status"] == "home":
                s["status"] = "marching"
        return taken

    def _put_spared_at(self, place, spared_map, season_note=None, link=None):
        for cid in sorted(spared_map):
            part = spared_map[cid]
            s = self._spared_by_id(cid)
            if not s or not part:
                continue
            slot = s["where"].setdefault(place, {})
            for k, n in part.items():
                if n > 0:
                    slot[k] = slot.get(k, 0) + n
            s["status"] = "home"
            s["location"] = place
            if season_note:
                ev_id = self._event(
                    "retreat", season_note.format(n=heads(part), name=s["name"], owner=s["owner"], place=place),
                    actor=s["owner"], target=s["spared_by"], place=place,
                    links=[l for l in (link, s.get("mercy_event")) if l],
                    data={"spared_id": cid, "men": heads(part)},
                )
                s["history"].append({"season": self.season, "event": ev_id, "words": f"{heads(part)} reached {place}."})

    def _recalc_spared(self, cid, party_spared_map=None):
        """Recompute cohort's men_now across places (and any in-flight party slices)."""
        s = self._spared_by_id(cid)
        if not s:
            return
        total = {}
        for part in s.get("where", {}).values():
            for k, n in part.items():
                total[k] = total.get(k, 0) + n
        if party_spared_map:
            for k, n in party_spared_map.get(cid, {}).items():
                total[k] = total.get(k, 0) + n
        s["men_now"] = {k: n for k, n in total.items() if n > 0}

    # ---- the march
    def march(self):
        """End the council: everyone moves at once."""
        self.phase = "war"
        self._fought_places = set()
        self.muster_next = {p: k for o in self.orders.values() for p, k in o["muster"].items()}
        moves = sorted((m for o in self.orders.values() for m in o["moves"]), key=lambda m: (ORDER[m["from"]], ORDER[m["to"]]))
        self.orders = {}
        self.marched = [{"lord": m["lord"], "from": m["from"], "to": m["to"], "men": heads(m["men"])} for m in moves]
        broken_pacts = {}
        march_ids = []
        moved_spared = []
        moved_wounded = []
        for m in moves:
            here = self.men[m["from"]]
            before_h = heads(here)
            move_h = heads(m["men"])
            w_here = self.place_wounded.get(m["from"], 0)
            w_take = min(move_h, round(w_here * move_h / before_h)) if before_h > 0 and w_here > 0 else 0
            if w_take > 0:
                left_w = max(0, w_here - w_take)
                if left_w:
                    self.place_wounded[m["from"]] = left_w
                else:
                    self.place_wounded.pop(m["from"], None)
            spared_part = self._take_spared_from(m["from"], m["men"])
            for kind, n in m["men"].items():
                here[kind] -= n
            self.men[m["from"]] = {k: n for k, n in here.items() if n}
            moved_wounded.append(w_take)
            # link march to any open pledge targeting/holding this place or spared cohort
            links = [p["event_id"] for p in self.active_pledges(lord=m["lord"]) if p["place"] in (m["from"], m["to"])]
            for cid in sorted(spared_part):
                s = self._spared_by_id(cid)
                if s and s.get("mercy_event"):
                    links.append(s["mercy_event"])
            mid = self._event(
                "march",
                f"{m['lord']} marches {heads(m['men'])} men from {m['from']} to {m['to']}.",
                actor=m["lord"], target=self.owner[m["to"]] if self.owner[m["to"]] != m["lord"] else None,
                place=m["to"], links=links,
                data={"from": m["from"], "to": m["to"], "men": heads(m["men"]),
                      **({"spared": sorted(spared_part)} if spared_part else {})},
                public=False,
            )
            march_ids.append(mid)
            moved_spared.append(spared_part)
            other = self.owner[m["to"]]
            if other and other != m["lord"] and self.pact(m["lord"], other):
                broken_pacts.setdefault((m["lord"], other), (m["to"], mid))
            # Check spare pledges immediately: marching on a spared place breaks the vow!
            for p in self.active_pledges(lord=m["lord"], place=m["to"]):
                if p["kind"] == "spare":
                    self._finish_pledge(p, "broken", f"{m['lord']} breaks their oath and marches on {m['to']}!", links=[p["event_id"], p["letter_id"], mid])
        # both may break a pact in the same season, and then both have
        for (lord, other), (place, mid) in broken_pacts.items():
            self.pacts.pop(tuple(sorted((lord, other))), None)
            self.lords[lord]["oaths_broken"] += 1
            self._event("oath_break", f"{lord} breaks their oath and marches on {other} at {place}!",
                        actor=lord, target=other, place=place, links=[mid])
        self.contests = {}
        arrivals = {}
        for m, mid, sp, mw in zip(moves, march_ids, moved_spared, moved_wounded):
            party = arrivals.setdefault((m["to"], m["lord"]), {"lord": m["lord"], "men": {}, "from": m["from"], "spared": {}, "march_ids": [], "wounded": 0})
            party["men"], spare = merged(party["men"], m["men"])
            party["wounded"] = min(heads(party["men"]), party.get("wounded", 0) + mw)
            party["spared"], drop_sp = _cap_spared(_merge_spared(party["spared"], sp), party["men"])
            party["march_ids"].append(mid)
            if spare:
                self.retreats.append({"lord": m["lord"], "men": spare, "from": m["from"], "spared": drop_sp, "links": [mid], "wounded": 0})
        # two armies on the same road meet on it
        for (to, lord), party in list(arrivals.items()):
            for m in moves:
                if m["lord"] != lord and m["from"] == to and m["to"] == party["from"] and (m["to"], m["lord"]) in arrivals \
                        and (to, lord) in arrivals and not self.pact(lord, m["lord"]):
                    foe = arrivals.pop((m["to"], m["lord"]))
                    arrivals.pop((to, lord))
                    self.contests[f"the road from {party['from']} to {to}"] = sorted((foe, party), key=self._weight)
        for (to, lord), party in arrivals.items():
            field = self.contests.setdefault(to, self._garrison(to))
            if self.owner[to] == lord and field and field[0]["lord"] == lord:
                field[0]["men"], spare = merged(field[0]["men"], party["men"])
                field[0]["wounded"] = min(heads(field[0]["men"]), field[0].get("wounded", 0) + party.get("wounded", 0))
                field[0]["spared"], drop_sp = _cap_spared(_merge_spared(field[0].get("spared", {}), party["spared"]), field[0]["men"])
                field[0]["march_ids"] = [*field[0].get("march_ids", []), *party.get("march_ids", [])]
                if spare:
                    self.retreats.append({"lord": lord, "men": spare, "from": party["from"], "spared": drop_sp, "links": party.get("march_ids", [])})
            elif self.owner[to] == lord:
                field.insert(0, party)
            else:
                field.append(party)
        # whoever holds the place meets the biggest army first; on open ground the two biggest meet first
        for place, field in self.contests.items():
            field.sort(key=lambda p: (self.owner.get(place) != p["lord"], *self._weight(p)))
        self._pick_big()
        return self.next_battle()

    def _weight(self, party):
        """Biggest first; between equals the first turn passes to the next lord every season."""
        turn = (list(self.lords).index(party["lord"]) + self.season) % len(self.lords)
        return -heads(party["men"]), turn

    def _garrison(self, place):
        if not self.men[place]:
            return []
        sp = self._take_spared_from(place, self.men[place])
        w = min(heads(self.men[place]), self.place_wounded.pop(place, 0))
        return [{"lord": self.owner[place], "men": self.men[place], "from": place, "spared": sp, "march_ids": [], "wounded": w}]

    def next_battle(self):
        """The next battle to fight as {place, ground, red, blue}, or None when the season is settled."""
        for place, field in self.contests.items():
            field[:] = [p for p in field if p["men"]]       # an army wiped out in the last fight meets nobody
            while len(field) > 1:
                holder, comer = field[0], field[1]
                if self.pact(holder["lord"], comer["lord"]):
                    # sworn friends who both came: the later one turns back
                    self.retreats.append(field.pop(1))
                    continue
                self.battle = {"place": place, "ground": PLACES[place][2] if place in PLACES else "meadow",
                               "red": holder, "blue": comer, "season": self.season}
                return self.battle
        self.battle = None
        self._settle()
        return None

    def _note_company(self, lord, place, men, foe_lord, auto=False):
        """Name a surviving veteran company after a victory and record its history."""
        if not men:
            return
        top_kind = max(sorted(men), key=lambda k: men[k])
        cid = f"c:{lord}:{place}"
        existing = next((c for c in self.companies if c["id"] == cid), None)
        line = f"S{self.season}: {'won skirmish' if auto else 'held the field'} vs {foe_lord} at {place} ({heads(men)} left)."
        if existing:
            existing["wins"] += 1
            existing["location"] = place
            existing["men_now"] = heads(men)
            existing["kind"] = top_kind
            existing["history"] = [*existing.get("history", []), line][-4:]
            return
        if len(self.companies) >= 12:
            return
        cname = f"{place} {top_kind.replace('_', ' ').title()}"
        self.companies.append({
            "id": cid, "name": cname, "owner": lord, "kind": top_kind,
            "location": place, "wins": 1, "men_now": heads(men), "history": [line],
        })

    def fought(self, winner, how, left, order=None, auto=False, auto_counts=None, wounded=None):
        """winner is "red", "blue" or None; left is {"red": {type: count}, "blue": {...}} still alive.

        order is an optional dict describing one notable battle order from the fight.
        auto is True when a small or lopsided fight settled without loading the 3D field.
        """
        b = self.battle
        if not b:
            raise ValueError("no battle to report")
        if auto:
            self.auto_battles += 1
        else:
            self.played_battles += 1
        field = self.contests[b["place"]]
        for side in ("red", "blue"):
            before = b[side]["men"]
            b[side]["men"] = {k: min(n, int(left[side].get(k, 0))) for k, n in before.items() if left[side].get(k, 0) > 0}
        red, blue = b["red"], b["blue"]
        if b["place"] in PLACES:
            self._fought_places.add(b["place"])
        for side_key, party in (("red", red), ("blue", blue)):
            ld = self.lords[party["lord"]]
            ld["battles"] = ld.get("battles", 0) + 1
            if wounded and side_key in wounded:
                party["wounded"] = min(heads(party["men"]), max(0, int(wounded[side_key])))
            else:
                party["wounded"] = min(heads(party["men"]), party.get("wounded", 0))
        # Collect causal links: marches, pledges about this place, spared cohorts present
        links = [*red.get("march_ids", []), *blue.get("march_ids", [])]
        for p in self.active_pledges(place=b["place"]):
            links.append(p["event_id"])
            if p.get("letter_id"):
                links.append(p["letter_id"])
        rematched = []
        for side, other in ((red, blue), (blue, red)):
            for cid in sorted(side.get("spared", {})):
                s = self._spared_by_id(cid)
                if not s:
                    continue
                if s.get("mercy_event"):
                    links.append(s["mercy_event"])
                if s.get("spared_by") == other["lord"] and heads(side["spared"][cid]) > 0:
                    rematched.append((s, other["lord"]))
        ends = {"field": "drives {l} from the field", "surrender": "takes the surrender of {l}", "quarter": "lets {l} walk away"}
        if winner is None:
            held = self.owner.get(b["place"]) == red["lord"]
            words = f"{red['lord']} and {blue['lord']} part without a victor at {b['place']}" + (f"; {red['lord']} still holds it." if held else ".")
            loser = blue
            victor = None
        else:
            loser = blue if winner == "red" else red
            victor = b[winner]
            self.lords[victor["lord"]]["wins"] = self.lords[victor["lord"]].get("wins", 0) + 1
            if not auto:
                self._note_company(victor["lord"], b["place"], victor["men"], loser["lord"], auto=False)
            if auto and auto_counts:
                vc = auto_counts[0] if winner == "red" else auto_counts[1]
                lc = auto_counts[1] if winner == "red" else auto_counts[0]
                if how == "quarter":
                    words = f"Skirmish at {b['place']}: {victor['lord']} ({vc}) defeats {loser['lord']} ({lc}) and grants quarter to {heads(loser['men'])}."
                elif how == "surrender":
                    words = f"Skirmish at {b['place']}: {loser['lord']} ({lc}) lays down arms to {victor['lord']} ({vc})."
                else:
                    words = f"Skirmish at {b['place']}: {victor['lord']} ({vc}) drives off {loser['lord']} ({lc})."
            else:
                words = f"At {b['place']}, {victor['lord']} {ends.get(how, 'beats {l}').format(l=loser['lord'])}."
        b_data = {
            "winner": victor["lord"] if victor else None, "loser": loser["lord"],
            "how": how, "left": {"red": heads(red["men"]), "blue": heads(blue["men"])},
            **({"auto": True} if auto else {}),
        }
        if order:
            b_data["order"] = order
        beid = self._event(
            "battle", words, actor=victor["lord"] if victor else red["lord"],
            target=loser["lord"] if victor else blue["lord"], place=b["place"],
            links=links, data=b_data,
        )
        if order:
            oeid = self._event(
                "order",
                self._format_order(order, b["place"]),
                actor=order.get("lord"), place=b["place"], links=[beid],
                data=order, public=True,
            )
            self.last_orders.append({**order, "event_id": oeid, "battle_event": beid,
                                     "place": b["place"], "season": self.season,
                                     "won": bool(victor and order.get("lord") == victor["lord"]),
                                     "outcome": words})
        # Record spared cohorts meeting their benefactor again in battle
        for s, foe_lord in rematched:
            s["met_benefactor"] = True
            ltr = self._letter_for_cohort(s)
            m_links = [beid, s.get("mercy_event"), ltr.get("event_id") if ltr else None]
            m_words = f"{s['name']} face {foe_lord} again at {b['place']} — the mercy of season {s['season']} remembered."
            if ltr and ltr.get("words"):
                m_words += f" ({ltr['from']} had written: “{ltr['words']}”)"
            ev_id = self._event(
                "mercy",
                m_words,
                actor=s["owner"], target=foe_lord, place=b["place"],
                links=m_links, data={"spared_id": s["id"], "rematch": True, "has_letter": bool(ltr)},
            )
            s["history"].append({"season": self.season, "event": ev_id, "words": f"Faced {foe_lord} again at {b['place']}."})
        # Clamp spared cohorts inside each side to surviving men
        for side in (red, blue):
            if side.get("spared"):
                kept, dropped = _cap_spared(side["spared"], side["men"])
                side["spared"] = kept
                for cid in sorted(set(kept) | set(dropped)):
                    s = self._spared_by_id(cid)
                    if not s:
                        continue
                    self._recalc_spared(cid, kept)
                    if cid in dropped and cid not in kept and not s["men_now"]:
                        s["status"] = "lost"
                        s["location"] = f"fell at {b['place']}"
                        s["history"].append({"season": self.season, "event": beid, "words": f"Fell at {b['place']}."})
        if winner is None:
            if not (self.owner.get(b["place"]) == red["lord"]):
                field.remove(red)
                red["links"] = [beid]
                self.retreats.append(red)
        field.remove(loser)
        loser["links"] = [beid]
        if how == "surrender" and victor:
            for cid in sorted(loser.get("spared", {})):
                s = self._spared_by_id(cid)
                if s:
                    s["status"] = "lost"
                    s["location"] = f"surrendered at {b['place']}"
                    s["men_now"] = {}
                    s["history"].append({"season": self.season, "event": beid, "words": f"Laid down arms at {b['place']}."})
            loser["spared"] = {}
            loser["men"] = {}           # they gave up their arms and went home for good
        elif how == "quarter" and victor and loser["men"]:
            self.spared_seq += 1
            sid = f"s{self.spared_seq}"
            reciprocal = any(x["owner"] == victor["lord"] and x["spared_by"] == loser["lord"] for x in self.spared)
            short_place = b["place"]
            cname = f"{loser['lord']}'s spared of {short_place}"
            mwords = (
                f"{victor['lord']} returns the mercy of earlier seasons and grants quarter to {heads(loser['men'])} of {loser['lord']}'s men at {short_place}."
                if reciprocal else
                f"{victor['lord']} grants quarter to {heads(loser['men'])} of {loser['lord']}'s men at {short_place}."
            )
            meid = self._event(
                "mercy", mwords, actor=victor["lord"], target=loser["lord"], place=short_place,
                links=[beid], data={"spared_id": sid, "men": heads(loser["men"]), "reciprocal": reciprocal},
            )
            cohort = {
                "id": sid, "name": cname, "owner": loser["lord"], "spared_by": victor["lord"],
                "place_from": short_place, "season": self.season,
                "men_start": dict(loser["men"]), "men_now": dict(loser["men"]),
                "where": {}, "location": None, "status": "marching",
                "origin_battle": beid, "mercy_event": meid,
                "met_benefactor": False, "reciprocal": reciprocal,
                "history": [{"season": self.season, "event": meid, "words": f"Spared by {victor['lord']} at {short_place} ({heads(loser['men'])} men)."}],
            }
            ltr = self._letter_for_cohort(cohort)
            if ltr:
                cohort["letter"] = ltr
            self.spared.append(cohort)
            # Attach the newly spared cohort to the retreating party (recalc any older cohorts folded in)
            old_cids = list(loser.get("spared", {}))
            loser["spared"] = {sid: dict(loser["men"])}
            for old_cid in old_cids:
                self._recalc_spared(old_cid)
            loser["links"] = [beid, meid]
        self.retreats.append(loser)
        self.battle = None
        return self.next_battle()

    def _finish_pledge(self, pledge, status, words, links=()):
        if pledge["status"] != "open":
            return
        pledge["status"] = status
        pledge["resolved_season"] = self.season
        ev_kind = "pledge_kept" if status == "kept" else "pledge_broken"
        if status == "kept":
            self.lords[pledge["lord"]]["oaths_kept"] = self.lords[pledge["lord"]].get("oaths_kept", 0) + 1
        else:
            self.lords[pledge["lord"]]["oaths_broken"] += 1
        oeid = self._event(
            ev_kind, words, actor=pledge["lord"], place=pledge["place"],
            links=[l for l in (pledge.get("event_id"), pledge.get("letter_id"), *links) if l],
            data={"pledge_id": pledge["id"], "kind": pledge["kind"], "by_season": pledge["by_season"]},
        )
        pledge["outcome_event"] = oeid

    def _resolve_pledges(self, decided_by_place):
        for p in sorted(self.active_pledges(), key=lambda x: (x["by_season"], x["id"])):
            lord, place, kind = p["lord"], p["place"], p["kind"]
            cause = decided_by_place.get(place, [])
            if self.lords[lord]["out"]:
                self._finish_pledge(p, "broken", f"{lord} falls from the war and breaks their vow to {_pledge_phrase(kind, place, p['by_season'])}.", links=cause)
                continue
            if kind == "take":
                if self.owner[place] == lord:
                    self._finish_pledge(p, "kept", f"{lord} keeps their vow and holds {place} (by season {p['by_season']}).", links=cause)
                elif self.season >= p["by_season"]:
                    self._finish_pledge(p, "broken", f"{lord} breaks their vow: {place} is not theirs after season {p['by_season']}.", links=cause)
            elif kind == "hold":
                if self.owner[place] != lord:
                    self._finish_pledge(p, "broken", f"{lord} breaks their vow and loses {place} before season {p['by_season']} ends.", links=cause)
                elif self.season >= p["by_season"]:
                    self._finish_pledge(p, "kept", f"{lord} keeps their vow and still holds {place} after season {p['by_season']}.", links=cause)
            elif kind == "spare":
                if self.season >= p["by_season"]:
                    self._finish_pledge(p, "kept", f"{lord} keeps their vow and spared {place} through season {p['by_season']}.", links=cause)

    def _settle(self):
        decided = {}
        for place, field in self.contests.items():
            field = [p for p in field if p["men"]]
            if place not in PLACES:      # a fight on the road: the winner goes home to rest
                self.retreats += field
                continue
            if field:
                party = field[0]
                lord = party["lord"]
                prev_owner = self.owner[place]
                if prev_owner != lord:
                    c_links = [*party.get("march_ids", []), *[p["event_id"] for p in self.active_pledges(place=place)]]
                    ceid = self._event(
                        "capture",
                        f"{lord} takes {place}" + (f" from {prev_owner}." if prev_owner else "."),
                        actor=lord, target=prev_owner, place=place, links=c_links,
                    )
                    decided.setdefault(place, []).append(ceid)
                    # Update latest battle order's outcome if it happened at this place this season
                    for o in reversed(self.last_orders):
                        if o["place"] == place and o["season"] == self.season and o["lord"] == lord:
                            o["outcome"] = f"{lord} took {place}" + (f" from {prev_owner}." if prev_owner else ".")
                            break
                self.owner[place], self.men[place] = lord, party["men"]
                if party.get("wounded", 0) > 0:
                    self.place_wounded[place] = min(heads(party["men"]), party["wounded"])
                else:
                    self.place_wounded.pop(place, None)
                if party.get("spared"):
                    self._put_spared_at(place, party["spared"], link=decided.get(place, [None])[0])
            else:
                self.men[place] = {}
                self.place_wounded.pop(place, None)
        self.contests = {}
        for r in self.retreats:
            if not r["men"]:
                continue
            self._bring_home(r)
        self.retreats = []
        for name in self.alive():
            if not self.holds(name):
                self.lords[name]["out"] = True
                self._event("out", f"{name} has no land left, and is out of the war.", actor=name)
        self._resolve_pledges(decided)
        # Recompute spared men totals accurately
        for s in self.spared:
            self._recalc_spared(s["id"])
        counts = {n: (len(self.holds(n)), sum(heads(self.men[p]) for p in self.holds(n))) for n in self.alive()}
        best = max(counts, key=counts.get)
        level = [n for n in counts if counts[n] == counts[best]]
        if len(level) > 1 and self.season >= self.max_seasons:
            self.phase, self.draw = "over", level
            pl = "place" if counts[best][0] == 1 else "places"
            self._event("war_end", f"{' and '.join(level)} end level, with {counts[best][0]} {pl} and {counts[best][1]} men each. Nobody is master of the realm.")
            return
        if len(counts) == 1 or counts[best][0] >= self.win_places or self.season >= self.max_seasons:
            self.phase, self.winner = "over", best
            pl = "place" if counts[best][0] == 1 else "places"
            self._event("war_end", f"{best} is master of the realm with {counts[best][0]} {pl}.", actor=best)
            return
        self.season += 1
        self.phase = "council"
        self.offers.clear()
        self._raise_men(self.muster_next)

    def _bring_home(self, party):
        """To the nearest of their lord's places with room, and on to the next; every man is accounted for."""
        lord, left = party["lord"], party["men"]
        w_left = min(heads(left), party.get("wounded", 0))
        spared_left = dict(party.get("spared", {}))
        p_links = party.get("links", [])
        road, seen = [party["from"]], {party["from"]}
        for place in road:
            if left and self.owner[place] == lord:
                self.men[place], spare = merged(self.men[place], left)
                landed = {k: left[k] - spare.get(k, 0) for k in left if left[k] - spare.get(k, 0) > 0}
                came = heads(landed)
                if came and w_left > 0:
                    w_here = min(came, w_left)
                    self.place_wounded[place] = min(heads(self.men[place]), self.place_wounded.get(place, 0) + w_here)
                    w_left -= w_here
                spared_here, spared_left = _split_spared(spared_left, landed)
                if came and place != party["from"]:
                    self._event("retreat", f"{came} of {lord}'s men fall back to {place}.",
                                actor=lord, place=place, links=p_links)
                if spared_here:
                    self._put_spared_at(
                        place, spared_here,
                        season_note="{n} of {name} reach {place}.",
                        link=p_links[0] if p_links else None,
                    )
                left = spare
            for p in LINKS[place]:
                if p not in seen:
                    seen.add(p)
                    road.append(p)
        if left:
            self._event("retreat", f"{heads(left)} of {lord}'s men have no place left to go, and leave the war.",
                        actor=lord, links=p_links)
        for cid, part in spared_left.items():
            s = self._spared_by_id(cid)
            if s:
                s["status"] = "left_war"
                s["location"] = "left the war"
                self._recalc_spared(cid)
                ev_id = self._event(
                    "mercy", f"{heads(part)} of {s['name']} have no land left and go home for good.",
                    actor=s["owner"], target=s["spared_by"], links=[s.get("mercy_event"), *p_links],
                    data={"spared_id": cid, "left_war": heads(part)},
                )
                s["history"].append({"season": self.season, "event": ev_id, "words": "Left the war (no land left)."})

    def _raise_men(self, choice):
        for place in list(self.place_wounded):
            if place not in self._fought_places:
                healed = self.place_wounded.pop(place, 0)
                if healed > 0 and self.season > 1 and self.owner.get(place):
                    self._event("note", f"{healed} wounded resting at {place} recover for season {self.season}.", actor=self.owner[place], place=place)
        for place, lord in self.owner.items():
            if not lord:
                continue
            kinds = PLACES[place][3]
            kind = choice.get(place, kinds[0])
            if kind in FEW and self.men[place].get(kind, 0) >= FEW[kind][1]:
                kind = kinds[0]
            strength = 12 if place == self.lords[lord]["home"] else 6
            n = FEW[kind][0] if kind in FEW else max(1, int(strength / KIND_ROOM.get(kind, 1)))
            self.men[place], _ = merged(self.men[place], {kind: n})

    # ---- end-of-war story
    @staticmethod
    def _format_order(order, place):
        who = ", ".join(order.get("who", [])) if isinstance(order.get("who"), list) else str(order.get("who", "men"))
        act = str(order.get("do", "act")).replace("_", " ")
        lord = order.get("lord", "A lord")
        say = f" — “{order['say']}”" if order.get("say") else ""
        return f"At {place}, {lord} ordered {who} to {act}{say}"

    def story(self):
        """Honest end-of-war story: one promise, one order, mercy if any, and what came of it."""
        if self.draw:
            headline = f"{' and '.join(self.draw)} end level after {self.season} seasons."
        elif self.winner:
            headline = f"{self.winner} wins the realm in season {self.season} with {len(self.holds(self.winner))} places."
        else:
            headline = f"The war stands at season {self.season}."

        # 1. Pick ONE promise (prefer broken/kept promises connected to battles)
        battle_places = {e.get("place") for e in self.events if e["kind"] == "battle" and e.get("place")}

        def pledge_rank(p):
            tested_in_battle = 1 if p["place"] in battle_places else 0
            status_score = {"broken": 3, "kept": 2, "open": 1}.get(p["status"], 0)
            return (status_score, tested_in_battle, p.get("resolved_season") or p["by_season"], p["id"])

        chosen_pledge = max(self.pledges, key=pledge_rank, default=None)
        promise = None
        if chosen_pledge:
            status_word = {"kept": "kept", "broken": "broken", "open": "never put to the test"}[chosen_pledge["status"]]
            chain = []
            for eid in (chosen_pledge.get("letter_id"), chosen_pledge.get("event_id"), chosen_pledge.get("outcome_event")):
                ev = self._event_by_id(eid) if eid else None
                if ev:
                    chain.append({"id": ev["id"], "season": ev["season"], "kind": ev["kind"], "words": ev["words"]})
            promise = {
                "pledge_id": chosen_pledge["id"], "event_id": chosen_pledge["event_id"],
                "letter_id": chosen_pledge.get("letter_id"), "lord": chosen_pledge["lord"],
                "kind": chosen_pledge["kind"], "place": chosen_pledge["place"],
                "by_season": chosen_pledge["by_season"], "status": chosen_pledge["status"],
                "resolved_season": chosen_pledge.get("resolved_season"),
                "words": f"{chosen_pledge['lord']} swore to {_pledge_phrase(chosen_pledge['kind'], chosen_pledge['place'], chosen_pledge['by_season'])} — {status_word}.",
                "chain": chain,
            }

        # 2. Pick ONE order (live battle orders beat plan rules; pledged/rematch places beat routine)
        pledged_places = {p["place"] for p in self.pledges}
        spared_battles = {s.get("origin_battle") for s in self.spared}

        def order_rank(o):
            live = 2 if o.get("source") == "battle" else 1
            on_pledge = 1 if o.get("place") in pledged_places else 0
            won = 1 if o.get("won") else 0
            on_mercy = 1 if o.get("battle_event") in spared_battles else 0
            has_cry = 1 if (o.get("say") or o.get("why")) else 0
            return (live, on_pledge, on_mercy, won, has_cry, o.get("season", 0))

        chosen_order = max(self.last_orders, key=order_rank, default=None)
        order = None
        if chosen_order:
            order = {
                "event_id": chosen_order.get("event_id"), "lord": chosen_order.get("lord"),
                "place": chosen_order.get("place"), "season": chosen_order.get("season"),
                "do": chosen_order.get("do"), "who": chosen_order.get("who"),
                "say": chosen_order.get("say"), "why": chosen_order.get("why"),
                "source": chosen_order.get("source", "plan"),
                "outcome": chosen_order.get("outcome", ""),
                "words": self._format_order(chosen_order, chosen_order.get("place", "the field")),
            }

        # 3. Pick ONE mercy cohort (prefer meaningful groups that returned home or met their benefactor again)
        def spared_rank(s):
            big = 1 if heads(s.get("men_start", {})) >= 6 else 0
            return (big, 1 if s.get("met_benefactor") else 0, 1 if s.get("reciprocal") else 0,
                    1 if heads(s.get("men_now", {})) > 0 else 0, heads(s.get("men_start", {})), s["season"])

        chosen_spared = max(self.spared, key=spared_rank, default=None)
        mercy = None
        if chosen_spared:
            ms = self._spared_summary(chosen_spared)
            if ms["met_benefactor"]:
                fate = f"and they later faced {ms['spared_by']} again"
            elif ms["men_now"] > 0 and ms["location"]:
                fate = f"and {ms['men_now']} still stand at {ms['location']}"
            elif ms["status"] == "left_war":
                fate = "before they left the war with no land left"
            else:
                fate = "and they later fell in the war"
            mercy = {
                "spared_id": ms["id"], "spared_by": ms["spared_by"], "owner": ms["owner"],
                "place_from": ms["place_from"], "season": ms["season"],
                "men_start": ms["men_start"], "men_now": ms["men_now"],
                "location": ms["location"], "met_benefactor": ms["met_benefactor"],
                "letter": self._letter_for_cohort(chosen_spared),
                "words": f"In season {ms['season']}, {ms['spared_by']} spared {ms['men_start']} of {ms['owner']}'s men at {ms['place_from']} {fate}.",
            }

        # 4. Honest assessment: did anything dramatic actually happen?
        dramatic = bool(
            (promise and promise["status"] in ("kept", "broken"))
            or (mercy and (mercy["met_benefactor"] or chosen_spared.get("reciprocal") or mercy["men_now"] > 0))
            or (order and order["source"] == "battle")
            or (promise and order and promise["place"] == order["place"])
        )
        parts = []
        if promise:
            parts.append(promise["words"])
        if order:
            parts.append(f"{order['words']} ({order['outcome']})" if order["outcome"] else order["words"])
        if mercy:
            parts.append(mercy["words"])
        note = None
        if not dramatic:
            if not promise and not order and not mercy:
                note = "Nothing dramatic turned this war: no pledge was sworn, no quarter was granted, and no battle order stood out."
            else:
                note = "Nothing truly dramatic turned this war: no oath was tested to a turning point, and no battle order broke the deadlock."
        what_came = " ".join(parts) if parts else note

        # 0. Pick ONE turning battle (honest deterministic rank from recorded battle events)
        battle_events = [e for e in self.events if e["kind"] == "battle"]
        turning_battle = None
        if battle_events:
            pledged_set = {p["place"] for p in self.pledges}
            spared_set = {s.get("origin_battle") for s in self.spared}
            def tb_rank(e):
                d = e.get("data", {})
                not_auto = 0 if d.get("auto") else 2
                won_by_champ = 1 if (self.winner and d.get("winner") == self.winner) else 0
                on_pledge = 1 if e.get("place") in pledged_set else 0
                on_mercy = 1 if e["id"] in spared_set else 0
                left_d = d.get("left", {})
                size = int(left_d.get("red", 0)) + int(left_d.get("blue", 0))
                return (not_auto, won_by_champ, on_pledge, on_mercy, size, e["season"])
            tb = max(battle_events, key=tb_rank)
            td = tb.get("data", {})
            turning_battle = {
                "event_id": tb["id"], "season": tb["season"], "place": tb.get("place"),
                "winner": td.get("winner"), "loser": td.get("loser"),
                "how": td.get("how"), "auto": bool(td.get("auto")),
                "words": tb["words"],
            }

        # 5. Compact linked timeline (chronological, up to 6 key events — always keeping the promise's outcome)
        must_ids = []
        if turning_battle and turning_battle.get("event_id"):
            must_ids.append(turning_battle["event_id"])
        if promise:
            if promise.get("event_id"):
                must_ids.append(promise["event_id"])
            if chosen_pledge and chosen_pledge.get("outcome_event"):
                must_ids.append(chosen_pledge["outcome_event"])
        if order and order.get("event_id"):
            must_ids.append(order["event_id"])
        if chosen_spared and chosen_spared.get("mercy_event"):
            must_ids.append(chosen_spared["mercy_event"])
        extra_ids = []
        if promise and promise.get("letter_id"):
            extra_ids.append(promise["letter_id"])
        if chosen_order and chosen_order.get("battle_event"):
            extra_ids.append(chosen_order["battle_event"])
        if chosen_spared and chosen_spared.get("origin_battle"):
            extra_ids.append(chosen_spared["origin_battle"])
        if self.events and self.events[-1]["kind"] == "war_end":
            extra_ids.append(self.events[-1]["id"])
        pick_ids = set()
        for eid in (*must_ids, *extra_ids):
            if eid and eid not in pick_ids and len(pick_ids) < 6:
                pick_ids.add(eid)
        timeline = [
            {"id": e["id"], "season": e["season"], "kind": e["kind"], "place": e.get("place"),
             "links": e.get("links", []), "words": e["words"]}
            for e in self.events if e["id"] in pick_ids
        ]
        return {
            "headline": headline, "dramatic": dramatic, "note": note,
            "turning_battle": turning_battle,
            "promise": promise, "order": order, "mercy": mercy,
            "what_came_of_it": what_came, "timeline": timeline,
        }
