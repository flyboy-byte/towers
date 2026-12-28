"""The accord: rules of warfare two sides may swear to. Only what both accept applies.

The war room keeps who offered and swore what; the game (fight/accord.gd) is what happens on the field.
"""

SIDES = ("red", "blue")
TERMS = {
    "tent": "a medic tent for each side: badly hurt men walk or flee to it and are tended. The tent and the men in it are not attacked",
    "quarter": "a man who gives up is not killed: he is taken behind the captor's line and tended",
    "exchange": "prisoners go home at a lull or after the battle (in a war, back to their lord's army)",
}
KINDS = ("offer_terms", "accept_terms", "refuse_terms", "break_terms", "accept_exchange", "refuse_exchange")
EXCHANGE_KINDS = ("accept_exchange", "refuse_exchange")
MOST_SAID = 12      # terms messages a side may send in one battle

RULES = """THE ACCORD (rules of war). Terms: """ + "; ".join(f"{k} = {v}" for k, v in TERMS.items()) + """.
Only what both sides accept applies. Swear them with parley: parley("offer_terms", words, terms=["tent","quarter","exchange"]),
parley("accept_terms", words) (or with terms=[...] to take only some), parley("refuse_terms", words). Allowed before the battle
and during it; do it before submit_plan, and answer an offer (see `accord` in observe) as soon as you see it. You may place your
own tent with submit_plan's "tent": {"x", "z"} (behind your line); with or without the accord your badly hurt go there.
During a lull, at most one prisoner exchange offer is made with counts and notable names (see `accord.exchange_offer` and news):
answer it with parley("accept_exchange", words) or parley("refuse_exchange", words). Both sides must accept for prisoners to walk home.
parley("break_terms", words, terms=[...]) throws a sworn term away: it then protects nobody, your men lose heart, theirs take heart,
the audience is told, wars remember, and breaking quarter means your prisoners are put to death. Honour is the default."""


