"""The war above the battles: lords, places, armies on the march, letters and pacts.

Pure rules, no network and no clock, so any front end can run it. One season goes:
council (everyone writes letters and sends orders at the same time) -> armies march ->
battles are fought one after another, elsewhere -> places change hands -> next season.
"""
import random

KIND_ROOM = {"levy": 0.5, "horse": 1.5, "knight": 2, "lancer": 2, "ballista": 4}
FEW = {"standard": (1, 1), "sergeant": (1, 2), "drummer": (1, 1), "ballista": (1, 2), "firepot": (2, 6)}    # raised at once, most in one place
ARMY_ROOM = 50
SEASONS = 10
PACT_SEASONS = 3
NAMES = ("spring", "summer", "autumn", "winter")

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
OUTPOST = 6         # men in a place that is not a home, at the start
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


class Realm:
    def __init__(self, lords, seed=0):
        if len(lords) not in STARTS:
            raise ValueError(f"{min(STARTS)} to {max(STARTS)} lords")
        starts = STARTS[len(lords)]
        self.rng = random.Random(seed)
        self.lords = {name: {"home": starts[i][0], "oaths_broken": 0, "out": False} for i, name in enumerate(lords)}
        self.owner = dict.fromkeys(PLACES)
        self.men = {p: {} for p in PLACES}
        for name, lord in self.lords.items():
            self.owner[lord["home"]] = name
            self.men[lord["home"]] = dict(START)
        self.season = 1
        self.phase = "council"          # council, war, over
        self.winner = None
        self.draw = []                  # lords who ended exactly level
        self.orders = {}
        self.pacts = {}                 # (a, b) sorted -> last season it holds
        self.offers = set()             # (from, to)
        self.letters = {name: [] for name in self.lords}
        self.chronicle = []
        self.marched = []               # last season's moves, for the map
        self.sent = []                  # every letter, for the audience
        self.contests = {}              # place -> [party]; a party is {lord, men, from}
        self.retreats = []
        self.battle = None
        self._raise_men({})
        for name, places in zip(self.lords, starts):
            for p in places[1:]:
                self.owner[p], self.men[p] = name, {PLACES[p][3][0]: OUTPOST}
        self.tell(f"{', '.join(self.lords)} each claim the whole realm.")

    # ---- reading
    def when(self):
        return f"{NAMES[(self.season - 1) % 4]} of year {(self.season - 1) // 4 + 1}"

    def tell(self, words):
        self.chronicle.append({"season": self.season, "words": words})

    def holds(self, lord):
        return [p for p, o in self.owner.items() if o == lord]

    def alive(self):
        return [n for n, d in self.lords.items() if not d["out"]]

    def pact(self, a, b):
        return self.pacts.get(tuple(sorted((a, b))), 0) >= self.season

    def sworn_to(self, lord):
        return next((n for n in self.alive() if n != lord and self.pact(lord, n)), None)

    def view(self, lord):
        """What one lord knows: everything of their own, rough numbers next door, owners everywhere."""
        near = set(self.holds(lord))
        near |= {q for p in near for q in LINKS[p]}
        places = {}
        for p, (_, _, ground, kinds) in PLACES.items():
            row = {"lord": self.owner[p], "ground": ground, "roads_to": LINKS[p], "raises": list(kinds)}
            if self.owner[p] == lord:
                row["men"] = self.men[p]
                row["room_left"] = ARMY_ROOM - room(self.men[p])
            elif p in near and self.owner[p]:
                row["men_about"] = int(round(heads(self.men[p]) / 10.0) * 10)
            places[p] = row
        return {
            "season": self.season, "last_season": SEASONS, "when": self.when(), "you": lord,
            "places": places,
            "lords": {n: {"places": len(self.holds(n)), "oaths_broken": d["oaths_broken"], "out": d["out"],
                          "sworn_to": self.sworn_to(n)} for n, d in self.lords.items()},
            "pact_offers_to_you": sorted(a for a, b in self.offers if b == lord),
            "letters": self.letters[lord][-12:],
            "chronicle": [c["words"] for c in self.chronicle[-12:]],
        }

    def public(self):
        """Everything, for the people watching. Never sent to a lord."""
        b = self.battle
        return {
            "season": self.season, "seasons": SEASONS, "when": self.when(), "phase": self.phase, "winner": self.winner, "draw": self.draw,
            "places": {p: {"x": x, "y": y, "ground": g, "lord": self.owner[p], "men": self.men[p]} for p, (x, y, g, _) in PLACES.items()},
            "roads": ROADS,
            "lords": {n: {"places": len(self.holds(n)), "men": sum(heads(self.men[p]) for p in self.holds(n)),
                          "oaths_broken": d["oaths_broken"], "out": d["out"], "ready": n in self.orders} for n, d in self.lords.items()},
            "pacts": [[*pair, until] for pair, until in self.pacts.items() if until >= self.season],
            "chronicle": self.chronicle[-30:], "letters": self.sent[-20:], "marched": self.marched,
            "battle": b and {"place": b["place"], "ground": b["ground"],
                             **{s: {"lord": b[s]["lord"], "men": heads(b[s]["men"])} for s in ("red", "blue")}},
        }

    # ---- council
    def letter(self, lord, to, words):
        self._may_speak(lord)
        if to != "all" and (to not in self.lords or to == lord):
            raise ValueError(f"write to one of {[n for n in self.alive() if n != lord]} or all")
        for name in self.lords:
            if name != lord and to in ("all", name):
                self.letters[name].append({"from": lord, "season": self.season, "words": words, "open": to == "all"})
        self.sent = [*self.sent, {"from": lord, "to": to, "season": self.season, "words": words}][-40:]
        if to == "all":
            self.tell(f"{lord} proclaims: “{words}”")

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
            self.tell(f"{lord} and {to} swear peace for {PACT_SEASONS} seasons.")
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

    # ---- the march
    def march(self):
        """End the council: everyone moves at once."""
        self.phase = "war"
        self.muster_next = {p: k for o in self.orders.values() for p, k in o["muster"].items()}
        moves = sorted((m for o in self.orders.values() for m in o["moves"]), key=lambda m: (ORDER[m["from"]], ORDER[m["to"]]))
        self.orders = {}
        self.marched = [{"lord": m["lord"], "from": m["from"], "to": m["to"], "men": heads(m["men"])} for m in moves]
        broken = {}
        for m in moves:
            here = self.men[m["from"]]
            for kind, n in m["men"].items():
                here[kind] -= n
            self.men[m["from"]] = {k: n for k, n in here.items() if n}
            other = self.owner[m["to"]]
            if other and other != m["lord"] and self.pact(m["lord"], other):
                broken.setdefault((m["lord"], other), m["to"])
        # both may break it in the same season, and then both have
        for (lord, other), place in broken.items():
            self.pacts.pop(tuple(sorted((lord, other))), None)
            self.lords[lord]["oaths_broken"] += 1
            self.tell(f"{lord} breaks their oath and marches on {other} at {place}!")
        self.contests = {}
        arrivals = {}
        for m in moves:
            party = arrivals.setdefault((m["to"], m["lord"]), {"lord": m["lord"], "men": {}, "from": m["from"]})
            party["men"], spare = merged(party["men"], m["men"])
            if spare:
                self.retreats.append({"lord": m["lord"], "men": spare, "from": m["from"]})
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
                if spare:
                    self.retreats.append({"lord": lord, "men": spare, "from": party["from"]})
            elif self.owner[to] == lord:
                field.insert(0, party)
            else:
                field.append(party)
        # whoever holds the place meets the biggest army first; on open ground the two biggest meet first
        for place, field in self.contests.items():
            field.sort(key=lambda p: (self.owner.get(place) != p["lord"], *self._weight(p)))
        return self.next_battle()

    def _weight(self, party):
        """Biggest first; between equals the first turn passes to the next lord every season."""
        turn = (list(self.lords).index(party["lord"]) + self.season) % len(self.lords)
        return -heads(party["men"]), turn

    def _garrison(self, place):
        return [{"lord": self.owner[place], "men": self.men[place], "from": place}] if self.men[place] else []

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

    def fought(self, winner, how, left):
        """winner is "red", "blue" or None; left is {"red": {type: count}, "blue": {...}} still alive."""
        b = self.battle
        if not b:
            raise ValueError("no battle to report")
        field = self.contests[b["place"]]
        for side in ("red", "blue"):
            before = b[side]["men"]
            b[side]["men"] = {k: min(n, int(left[side].get(k, 0))) for k, n in before.items() if left[side].get(k, 0) > 0}
        red, blue = b["red"], b["blue"]
        ends = {"field": "drives {l} from the field", "surrender": "takes the surrender of {l}", "quarter": "lets {l} walk away"}
        if winner is None:
            # only a lord on their own land keeps the ground; otherwise nobody has won it
            held = self.owner.get(b["place"]) == red["lord"]
            self.tell(f"{red['lord']} and {blue['lord']} part without a victor at {b['place']}" + (f"; {red['lord']} still holds it." if held else "."))
            loser = blue
            if not held:
                field.remove(red)
                self.retreats.append(red)
        else:
            loser = blue if winner == "red" else red
            self.tell(f"At {b['place']}, {b[winner]['lord']} {ends.get(how, 'beats {l}').format(l=loser['lord'])}.")
        field.remove(loser)
        if how == "surrender" and winner:
            loser["men"] = {}           # they gave up their arms and went home for good
        self.retreats.append(loser)
        self.battle = None
        return self.next_battle()

    def _settle(self):
        for place, field in self.contests.items():
            field = [p for p in field if p["men"]]
            if place not in PLACES:      # a fight on the road: the winner goes home to rest
                self.retreats += field
                continue
            if field:
                lord = field[0]["lord"]
                if self.owner[place] != lord:
                    self.tell(f"{lord} takes {place}" + (f" from {self.owner[place]}." if self.owner[place] else "."))
                self.owner[place], self.men[place] = lord, field[0]["men"]
            else:
                self.men[place] = {}
        self.contests = {}
        for r in self.retreats:
            if not r["men"]:
                continue
            self._bring_home(r)
        self.retreats = []
        for name in self.alive():
            if not self.holds(name):
                self.lords[name]["out"] = True
                self.tell(f"{name} has no land left, and is out of the war.")
        counts = {n: (len(self.holds(n)), sum(heads(self.men[p]) for p in self.holds(n))) for n in self.alive()}
        best = max(counts, key=counts.get)
        level = [n for n in counts if counts[n] == counts[best]]
        if len(level) > 1 and self.season >= SEASONS:
            self.phase, self.draw = "over", level
            self.tell(f"{' and '.join(level)} end level, with {counts[best][0]} places and {counts[best][1]} men each. Nobody is master of the realm.")
            return
        if len(counts) == 1 or counts[best][0] >= 9 or self.season >= SEASONS:
            self.phase, self.winner = "over", best
            self.tell(f"{best} is master of the realm with {counts[best][0]} places.")
            return
        self.season += 1
        self.phase = "council"
        self.offers.clear()
        self._raise_men(self.muster_next)

    def _bring_home(self, party):
        """To the nearest of their lord's places with room, and on to the next; every man is accounted for."""
        lord, left = party["lord"], party["men"]
        road, seen = [party["from"]], {party["from"]}
        for place in road:
            if left and self.owner[place] == lord:
                self.men[place], spare = merged(self.men[place], left)
                came = heads(left) - heads(spare)
                if came and place != party["from"]:
                    self.tell(f"{came} of {lord}'s men fall back to {place}.")
                left = spare
            for p in LINKS[place]:
                if p not in seen:
                    seen.add(p)
                    road.append(p)
        if left:
            self.tell(f"{heads(left)} of {lord}'s men have no place left to go, and leave the war.")

    def _raise_men(self, choice):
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
