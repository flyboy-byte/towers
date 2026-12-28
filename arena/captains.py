"""Hired wing captains, part of FightRoom: the tier between a general and a champion.

A captain sits in one of the wing seats the room already has, with its orders, limits and sight.
Off unless chosen on the start screen. The design is in docs/MULTI_AGENT.md.
"""
import asyncio
import time

from .warroom import WINGS, parse_seat, text

MODELS = ("sonnet", "haiku")
WING_ORDER = ("left", "right", "centre")       # who is hired first: the flanks are where a captain can matter
NAMES = {"red": {"left": "Aubrey", "centre": "Beatrix", "right": "Cedric"}, "blue": {"left": "Dunstan", "centre": "Elinor", "right": "Fulk"}}
PACE = 25.0         # seconds at least between a captain's turns in battle
HOLD = 55.0         # longest one wait is held for news, under HTTP's own 60 s
WAKES = 12          # waits answered in one battle; after that he stands down
REPORTS, REPORT_GAP, REPORT_LIMIT, GOAL_LIMIT = 4, 20.0, 120, 160
HAND = 20.0         # seconds a general's order holds a captained wing; then the captain carries that order on
KINDS_OF_REPORT = ("report", "help", "refuse")


class Captains:
    """Mixed into FightRoom. With none hired and none reporting it changes nothing."""

    def _captains_start(self, kept_file):
        self._captains_file = kept_file
        self.captains_count, self.captain_model = 0, MODELS[0]
        if kept_file:
            try:
                n, model = kept_file.read_text().split()
                if int(n) in (0, 1, 2, 3) and model in MODELS:
                    self.captains_count, self.captain_model = int(n), model
            except (OSError, ValueError):
                pass
        self.taken_wings = set()        # wing seats a person or their own agent has used: never hired over
        self.captains = {}
        self._captains_reset()

    def _captains_reset(self):
        for seat in self.captains:
            self.hired.dismiss(seat)
        self.captains = {}              # wing seat -> what the watcher and the room know of him
        self.goals = {"red": {}, "blue": {}}
        self.said_up = {"red": [], "blue": []}
        self.reports_sent, self.report_last = {}, {}

    def captains_on(self):
        return 0 if self.deployment_only or not self.hired else self.captains_count

    def _pick_captains(self, data):
        if self.phase != "lobby":
            return
        n, model = data.get("captains"), data.get("captain_model")
        if not isinstance(n, int) or isinstance(n, bool) or n not in (0, 1, 2, 3):
            n = None
        if n is None and model not in MODELS:
            return
        self.captains_count = self.captains_count if n is None else n
        self.captain_model = model if model in MODELS else self.captain_model
        if self._captains_file and not self.deployment_only:
            self._captains_file.parent.mkdir(parents=True, exist_ok=True)
            self._captains_file.write_text(f"{self.captains_count} {self.captain_model}")

    def _seat_taken(self, seat):
        if parse_seat(seat)[1] and seat not in self.captains:
            self.taken_wings.add(seat)

    def swap_sides(self, swap_plans=False):
        """Whoever holds a wing seat moves with its key."""
        self.taken_wings = {f"{'blue' if s.startswith('red-') else 'red'}-{s.partition('-')[2]}" for s in self.taken_wings}
        return super().swap_sides(swap_plans)

    # ---- hiring
    def _captains_hire(self):
        for side in ("red", "blue"):
            for wing, words in ((self.plans.get(side) or {}).get("goals") or {}).items():
                self.give_goal(side, wing, words, "your general")
            manned = set().union(*self.groups[side].values()) if self.groups[side] else set(WINGS)
            free = [w for w in WING_ORDER if w in manned and f"{side}-{w}" not in self.taken_wings]
            for wing in free[:self.captains_on()]:
                seat = f"{side}-{wing}"
                self.captains[seat] = {"name": NAMES[side][wing], "wing": wing, "model": self.captain_model,
                                       "last": "", "words": "", "turns": 0, "seen": -1, "woke": 0.0}
                self.hired.call_captain(seat, self.tokens[seat], self.captain_model)

    def _captains_stop(self):
        for seat in self.captains:
            self.hired.dismiss(seat)

    # ---- down: the goal
    def give_goal(self, side, wing, words, by):
        """One sentence for one wing. A general's plan uses this; a person's controls may later."""
        if wing not in WINGS:
            raise ValueError("a goal is for the left, centre or right wing")
        self.goals[side][wing] = {"words": text(words, "goal", GOAL_LIMIT), "from": by}
        self._notify([f"{side}-{wing}"])

    def _clean_goals(self, raw):
        if not isinstance(raw, dict) or set(raw) - set(WINGS):
            raise ValueError("goals is {left?, centre?, right?}, one sentence each")
        return {wing: text(words, f"goals.{wing}", GOAL_LIMIT) for wing, words in raw.items()}

    # ---- up: one line
    def captain_report(self, seat, words, kind="report"):
        side, wing = parse_seat(seat)
        if wing is None:
            raise ValueError("only a wing captain reports")
        if self.deployment_only or self.phase != "battle" or self.ending:
            raise ValueError("no battle is running")
        if kind not in KINDS_OF_REPORT:
            raise ValueError(f"kind must be from {list(KINDS_OF_REPORT)}")
        words = text(words, "words", REPORT_LIMIT)
        sent, now, last = self.reports_sent.get(seat, 0), self._now(), self.report_last.get(seat)
        if sent >= REPORTS:
            raise ValueError("no reports left")
        if last is not None and now - last < REPORT_GAP:
            raise ValueError(f"your runner is still out; wait {int(REPORT_GAP - (now - last)) + 1}s")
        if kind == "refuse" and any(r["wing"] == wing and r["kind"] == "refuse" for r in self.said_up[side]):
            raise ValueError("you may refuse only once a battle")
        self.reports_sent[seat], self.report_last[seat] = sent + 1, now
        self.said_up[side] = [*self.said_up[side], {"t": int(self._clock or 0), "wing": wing, "name": self._captain_name(seat), "kind": kind, "words": words}][-6:]
        said = {"report": "", "help": "Help! ", "refuse": "I will not. "}[kind] + words
        self._captain_says(seat, said)
        if kind != "report":
            self._notify([side])      # worth a turn of the general's; an ordinary report is not
        if self.journal:
            self.journal.event(side, "captain", {"seat": seat, "name": self._captain_name(seat), "kind": kind, "words": words})
        return {"accepted": True, "reports_left": REPORTS - sent - 1}

    def _captain_name(self, seat):
        return self.captains[seat]["name"] if seat in self.captains else f"the {parse_seat(seat)[1]} captain"

    def _captain_says(self, seat, words):
        """Over the field, under his own name (it goes the way champions' shouts go)."""
        side, wing = parse_seat(seat)
        name = self._captain_name(seat)
        self.champ_shouts.append({"side": side, "name": f"Captain {name}, {wing}" if seat in self.captains else name, "words": words})
        if seat in self.captains:
            self.captains[seat]["words"] = words

    def _captain_ordered(self, seat, entry, result):
        """After an order was accepted: put the captain's name to it, or tell of one the general cancelled."""
        side, wing = parse_seat(seat)
        if wing is None:
            # orders give intent, the captain handles the how: whoever leads the army, a person or an AI
            for w in result.get("override_wings", []):
                own = f"{side}-{w}"
                if own in self.captains:
                    self.override_until[side][w] = self._now() + HAND
                    what = f"{entry['do'].replace('_', ' ')} {entry.get('target', '')}".strip()
                    self.overridden[own] = f"your general has the {w} wing for {int(HAND)}s: {what}"
                    self.give_goal(side, w, f"Carry on your general's last order: {what}. {entry.get('say', '')}".strip()[:GOAL_LIMIT], "your general")
            for cancelled in result.get("cancelled_captains", []):
                if cancelled["seat"] in self.captains:
                    self._captain_says(cancelled["seat"], "The general has my wing.")
            return
        if seat not in self.captains:
            return
        order = self.queue[side][-1][2]
        said = order["say"].removeprefix(f"[{wing}]").strip()
        order["say"], order["why"] = "", ""      # or the field would put them in the general's mouth
        entry["by"] = self.captains[seat]["name"]
        self.captains[seat]["last"] = entry["do"]
        if said:
            self._captain_says(seat, said)

    # ---- what each of them is told
    def _captain_observe(self, seat, out):
        side, wing = parse_seat(seat)
        if wing is None:
            if self.said_up[side]:
                out["captains"] = self.said_up[side]
            return out
        goal = self.goals[side].get(wing)
        if goal:
            out["goal"] = goal
        if seat in self.captains:
            out["reports_left"] = REPORTS - self.reports_sent.get(seat, 0)
        return out

    def _captain_briefing(self, seat, orders, forms, kinds):
        """Short on purpose: every word of it is paid for on each of his turns."""
        side, wing = parse_seat(seat)
        most, gap, _ = self._limits(wing, side)
        return {
            "seat": seat, "side": side, "role": "captain", "wing": wing, "name": self.captains[seat]["name"],
            "how": (f"You lead the {wing} wing under your general. Your men fight sensibly by themselves and keep their standing orders, "
                    "so order only to change something. Never leave friends beside you with their flank open. observe shows only your "
                    "wing and the enemy near it; goal is what your general wants of you."),
            "orders": orders, "forms": forms, "soldier_types": sorted(kinds),
            "limits": {"orders_max": most, "order_gap_seconds": gap, "who": [wing], "turns": WAKES, "reports": REPORTS},
            "report": "report(words, kind): one line. kind report (how it goes), help (ask the general), refuse (once a battle, with the reason).",
            "captain_rules": self._captain_rules(side, wing),
            "land": self.land.get(side, {}),
            **self._captain_observe(seat, {}),
        }

    def _captain_orientation(self):
        """For the general's briefing, only when captains are on."""
        n = self.captains_on()
        return {"your_captains": {
            "count": n, "wings_filled_in_this_order": list(WING_ORDER),
            "note": ("Small AI captains will each lead one of your wings with their own orders. In submit_plan you may add goals: "
                     "{\"left\": \"one sentence\", \"right\": ..., \"centre\": ...}. Leave a captained wing to its captain unless "
                     "you mean to take it back: your order to it overrides him. Their one-line reports are in observe under captains."),
        }} if n else {}

    async def _captain_wait(self, seat):
        """Woken by news of his wing only, seldom, and a fixed number of times."""
        him = self.captains[seat]
        def done():
            return {"woke": True, **self.observe(seat), "phase": "over", "stood_down": True}
        if him["turns"] >= WAKES:
            self.hired.dismiss(seat)    # a hard stop: nothing more is paid for him this battle
            return done()
        while self.phase == "battle" and time.monotonic() < him["woke"] + PACE:
            await asyncio.sleep(0.5)
        until = time.monotonic() + HOLD
        while self.phase != "over" and self.seq[seat] <= him["seen"] and time.monotonic() < until:
            await asyncio.sleep(0.5)
        if self.captains.get(seat) is not him:      # the battle was cleared away under him
            return done()
        woke = self.seq[seat] > him["seen"]
        him["seen"], him["woke"] = self.seq[seat], time.monotonic()
        him["turns"] += 1                           # an empty answer is a paid turn too
        self._count_wake(seat)
        return {"woke": woke, **self.observe(seat)}

    def _captains_view(self, side):
        out = []
        for seat, him in self.captains.items():
            if seat.startswith(f"{side}-"):
                out.append({"name": him["name"], "wing": him["wing"], "model": him["model"], "last": him["last"], "words": him["words"],
                            "goal": self.goals[side].get(him["wing"], {}).get("words", ""),
                            "gone": self.phase == "battle" and (him["turns"] >= WAKES or self.hired.gone(seat))})
        return {"captains": out} if out else {}