class Accord:
    def __init__(self):
        self.offers = dict.fromkeys(SIDES)      # side -> list of terms on the table
        self.agreed = []
        self.broken = {}                        # term -> the side that broke it
        self.said = []                          # for the game to show
        self.computer = set()                   # sides no person or agent answers for
        self.wary = set()                       # facing a known oathbreaker: a computer swears only the tents
        self.count = dict.fromkeys(SIDES, 0)
        self.exchange = None                    # current lull exchange offer, or None
        self.n = 0

    def _say(self, side, kind, terms, words):
        self.n += 1
        self.said = [*self.said, {"n": self.n, "side": side, "kind": kind, "terms": terms, "words": words}][-12:]

    def _agree(self, terms):
        self.agreed = [t for t in TERMS if t in terms or t in self.agreed]
        for side in SIDES:
            left = [t for t in self.offers[side] or () if t not in self.agreed]
            self.offers[side] = left or None

    def computers(self, sides):
        """A computer general offers every term and honours whatever it swears."""
        sides = set(sides)
        for side in self.computer - sides:
            self.offers[side] = None
        new = [s for s in SIDES if s in sides - self.computer]
        self.computer = sides
        for side in new:
            foe = SIDES[1 - SIDES.index(side)]
            left = [t for t in TERMS if t not in self.agreed and (side not in self.wary or t == "tent")]
            if not left:
                continue
            self.offers[side] = left
            self._say(side, "offer_terms", left, "Spare the hurt and the yielding, and we will do the same.")
            if self.offers[foe] or foe in sides:
                take = [t for t in self.offers[foe] or left if t in left]
                self._agree(take)
                self._say(foe if foe in sides else side, "accept_terms", take, "Agreed. On our honour.")
        if self.exchange and self.exchange.get("status") == "open":
            for s in sides:
                if self.exchange["votes"].get(s) is None:
                    self.exchange["votes"][s] = "accept"
            self._resolve_exchange()

    def set_exchange(self, offer):
        """Sync the one lull exchange offer from the battle host without overwriting votes."""
        if offer is None:
            self.exchange = None
            return
        if not isinstance(offer, dict):
            return
        oid = offer.get("id")
        if not isinstance(oid, (int, float)) or isinstance(oid, bool):
            return
        oid = int(oid)
        if self.exchange is None or int(self.exchange.get("id", -1)) != oid:
            names = offer.get("names") if isinstance(offer.get("names"), dict) else {}
            self.exchange = {
                "id": oid,
                "status": "open" if offer.get("status") == "open" else str(offer.get("status", "lapsed")),
                "red_gets": int(offer.get("red_gets", 0)),
                "blue_gets": int(offer.get("blue_gets", 0)),
                "names": {s: list(names.get(s, []))[:3] for s in SIDES},
                "summary": str(offer.get("summary", ""))[:240],
                "effect": str(offer.get("effect", ""))[:200],
                "votes": dict.fromkeys(SIDES),
            }
            if self.exchange["status"] == "open":
                for s in self.computer:
                    self.exchange["votes"][s] = "accept"
                self._resolve_exchange()
        elif offer.get("status") == "lapsed" and self.exchange.get("status") == "open":
            self.exchange["status"] = "lapsed"

    def _resolve_exchange(self):
        if not self.exchange or self.exchange.get("status") != "open":
            return
        votes = self.exchange["votes"]
        if any(v == "refuse" for v in votes.values()):
            self.exchange["status"] = "refused"
        elif all(votes.get(s) == "accept" for s in SIDES):
            self.exchange["status"] = "accepted"

    def speak(self, side, kind, words, terms=None, battle=False):
        foe = SIDES[1 - SIDES.index(side)]
        if kind in EXCHANGE_KINDS:
            if not battle:
                raise ValueError("there is no exchange offer outside battle")
            if "exchange" in self.broken:
                raise ValueError("exchange has been broken")
            if not self.exchange or self.exchange.get("status") != "open":
                raise ValueError("there is no open exchange offer")
            if self.exchange["votes"].get(side) is not None:
                raise ValueError("you have already answered this exchange offer")
            self.exchange["votes"][side] = "accept" if kind == "accept_exchange" else "refuse"
            self._say(side, kind, ["exchange"], words)
            self._resolve_exchange()
            return
        if terms is not None and (not isinstance(terms, list) or any(not isinstance(t, str) or t not in TERMS for t in terms)):
            raise ValueError(f"terms is a list from {list(TERMS)}")
        if self.count[side] >= MOST_SAID:
            raise ValueError("you have said enough about terms")
        if kind == "offer_terms":
            terms = [t for t in TERMS if t in (terms or TERMS) and t not in self.agreed]
            if not terms:
                raise ValueError("those terms are already sworn")
            self.offers[side] = terms
            self._say(side, kind, terms, words)
            # the other side's standing offer counts as their yes to what both named
            both = [t for t in terms if t in (self.offers[foe] or ())]
            if foe in self.computer:
                both = [t for t in terms if foe not in self.wary or t == "tent"]
                if not both:
                    self.offers[side] = None
                    self._say(foe, "refuse_terms", terms, "You have broken your word before.")
            if both:
                self._agree(both)
                self._say(foe, "accept_terms", both, "Agreed. On our honour.")
        elif kind == "accept_terms":
            offered = self.offers[foe] or []
            take = [t for t in offered if terms is None or t in terms]
            if not take:
                raise ValueError("the enemy has offered no such terms")
            self.offers[foe] = None
            self._agree(take)
            self._say(side, kind, take, words)
        elif kind == "refuse_terms":
            if not self.offers[foe]:
                raise ValueError("the enemy has offered no terms")
            refused, self.offers[foe] = self.offers[foe], None
            self._say(side, kind, refused, words)
        elif kind == "break_terms":
            if not battle:
                raise ValueError("nothing can be broken before the battle")
            broke = [t for t in self.agreed if t not in self.broken and (terms is None or t in terms)]
            if not broke:
                raise ValueError("there is no sworn term like that to break")
            self.broken.update(dict.fromkeys(broke, side))
            self._say(side, kind, broke, words)
        else:
            raise ValueError(f"kind must be from {list(KINDS)}")
        self.count[side] += 1

    def state(self):
        return {"offers": self.offers, "agreed": self.agreed, "broken": self.broken, "said": self.said, "exchange": self.exchange}

    def view(self, side):
        foe = SIDES[1 - SIDES.index(side)]
        who = {side: "you", foe: "enemy"}
        out = {"sworn": self.agreed, "broken_by": {t: who[s] for t, s in self.broken.items()},
               "enemy_offers": self.offers[foe] or [], "you_offered": self.offers[side] or []}
        if self.exchange and self.exchange.get("status") == "open":
            out["exchange_offer"] = {
                "id": self.exchange["id"],
                "you_get": self.exchange[f"{side}_gets"],
                "they_get": self.exchange[f"{foe}_gets"],
                "names_returning_to_you": self.exchange["names"].get(side, []),
                "names_returning_to_them": self.exchange["names"].get(foe, []),
                "summary": self.exchange["summary"],
                "effect": self.exchange["effect"],
                "your_vote": self.exchange["votes"].get(side),
                "enemy_vote": self.exchange["votes"].get(foe),
            }
        return out
