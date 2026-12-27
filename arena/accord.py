"""The accord: rules of warfare two sides may swear to. Only what both accept applies.

The war room keeps who offered and swore what; the game (fight/accord.gd) is what happens on the field.
"""

SIDES = ("red", "blue")
TERMS = {
    "tent": "a medic tent for each side: badly hurt men walk or flee to it and are tended. The tent and the men in it are not attacked",
    "quarter": "a man who gives up is not killed: he is taken behind the captor's line and tended",
    "exchange": "prisoners go home at a lull or after the battle (in a war, back to their lord's army)",
}
KINDS = ("offer_terms", "accept_terms", "refuse_terms", "break_terms")
MOST_SAID = 12      # terms messages a side may send in one battle

RULES = """THE ACCORD (rules of war). Terms: """ + "; ".join(f"{k} = {v}" for k, v in TERMS.items()) + """.
Only what both sides accept applies. Swear them with parley: parley("offer_terms", words, terms=["tent","quarter","exchange"]),
parley("accept_terms", words) (or with terms=[...] to take only some), parley("refuse_terms", words). Allowed before the battle
and during it; do it before submit_plan, and answer an offer (see `accord` in observe) as soon as you see it. You may place your
own tent with submit_plan's "tent": {"x", "z"} (behind your line); with or without the accord your badly hurt go there.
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

    def speak(self, side, kind, words, terms=None, battle=False):
        foe = SIDES[1 - SIDES.index(side)]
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
        return {"offers": self.offers, "agreed": self.agreed, "broken": self.broken, "said": self.said}

    def view(self, side):
        foe = SIDES[1 - SIDES.index(side)]
        who = {side: "you", foe: "enemy"}
        return {"sworn": self.agreed, "broken_by": {t: who[s] for t, s in self.broken.items()},
                "enemy_offers": self.offers[foe] or [], "you_offered": self.offers[side] or []}
