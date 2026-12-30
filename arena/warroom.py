"""War room: serve the battle, and give each side a general seat plus optional captain seats.

The host's own browser runs the battle. It sends each side a filtered report and
collects plans and orders. Plain HTTP: use --lan on a trusted network only.
"""
import argparse
import threading
import signal
import os
import asyncio
from collections import deque
import json
import math
import mimetypes
import secrets
import socket
import sys
import time
from pathlib import Path

from . import seat as browser_seat
from .security import AuthGate, digest, principal

GAME = Path(__file__).resolve().parent.parent / "game"
SIDES = ("red", "blue")
WINGS = ("left", "centre", "right")
WHO = {"all", "knights", "squires", "horse", "infantry", "crossbows", "reserve", "left", "right", "centre",
       "knights_left", "knights_centre", "knights_right", "squires_left", "squires_right", "infantry_left", "infantry_right"}
DO = {"hold", "advance", "charge", "fall_back"}
ORDER_GAP, ORDER_MAX = 0.5, 120
CAPTAIN_ORDER_GAP, CAPTAIN_ORDER_MAX = 10.0, 12
OVERRIDE_LOCK = 8.0
TIMEOUT_POLICY = "standing orders continue; soldiers use local judgement"
SIGHT = 130.0
SEAT_RATE_LIMIT = 120
WAIT_MIN, WAIT_MAX = 0.1, 30.0
# Pacing policy: AI generals must not gain extra real-world thinking time while
# the player pauses or slows the battle.
#   - Paused (paused=True or speed=0): battle orders are refused until play resumes
#     and battle-report wakeups are suppressed (only pause/unpause/phase notify).
#   - Slow motion (0 < speed < 1.0): order and override cooldowns run in battle
#     time (host clock) and repeated report wakeups require at least
#     SLOW_MIN_BATTLE_GAP battle seconds between wakes per seat.
PACING_POLICY = "freeze_when_paused_scale_when_slow"
PACING_NOTE = (
    "When the battle is paused, new orders are refused and battle wakeups wait "
    "until play resumes. In slow motion, cooldowns and wake pacing follow battle "
    "time rather than wall-clock time so AI generals gain no extra thinking time."
)
SLOW_MIN_BATTLE_GAP = 1.0

GROUP_WINGS = {
    "all": set(WINGS),
    "left": {"left"},
    "centre": {"centre"},
    "right": {"right"},
    "knights": {"left", "centre", "right"},
    "horse": {"left", "centre", "right"},
    "squires": {"left", "right"},
    "infantry": {"centre"},
    "crossbows": {"centre"},
    "reserve": {"centre"},
    **{f"{k}_{w}": {w} for k in ("knights", "squires", "infantry") for w in WINGS},
}

UNITS = {
    "era": "europe-mid",
    "summary": "Mirrored medieval armies (about 250 men per side at size S). General's guard follows the general and ignores orders.",
    "groups": {
        "knights": {"wings": ["left", "centre", "right"], "role": "Heavy lance cavalry (3 regiments). Best shock charge, high discipline."},
        "squires": {"wings": ["left", "right"], "role": "Lighter spear cavalry (2 regiments). Fast flankers."},
        "infantry": {"wings": ["centre"], "role": "Men-at-arms (2 regiments). Sword and shield line infantry."},
        "crossbows": {"wings": ["centre"], "role": "Crossbowmen (1 regiment). Ranged; step back when infantry closes in."},
        "reserve": {"wings": ["centre"], "role": "Shieldwall (1 regiment). Rear infantry reserve."},
    },
}

GROUND = {
    "stage": "field",
    "description": "Open medieval field with gentle rises. Flat core radius is about 160 m at scale 1; hills rise outside.",
    "coordinates": "ahead (m) is forward from your starting line; side (m) is to your right (negative is left).",
    "sight_meters": int(SIGHT),
    "order_delay": "Orders go through a runner and take time to arrive (longer if leaders fall). Soldiers keep basic self-preservation.",
}


def parse_seat(seat):
    if seat in SIDES:
        return seat, None
    side, sep, wing = seat.partition("-")
    if sep and side in SIDES and wing in WINGS:
        return side, wing
    raise ValueError(f"unknown seat: {seat}")


def parse_champion_seat(seat):
    if not isinstance(seat, str):
        return None
    for side in SIDES:
        prefix = f"{side}-champ-"
        if seat.startswith(prefix):
            idx = seat[len(prefix):]
            if idx in ("1", "2"):
                return side, int(idx)
    return None


def text(value, name, limit=240):
    if not isinstance(value, str):
        raise ValueError(f"{name} must be 1-{limit} characters")
    if any(ord(c) < 32 or ord(c) == 127 for c in value):
        raise ValueError(f"{name} must not contain control characters")
    cleaned = value.strip()
    if not cleaned or len(cleaned) > limit:
        raise ValueError(f"{name} must be 1-{limit} characters")
    return cleaned


def rule(raw, who_names=WHO, targets=("archers", "horse"), do_names=DO, moments=("time", "enemy_within", "enemy_wavering", "losses")):
    if not isinstance(raw, dict) or set(raw) - {"who", "do", "target", "when", "say"}:
        raise ValueError("a rule has only who, do, target, when, say")
    who = raw.get("who", "all")
    who = who if isinstance(who, list) else [who]
    if not who or len(who) > 24 or not all(isinstance(w, str) and w in who_names for w in who):
        raise ValueError(f"who must be from {sorted(who_names)}")
    action = raw.get("do")
    if not isinstance(action, str) or action not in do_names:
        raise ValueError(f"do must be from {sorted(do_names)}")
    out = {"who": who, "do": action, "say": text(raw.get("say") or f"{', '.join(who)}: {action}", "say")}
    target = raw.get("target")
    if target is not None:
        if action != "charge":
            raise ValueError("target is only allowed with do='charge' (omit or pass null otherwise)")
        if not isinstance(target, str) or target not in targets:
            raise ValueError(f"target must be from {sorted(targets)} (or omit/null)")
        out["target"] = target
    when = {} if raw.get("when") is None else raw.get("when")
    if not isinstance(when, dict) or set(when) - set(moments):
        raise ValueError(f"when has only {', '.join(moments)}")
    for key, value in when.items():
        if key in ("enemy_wavering", "arrived", "way_open"):
            if value is not True:
                raise ValueError(f"{key} is true or absent")
        else:
            top = 1 if key == "losses" else 3600
            if (
                isinstance(value, bool)
                or not isinstance(value, (int, float))
                or not math.isfinite(value)
                or not 0 <= value <= top
            ):
                raise ValueError(f"{key} must be a number from 0 to {top}")
    out["when"] = when
    return out


def plan(raw):
    if not isinstance(raw, dict):
        raise ValueError("plan must be an object")
    if set(raw) - {"general", "says", "expects", "rules"}:
        raise ValueError("plan has only general, says, expects, rules")
    rules = raw.get("rules")
    if not isinstance(rules, list) or not 1 <= len(rules) <= 20:
        raise ValueError("plan needs 1-20 rules")
    return {
        "general": text(raw.get("general"), "general", 60),
        "says": text(raw.get("says"), "says"),
        "expects": text(raw.get("expects"), "expects"),
        "rules": [rule(r) for r in rules],
    }


def _finite_num(value):
    return not isinstance(value, bool) and isinstance(value, (int, float)) and math.isfinite(value)


def _in_wing(reg, wing):
    if not isinstance(reg, dict):
        return False
    tagged = reg.get("wing")
    if tagged in WINGS:
        return tagged == wing
    side_pos = reg.get("side")
    if not _finite_num(side_pos):
        return False
    # Matches game/src/general/general.js and panel.js (side = -cx * fwd).
    if wing == "left":
        return side_pos < -20
    if wing == "right":
        return side_pos > 20
    return abs(side_pos) <= 40


def _near(a, b, limit=SIGHT):
    if not (
        _finite_num(a.get("ahead")) and _finite_num(a.get("side"))
        and _finite_num(b.get("ahead")) and _finite_num(b.get("side"))
    ):
        return False
    return math.hypot(a["ahead"] - b["ahead"], a["side"] - b["side"]) < limit


def _covered_wings(who_list):
    wings = set()
    for w in who_list:
        wings.update(GROUP_WINGS.get(w, ()))
    return wings


def _filter_report(raw, wing):
    if not isinstance(raw, dict) or not raw:
        return {}
    own_all = raw.get("own") if isinstance(raw.get("own"), list) else []
    enemy_all = raw.get("enemy") if isinstance(raw.get("enemy"), list) else []
    news_all = raw.get("news") if isinstance(raw.get("news"), list) else []
    own = [r for r in own_all if _in_wing(r, wing)]
    enemy = [e for e in enemy_all if isinstance(e, dict) and any(_near(r, e) for r in own)]
    names = {r["name"].lower() for r in own if isinstance(r.get("name"), str) and r["name"]}
    news = [
        line for line in news_all
        if isinstance(line, str)
        and ("VERDICT:" in line or wing in line.lower() or any(n in line.lower() for n in names))
    ]
    out = {}
    if _finite_num(raw.get("time")):
        out["time"] = raw["time"]
    out["own"] = own
    out["enemy"] = enemy
    out["news"] = news
    return out


def _sanitize_report(raw):
    if not isinstance(raw, dict):
        return {}
    out = {}
    if _finite_num(raw.get("time")):
        out["time"] = raw["time"]
    for key in ("own", "enemy"):
        items = raw.get(key)
        if isinstance(items, list):
            out[key] = [x for x in items[:64] if isinstance(x, dict)]
    if isinstance(raw.get("on_the_way"), list):
        out["on_the_way"] = [s[:120] for s in raw["on_the_way"][:16] if isinstance(s, str)]
    if isinstance(raw.get("works"), list) and raw["works"]:
        out["works"] = [x for x in raw["works"][:32] if isinstance(x, dict)]
    if isinstance(raw.get("your_dead_by"), dict):
        out["your_dead_by"] = {str(k)[:24]: v for k, v in list(raw["your_dead_by"].items())[:32] if _finite_num(v)}
    if isinstance(raw.get("news"), list):
        out["news"] = [s[:300] for s in raw["news"][:32] if isinstance(s, str)]
    return out


def _report_signature(rep):
    own = tuple(
        (r.get("name"), r.get("mood"), r.get("order"), r.get("men"))
        for r in rep.get("own", []) if isinstance(r, dict)
    )
    enemy = tuple(
        (e.get("kind"), e.get("men"))
        for e in rep.get("enemy", []) if isinstance(e, dict)
    )
    news = tuple(rep.get("news", ()))
    return (own, enemy, news)


class RateLimiter:
    def __init__(self, max_per_minute=SEAT_RATE_LIMIT):
        self.max_per_minute = max_per_minute
        self.requests = {}

    def allow(self, key):
        now = time.monotonic()
        queue = self.requests.setdefault(key, deque())
        while queue and now - queue[0] >= 60:
            queue.popleft()
        if len(queue) >= self.max_per_minute:
            return False
        queue.append(now)
        return True


class Bell:
    """Seats, their tokens, and waking whoever is waiting for news."""

    def __init__(self, seats):
        self.seats = list(seats)
        # 128-bit tokens (22 URL-safe chars): stronger than 9 bytes, still short enough for phone links.
        self.tokens = {seat: secrets.token_urlsafe(16) for seat in self.seats}
        self.epoch = dict.fromkeys(self.seats, 0)
        self.seq = dict.fromkeys(self.seats, 0)
        self._waiters = {seat: [] for seat in self.seats}
        self.on_tokens_changed = None
        self.watch_token = None
        self._watch_epoch = 0
        self._watch_seq = 0
        self._watch_waiters = []

    def _wake_list(self, waiters):
        for loop, event in waiters:
            try:
                loop.call_soon_threadsafe(event.set)
            except RuntimeError:
                pass

    def bump(self, seats=None):
        targets = self.seats if seats is None else seats
        for seat in targets:
            self.seq[seat] += 1
            waiters = self._waiters.get(seat)
            if not waiters:
                continue
            self._waiters[seat] = []
            self._wake_list(waiters)
        if seats is None and self._watch_waiters:
            self._watch_seq += 1
            waiters = self._watch_waiters
            self._watch_waiters = []
            self._wake_list(waiters)

    def _notify(self, seats=None):
        self.bump(seats)

    def rotate_token(self, seat):
        """Replace one seat's bearer token and interrupt any pending wait."""
        if seat not in self.tokens:
            raise ValueError(f"unknown seat: {seat}")
        self.tokens[seat] = secrets.token_urlsafe(16)
        self.epoch[seat] = self.epoch.get(seat, 0) + 1
        if callable(self.on_tokens_changed):
            self.on_tokens_changed(seat)
        waiters = self._waiters.get(seat)
        if waiters:
            self._waiters[seat] = []
            self._wake_list(waiters)
        return self.tokens[seat]

    def revoke_seat(self, seat=None, all_seats=False):
        """Revoke one seat link or every seat link (old tokens stop working immediately)."""
        targets = list(self.tokens) if all_seats else [seat]
        for s in targets:
            self.rotate_token(s)
        return {"revoked": targets}

    def swap_seats(self, pairs):
        """Swap bearer tokens between paired seats without disconnecting active clients."""
        changed = []
        for a, b in pairs:
            if a not in self.tokens or b not in self.tokens:
                raise ValueError(f"unknown seat pair: {a}, {b}")
            self.tokens[a], self.tokens[b] = self.tokens[b], self.tokens[a]
            changed.extend((a, b))
        if callable(self.on_tokens_changed):
            self.on_tokens_changed(None)
        if changed:
            self._notify(changed)
        return changed

    def set_watch(self, enabled=True):
        """Create/rotate or revoke the optional read-only spectator link."""
        self._watch_epoch += 1
        if enabled:
            self.watch_token = secrets.token_urlsafe(16)
        else:
            self.watch_token = None
        if self._watch_waiters:
            waiters = self._watch_waiters
            self._watch_waiters = []
            self._wake_list(waiters)
        return self.watch_token

    async def wait_for_news(self, seat, timeout_seconds=20.0, since_seq=None):
        if seat not in self.seq:
            raise ValueError(f"unknown seat: {seat}")
        if isinstance(timeout_seconds, bool) or not isinstance(timeout_seconds, (int, float)) or not math.isfinite(timeout_seconds):
            raise ValueError("timeout_seconds must be a finite number")
        timeout = max(WAIT_MIN, min(WAIT_MAX, float(timeout_seconds)))
        start_epoch = self.epoch.get(seat, 0)
        if since_seq is not None:
            if isinstance(since_seq, bool) or not isinstance(since_seq, int) or since_seq < 0:
                raise ValueError("since_seq must be a non-negative integer")
            if self.seq[seat] > since_seq:
                return {"woke": True, **self.observe(seat)}
        loop = asyncio.get_running_loop()
        event = asyncio.Event()
        waiter = (loop, event)
        self._waiters[seat].append(waiter)
        woke = False
        try:
            await asyncio.wait_for(event.wait(), timeout=timeout)
            woke = True
        except asyncio.TimeoutError:
            woke = False
        finally:
            try:
                self._waiters[seat].remove(waiter)
            except ValueError:
                pass
        if self.epoch.get(seat, 0) != start_epoch:
            raise PermissionError("wrong or old join link")
        return {"woke": woke, **self.observe(seat)}

    async def wait_for_watch(self, timeout_seconds=20.0, since_seq=None):
        if isinstance(timeout_seconds, bool) or not isinstance(timeout_seconds, (int, float)) or not math.isfinite(timeout_seconds):
            raise ValueError("timeout_seconds must be a finite number")
        timeout = max(WAIT_MIN, min(WAIT_MAX, float(timeout_seconds)))
        start_epoch = self._watch_epoch
        if since_seq is not None:
            if isinstance(since_seq, bool) or not isinstance(since_seq, int) or since_seq < 0:
                raise ValueError("since_seq must be a non-negative integer")
            if self._watch_seq > since_seq:
                return {"woke": True, **self.spectator_observe()}
        loop = asyncio.get_running_loop()
        event = asyncio.Event()
        waiter = (loop, event)
        self._watch_waiters.append(waiter)
        woke = False
        try:
            await asyncio.wait_for(event.wait(), timeout=timeout)
            woke = True
        except asyncio.TimeoutError:
            woke = False
        finally:
            try:
                self._watch_waiters.remove(waiter)
            except ValueError:
                pass
        if self._watch_epoch != start_epoch or self.watch_token is None:
            raise PermissionError("spectator link revoked")
        return {"woke": woke, **self.spectator_observe()}


class Room(Bell):
    def __init__(self):
        super().__init__(list(SIDES) + [f"{s}-{w}" for s in SIDES for w in WINGS])
        self.plans = dict.fromkeys(SIDES)
        self.land = {}
        self.new_battle()

    def new_battle(self):
        # Keep self.plans across rematches so players do not have to re-submit them.
        self.phase = "lobby"
        self.reports = {}
        self.queue = {s: [] for s in SIDES}
        self.sent = dict.fromkeys(self.seats, 0)
        self.last = dict.fromkeys(self.seats, None)
        self.override_until = {s: dict.fromkeys(WINGS, 0.0) for s in SIDES}
        self.overridden = {f"{s}-{w}": None for s in SIDES for w in WINGS}
        self._last_sig = dict.fromkeys(self.seats)
        self._clock = None
        self.paused = False
        self.speed = 1.0
        self._wake_clock = dict.fromkeys(self.seats, None)
        self._notify()

    def swap_sides(self, swap_plans=False):
        """Keep connected players seated when red and blue trade sides for a rematch."""
        pairs = [("red", "blue"), *((f"red-{w}", f"blue-{w}") for w in WINGS)]
        if swap_plans:
            self.plans["red"], self.plans["blue"] = self.plans["blue"], self.plans["red"]
        self.swap_seats(pairs)
        return {"swapped": True, "plans_swapped": bool(swap_plans)}

    def spectator_briefing(self):
        return {
            "seat": "watch",
            "side": None,
            "role": "spectator",
            "wing": None,
            "land": self.land.get("red", {}),
            "pacing_policy": PACING_POLICY,
            "pacing_note": PACING_NOTE,
        }

    def spectator_observe(self):
        """Filtered read-only view: positions/strength/public news, no private plans or orders."""
        sides = {}
        time_s = None
        for side in SIDES:
            rep = self.reports.get(side, {})
            if time_s is None and _finite_num(rep.get("time")):
                time_s = rep["time"]
            own = []
            for c in rep.get("own", []):
                if not isinstance(c, dict):
                    continue
                own.append({
                    k: c[k] for k in ("name", "wing", "men", "of", "mood", "order", "ahead", "side")
                    if k in c
                })
            sides[side] = {"men": sum(c.get("men", 0) for c in own if _finite_num(c.get("men"))), "companies": own}
        news = []
        red_news = self.reports.get("red", {}).get("news", [])
        if isinstance(red_news, list):
            news = [line for line in red_news if isinstance(line, str)][:12]
        out = {
            "seat": "watch",
            "side": None,
            "role": "spectator",
            "wing": None,
            "phase": self.phase,
            "seq": self._watch_seq,
            "pacing_policy": PACING_POLICY,
            "sides": sides,
            "news": news,
        }
        if time_s is not None:
            out["time"] = time_s
        if self.phase == "battle":
            out["paused"] = self.paused
            out["speed"] = self.speed
        return out

    def _now(self):
        return self._clock if self._clock is not None else time.monotonic()

    def _limits(self, wing):
        if wing is None:
            return ORDER_MAX, ORDER_GAP, sorted(WHO)
        return CAPTAIN_ORDER_MAX, CAPTAIN_ORDER_GAP, [wing]

    # the Godot fight (fightroom.py) has its own names, plans and wake-ups
    def _rule(self, side, raw):
        return rule(raw)

    def _covered(self, side, who):
        return _covered_wings(who)

    def _signature(self, rep):
        return _report_signature(rep)

    def host_reply(self, orders):
        return {"orders": orders}

    def set_land(self, data):
        """What the ground looks like, from the host's game: {"red": {...}, "blue": {...}}."""
        self.land = {s: data[s] for s in SIDES if isinstance(data.get(s), dict)}

    def setup(self, join):
        """For the host's own screen only: it holds every seat's token."""
        return {
            "plans": self.plans,
            "join": {
                s: {**join(s, self.tokens[s]), "captains": {w: join(f"{s}-{w}", self.tokens[f"{s}-{w}"]) for w in WINGS}}
                for s in SIDES
            },
        }

    def set_phase(self, phase):
        if phase == "lobby":
            self.new_battle()
        elif phase in ("battle", "over"):
            changed = phase != self.phase
            self.phase = phase
            if changed:
                self._notify()
        else:
            raise ValueError("phase must be lobby, battle or over")
        return self.phase

    def _captain_rules(self, side, wing=None):
        return {
            "owns": f"{wing} wing only" if wing else "general owns army plan, reserves, parley, and wing overrides",
            "cannot": ["submit_plan", "parley", "battle_summary", "withdraw", "order other wings or all"],
            "cancelled_by_general": f"any general order covering a wing cancels that wing captain's queued order and locks the wing for {int(OVERRIDE_LOCK)}s",
            "both_told": "captain gets observe().overridden and a wake; general gets override_wings and cancelled_captains in the order response",
            "on_timeout": TIMEOUT_POLICY,
            "override_lock_seconds": int(OVERRIDE_LOCK),
        }

    def briefing(self, seat):
        side, wing = parse_seat(seat)
        max_orders, gap, allowed_who = self._limits(wing)
        example = (
            json.loads((GAME / "public/plans/anvil.json").read_text())
            if wing is None
            else {"who": [wing], "do": "charge", "say": f"{wing.capitalize()} wing, forward!"}
        )
        flow = (
            "1) Call submit_plan in lobby before the host presses Fight. 2) Call wait_for_news(since_seq=...) to wait for battle events (no polling). 3) Call order only when it matters."
            if wing is None
            else f"You command the {wing} wing under {side}. Do not call submit_plan. 1) Call wait_for_news(since_seq=...) to wait for battle events (no polling). 2) Call order for ['{wing}'] only when needed."
        )
        return {
            "seat": seat,
            "side": side,
            "role": "general" if wing is None else "captain",
            "wing": wing,
            "how": (GAME / "public/plans/README.md").read_text(),
            "subagents": (GAME / "public/plans/SUBAGENTS.md").read_text(),
            "units": UNITS,
            "ground": GROUND,
            "limits": {"orders_max": max_orders, "order_gap_seconds": gap, "allowed_who": allowed_who},
            "captain_rules": self._captain_rules(side, wing),
            "timeout_policy": TIMEOUT_POLICY,
            "pacing_policy": PACING_POLICY,
            "pacing_note": PACING_NOTE,
            "example": example,
            "flow": flow,
        }

    def submit_plan(self, seat, raw):
        side, wing = parse_seat(seat)
        if wing is not None:
            raise ValueError("only the general may submit the opening plan")
        if self.phase != "lobby":
            raise ValueError("the battle has started; use order")
        self.plans[side] = plan(raw)
        self._notify([side])
        return {"accepted": True, "general": self.plans[side]["general"]}

    def observe(self, seat):
        side, wing = parse_seat(seat)
        max_orders, gap, _ = self._limits(wing)
        raw_report = self.reports.get(side, {})
        rep = _filter_report(raw_report, wing) if wing is not None else raw_report
        out = {
            "seat": seat,
            "side": side,
            "role": "general" if wing is None else "captain",
            "wing": wing,
            "phase": self.phase,
            "seq": self.seq[seat],
            "plan_received": bool(self.plans[side]),
            "orders_left": max_orders - self.sent[seat],
            "pacing_policy": PACING_POLICY,
            **rep,
        }
        if self.phase == "battle":
            out["paused"] = self.paused
            out["speed"] = self.speed
            now = self._now()
            wait = gap - (now - self.last[seat]) if self.last[seat] is not None else 0.0
            if wing is not None:
                wait = max(wait, self.override_until[side][wing] - now)
            if wait > 0:
                out["next_order_in_seconds"] = math.ceil(wait)
        if wing is not None and self.overridden.get(seat):
            out["overridden"] = self.overridden[seat]
        out["on_timeout"] = TIMEOUT_POLICY
        return out

    def order(self, seat, raw):
        side, wing = parse_seat(seat)
        if self.phase != "battle":
            raise ValueError("no battle is running")
        if self.paused:
            raise ValueError("battle is paused; orders wait until play resumes")
        max_orders, gap, _ = self._limits(wing)
        if self.sent[seat] >= max_orders:
            raise ValueError("no orders left")
        new = self._rule(side, raw)
        if wing is not None and new["who"] != [wing]:
            raise ValueError(f"captain of {wing} may only order ['{wing}']")
        now = self._now()
        gap_wait = gap - (now - self.last[seat]) if self.last[seat] is not None else 0.0
        lock_wait = (self.override_until[side][wing] - now) if wing is not None else 0.0
        if lock_wait > 0 and lock_wait >= gap_wait:
            raise ValueError(f"general overrode {wing}; wait {math.ceil(lock_wait)}s")
        if gap_wait > 0:
            raise ValueError(f"your runner is still out; this order was NOT sent. Resend in {math.ceil(gap_wait)}s")
        result = {"accepted": True, "orders_left": max_orders - (self.sent[seat] + 1), "next_order_in_seconds": gap if gap < 1 else math.ceil(gap)}
        if wing is not None:
            if not new["say"].startswith(f"[{wing}]"):
                new["say"] = text(f"[{wing}] {new['say']}", "say")
            self.overridden[seat] = None
            self.queue[side].append(("captain", wing, new))
        else:
            covered = self._covered(side, new["who"])
            dropped = []
            kept = []
            for entry in self.queue[side]:
                if entry[0] == "captain" and entry[1] in covered:
                    dropped.append((entry[1], entry[2]))
                else:
                    kept.append(entry)
            kept.append(("general", None, new))
            self.queue[side] = kept
            dropped_wings = {w for w, _ in dropped}
            label = new["say"] or f"{', '.join(new['who'])}: {new['do']}"
            for w in sorted(covered):
                self.override_until[side][w] = now + OVERRIDE_LOCK
                cap_seat = f"{side}-{w}"
                if w in dropped_wings:
                    self.overridden[cap_seat] = f"general cancelled your queued order; general ordered {label}"
                else:
                    self.overridden[cap_seat] = f"general took over {w} for {int(OVERRIDE_LOCK)}s: {label}"
                self._notify([cap_seat])
            if covered:
                result["override_wings"] = sorted(covered)
            if dropped:
                result["cancelled_captains"] = [
                    {
                        "seat": f"{side}-{w}",
                        "wing": w,
                        "cancelled_do": old.get("do", ""),
                        "cancelled_say": old.get("say", ""),
                    }
                    for w, old in dropped
                ]
        self.sent[seat] += 1
        self.last[seat] = now
        return result

    def ingest_report(self, data):
        if not isinstance(data, dict):
            raise ValueError("report must be an object")
        old_paused, old_speed = self.paused, self.speed
        raw_speed = data.get("speed")
        if _finite_num(raw_speed) and raw_speed >= 0:
            self.speed = float(raw_speed)
        if isinstance(data.get("paused"), bool):
            self.paused = data["paused"]
        elif _finite_num(raw_speed):
            self.paused = raw_speed == 0.0
        pacing_changed = (self.paused != old_paused) or (self.speed != old_speed)
        sanitized = {s: _sanitize_report(data[s]) for s in SIDES if isinstance(data.get(s), dict)}
        self.reports = sanitized
        changed_seats = []
        # While paused during battle, do not wake waiting AI generals on stale report churn
        # (only the pause/unpause transition itself notifies clients).
        suppress_battle_wakes = self.phase == "battle" and self.paused and not pacing_changed
        slow_gate = self.phase == "battle" and 0.0 < self.speed < 1.0 and self._clock is not None and not pacing_changed
        if pacing_changed and self.phase == "battle":
            changed_seats = list(self.seats)
        elif not suppress_battle_wakes:
            for side in SIDES:
                rep = self.reports.get(side)
                if rep is None:
                    continue
                sig = self._signature(rep)
                if sig != self._last_sig[side]:
                    last_w = self._wake_clock.get(side)
                    if not slow_gate or last_w is None or (self._clock - last_w) >= SLOW_MIN_BATTLE_GAP:
                        self._last_sig[side] = sig
                        self._wake_clock[side] = self._clock
                        changed_seats.append(side)
                for wing in WINGS:
                    cap_seat = f"{side}-{wing}"
                    cap_sig = self._signature(_filter_report(rep, wing))
                    if cap_sig != self._last_sig[cap_seat]:
                        last_w = self._wake_clock.get(cap_seat)
                        if not slow_gate or last_w is None or (self._clock - last_w) >= SLOW_MIN_BATTLE_GAP:
                            self._last_sig[cap_seat] = cap_sig
                            self._wake_clock[cap_seat] = self._clock
                            changed_seats.append(cap_seat)
        if changed_seats:
            self._notify(changed_seats)
            if self._watch_waiters and not suppress_battle_wakes:
                self._watch_seq += 1
                waiters = self._watch_waiters
                self._watch_waiters = []
                self._wake_list(waiters)
        elif self._watch_waiters and pacing_changed:
            self._watch_seq += 1
            waiters = self._watch_waiters
            self._watch_waiters = []
            self._wake_list(waiters)
        # Emit queued captain orders first, then general orders so general always wins.
        orders = {}
        for side in SIDES:
            entries = self.queue[side]
            caps = [e[2] for e in entries if e[0] == "captain"]
            gens = [e[2] for e in entries if e[0] == "general"]
            orders[side] = caps + gens
        self.queue = {s: [] for s in SIDES}
        return orders


def build_mcp(room, hosts):
    from mcp.server.fastmcp import FastMCP
    from mcp.server.transport_security import TransportSecuritySettings
    mcp = FastMCP("Towers war room", stateless_http=True, json_response=True, max_request_body_size=32768,
                  transport_security=TransportSecuritySettings(
                      enable_dns_rebinding_protection=True,
                      allowed_hosts=[f"{h}:*" for h in hosts], allowed_origins=[]))

    @mcp.tool()
    async def briefing() -> dict:
        """Read your seat, role, units, ground, sub-agent rules, and limits. Start here."""
        return room.briefing(principal.get())

    fight = hasattr(room, "parley")

    @mcp.tool(description="General only, before the fight. Keys: general, says, expects, predict? (optional structured prediction), army, works?, rules. briefing explains them and has an example." if fight else None)
    async def submit_plan(plan: dict) -> dict:
        """General only, in lobby before Fight. Required keys: general (1-60 chars), says (1-240), expects (1-240), rules (1-20 objects with who, do, optional target='archers'|'horse' for charge, optional when={time, enemy_within, enemy_wavering, losses}, optional say)."""
        return room.submit_plan(principal.get(), plan)

    @mcp.tool()
    async def observe() -> dict:
        """Your seat, phase, seq, orders_left, next_order_in_seconds (if cooling down), your regiments, visible enemies, and recent news."""
        return room.observe(principal.get())

    @mcp.tool()
    async def wait_for_news(timeout_seconds: float = 20.0, since_seq: int | None = None, thought: str | None = None) -> dict:
        """Sleep until phase changes, news arrives, or visibility/mood shifts. Pass since_seq from the last observe/wait_for_news call to avoid missing events. timeout_seconds is clamped to 0.1-30.0; woke=false means timeout with current state. Optional thought: one short sentence of your reasoning when watching or waiting (audience reads it, enemy never does)."""
        if fight and thought is not None:
            return await room.wait_for_news(principal.get(), timeout_seconds, since_seq, thought=thought)
        return await room.wait_for_news(principal.get(), timeout_seconds, since_seq)

    @mcp.tool(description="During battle: send one order by runner. who: all, left, centre, right, a soldier type, or a group you named (string or list; captains: own wing only). do: advance, hold, charge, fall_back, move, guard, feign, skirmish, rally, relieve, join (merge into your group named as target), withdraw (all, once: back to the start line for a lull in which both sides mend). form: line, wall, loose, wedge, ring, column, roof, hedge, checker (optional, any order). target: an enemy soldier type with charge, your own group with guard, or the fresh group of yours with relieve. side and ahead: metres, with move (where to) or charge (which enemies: the company standing there; via works too); a move may also say turn (degrees the line faces, 0 is straight ahead), width (metres, with turn), via (up to 4 [side, ahead] places to pass), then: \"charge\" on arrival, and keep: true (stay in the formation and front they have). wing: left, centre or right, only with a charge at a target: which part of their line. when: keep the order for its moment instead of acting now, e.g. {\"arrived\": true} after a move, {\"enemy_within\": 12}, {\"enemy_wavering\": true}, {\"time\": 60}. why: 1-2 short plain sentences of your reasoning (what changed and what you expect), shown to the audience and never to the enemy. thought: optional short note of what you are watching. say: short battle cry the audience sees." if fight else None)
    async def order(who: list[str] | str, do: str, say: str, target: str | None = None, side: float | None = None, ahead: float | None = None,
                    form: str | None = None, why: str | None = None, wing: str | None = None, when: dict | None = None, thought: str | None = None,
                    turn: float | None = None, width: float | None = None, via: list | None = None, then: str | None = None, keep: bool | None = None) -> dict:
        """During battle: queue one order (sent on the next host report, ~1 s). who: string or list from all, knights, squires, horse, infantry, crossbows, reserve, left, right, centre (captains: own wing only). do: hold, advance, charge, fall_back. target: 'archers' or 'horse' (only with do='charge'; omit or null otherwise). say: short battle cry shown on the host screen."""
        return room.order(principal.get(), {"who": who, "do": do, "say": say, "target": target,
                                            **{k: v for k, v in (("side", side), ("ahead", ahead), ("form", form), ("why", why), ("wing", wing), ("when", when), ("thought", thought), ("turn", turn), ("width", width), ("via", via), ("then", then), ("keep", keep)) if v is not None}})

    if hasattr(room, "season_orders"):
        @mcp.tool()
        async def realm() -> dict:
            """The whole war as you know it: places, roads, men, pacts, letters, chronicle."""
            return room.view(principal.get())

        @mcp.tool()
        async def letter(to: str, words: str) -> dict:
            """In council: write to one lord by name, or to "all". 1-240 characters. The audience reads every letter."""
            return room.letter(principal.get(), to, words)

        @mcp.tool()
        async def offer_pact(to: str) -> dict:
            """In council: offer a lord peace, or accept their offer by offering back."""
            return room.offer_pact(principal.get(), to)

        @mcp.tool()
        async def season_orders(moves: list[dict], muster: dict[str, str] | None = None) -> dict:
            """Your orders for the season. moves: [{"from", "to", "men"?: {type: count}}], without men everyone goes; muster: {place: type to raise}. Sending again replaces them all, until every lord has sent theirs."""
            return room.season_orders(principal.get(), moves, muster or {})

    if fight:
        @mcp.tool()
        async def parley(kind: str, message: str, terms: list[str] | None = None, thought: str | None = None) -> dict:
            """General only: speak to the enemy general; the audience sees it. kind: talk, ask_quarter, demand_surrender, offer_truce, accept, refuse, yield (battle only); offer_terms, accept_terms, refuse_terms, break_terms (rules of war, before or during the battle; terms from tent, quarter, exchange). message: 1-160 characters. Optional thought: private note for the audience (enemy never sees it)."""
            if thought is not None:
                return room.parley(principal.get(), kind, message, terms, thought=thought)
            return room.parley(principal.get(), kind, message, terms)

        @mcp.tool()
        async def battle_summary(summary: str) -> dict:
            """Winning general only, when phase is over: write 2-4 plain sentences on what you planned and what decided the battle. Shown on the end screen and saved in the battle log."""
            return room.submit_summary(principal.get(), summary)

        @mcp.tool()
        async def report(words: str, kind: str = "report") -> dict:
            """Wing captain only: one line to your general, shown to the audience. kind: report, help, refuse (once a battle, with the reason)."""
            return room.captain_report(principal.get(), words, kind)

        @mcp.tool()
        async def champion_act(action: str, side: float | None = None, ahead: float | None = None,
                               target: str | None = None, shout: str | None = None, why: str | None = None) -> dict:
            """Champion soldier only: act for yourself alone. action: move, strike, guard, fall_back, stay. side/ahead: metres (-15 to 15) from you, only with move. target: enemy soldier kind from enemies_near, only with strike. shout: optional 1-line cry the audience sees. why: optional short reason."""
            return room.champion_act(principal.get(), {
                "action": action,
                **{k: v for k, v in (("side", side), ("ahead", ahead), ("target", target), ("shout", shout), ("why", why)) if v is not None},
            })

    if hasattr(room, "guide"):
        @mcp.tool()
        async def guide(topic: str = "index") -> dict:
            """Compact game reference from the live code. topic: index, new, formations, soldiers, ground, works, timing, accord, human, or one soldier/formation/map/work name (e.g. 'bridge', 'roof', 'halberd')."""
            return room.guide(principal.get(), topic)

    return mcp


async def reply(send, status, body, kind="application/json"):
    if not isinstance(body, bytes):
        body = json.dumps(body).encode()
    await send({"type": "http.response.start", "status": status,
                "headers": [(b"content-type", kind.encode()), (b"cache-control", b"no-store"),
                            (b"x-content-type-options", b"nosniff")]})
    await send({"type": "http.response.body", "body": body})


def _reject_nonfinite(token):
    raise ValueError(f"invalid number: {token}")


async def read_json(receive):
    body = b""
    while True:
        message = await receive()
        body += message.get("body", b"")
        if len(body) > 65536:
            raise ValueError("request too large")
        if not message.get("more_body"):
            data = json.loads(body or b"{}", parse_constant=_reject_nonfinite)
            if not isinstance(data, dict):
                raise ValueError("JSON body must be an object")
            return data


def _join_entry(join_host, port, seat, token, fight=False):
    page = "/seat/" if fight else "/join.html"
    return {
        "page": f"http://{join_host}:{port}{page}#{token}",
        "mcp": f"claude mcp add --transport http towers-{seat.lower().replace(' ', '-')} http://{join_host}:{port}/mcp "
               f'--header "Authorization: Bearer {token}"',
    }


def build_app(room, hosts, join_host, port):
    mcp_app = build_mcp(room, hosts).streamable_http_app()
    gate = AuthGate(mcp_app, {s: digest(t) for s, t in room.tokens.items()}, max_per_minute=SEAT_RATE_LIMIT)
    seat_limiter = RateLimiter(SEAT_RATE_LIMIT)
    dist = (GAME / "dist").resolve()
    fight = hasattr(room, "your_army")

    def sync_auth(changed_seat=None):
        gate.hashes = {s: digest(t) for s, t in room.tokens.items()}
        for s in room.tokens:
            gate.requests.setdefault(s, deque())
        if changed_seat is not None:
            gate.requests[changed_seat] = deque()
            seat_limiter.requests.pop(changed_seat, None)

    room.on_tokens_changed = sync_auth

    async def app(scope, receive, send):
        if scope["type"] == "lifespan":
            return await mcp_app(scope, receive, send)
        if scope["type"] != "http":
            return
        path, method = scope["path"], scope["method"]
        if path == "/mcp":
            return await gate(scope, receive, send)
        headers = dict(scope["headers"])
        host = headers.get(b"host", b"").decode("latin1").rsplit(":", 1)[0].lower()
        if host not in hosts:
            return await reply(send, 421, {"error": "unknown host name"})
        client_ip = (scope.get("client") or ("", 0))[0]
        local = client_ip == "127.0.0.1" and host in ("127.0.0.1", "localhost")
        try:
            if path.startswith("/api/host/"):
                if not local or b"authorization" in headers:
                    return await reply(send, 403, {"error": "host screen only"})
                if method == "POST":
                    # a JSON content type cannot be sent cross-site without a preflight, which we refuse
                    if headers.get(b"content-type") != b"application/json":
                        return await reply(send, 415, {"error": "send JSON"})
                    data = await read_json(receive)
                if path == "/api/host/setup":
                    return await reply(send, 200, room.setup(lambda seat, token: _join_entry(join_host, port, seat, token, fight)))
                if path == "/api/host/minds" and hasattr(room, "host_minds"):
                    return await reply(send, 200, room.host_minds())
                if method != "POST":
                    return await reply(send, 405, {"error": "use POST"})
                if path == "/api/host/phase":
                    return await reply(send, 200, {"phase": room.set_phase(data.get("phase"))})
                if path == "/api/host/revoke":
                    revoked = room.revoke_seat(seat=data.get("seat"), all_seats=data.get("all") is True)
                    return await reply(send, 200, {**revoked, "join": room.setup(lambda seat, token: _join_entry(join_host, port, seat, token, fight))["join"]})
                if path == "/api/host/swap":
                    swapped = room.swap_sides(swap_plans=data.get("swap_plans") is True)
                    return await reply(send, 200, {**swapped, "join": room.setup(lambda seat, token: _join_entry(join_host, port, seat, token, fight))["join"]})
                if path == "/api/host/watch":
                    token = room.set_watch(enabled=data.get("enabled", True) is not False)
                    out = {"enabled": token is not None}
                    if token is not None:
                        out["page"] = _join_entry(join_host, port, "watch", token, fight)["page"]
                    return await reply(send, 200, out)
                if path == "/api/host/war" and getattr(room, "wars", None):
                    if data.get("stop") is True:
                        await asyncio.to_thread(room.wars.stop)
                        return await reply(send, 200, {})
                    return await reply(send, 200, await asyncio.to_thread(room.wars.start, data))
                if path == "/api/host/land":
                    room.set_land(data)
                    return await reply(send, 200, {})
                if path == "/api/host/about" and hasattr(room, "about"):
                    return await reply(send, 200, room.about(data))
                if path == "/api/host/result" and hasattr(room, "result"):
                    return await reply(send, 200, room.result(data))
                if path == "/api/host/report":
                    return await reply(send, 200, room.host_reply(room.ingest_report(data)))
            elif path.startswith("/api/seat/"):
                try:
                    scheme, token = headers.get(b"authorization", b"").decode("ascii").split(" ", 1)
                except (ValueError, UnicodeError):
                    return await reply(send, 401, {"error": "wrong or old join link"})
                if scheme.lower() != "bearer" or not token:
                    return await reply(send, 401, {"error": "wrong or old join link"})
                if room.watch_token is not None and secrets.compare_digest(token, room.watch_token):
                    if not seat_limiter.allow("watch"):
                        return await reply(send, 429, {"error": "rate limit"})
                    if method == "GET" and path == "/api/seat/briefing":
                        return await reply(send, 200, room.spectator_briefing())
                    if method == "GET" and path == "/api/seat/observe":
                        return await reply(send, 200, room.spectator_observe())
                    if method == "POST" and path == "/api/seat/wait":
                        return await reply(send, 200, await room.wait_for_watch(**(await read_json(receive))))
                    return await reply(send, 403, {"error": "spectator seat is read-only"})
                seat = next((s for s, t in room.tokens.items() if secrets.compare_digest(token, t)), None)
                if seat is None:
                    return await reply(send, 401, {"error": "wrong or old join link"})
                if not seat_limiter.allow(seat):
                    return await reply(send, 429, {"error": "rate limit"})
                return await browser_seat.respond(room, seat, method, path, receive, send, read_json, reply, fight)
            elif fight and method == "GET" and path in browser_seat.ASSETS:
                return await browser_seat.serve(path, send, reply)
            elif method == "GET":
                file = (dist / (path.lstrip("/") or "index.html")).resolve()
                if file.is_relative_to(dist) and file.is_file():
                    kind = mimetypes.guess_type(file.name)[0] or "application/octet-stream"
                    return await reply(send, 200, file.read_bytes(), kind)
        except PermissionError as error:
            return await reply(send, 401, {"error": str(error)})
        except (ValueError, KeyError, TypeError, AttributeError) as error:
            return await reply(send, 400, {"error": str(error)})
        return await reply(send, 404, {"error": "not found"})

    return app


def lan_address():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        try:
            probe.connect(("192.0.2.1", 9))  # no packet is sent; this only picks the outgoing interface
            return probe.getsockname()[0]
        except OSError:
            return "127.0.0.1"


def _go_with(parent):
    """A war opened by the start screen must not go on, or spend anything, after the game is gone."""
    while os.getppid() == parent:
        time.sleep(1)
    os.kill(os.getpid(), signal.SIGTERM)


def main():
    import uvicorn
    parser = argparse.ArgumentParser(prog="towers-warroom")
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--lan", action="store_true", help="let friends on your network join (plain HTTP)")
    parser.add_argument("--resume", action="store_true", help="with --realm: go on with the saved war")
    parser.add_argument("--realm", type=int, metavar="LORDS", help="a whole war between 2 to 4 lords")
    parser.add_argument("--led", help="with --realm: who leads each lord, e.g. sol,sonnet,computer")
    parser.add_argument("--with-parent", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("--fast", action="store_true", help="short councils, for trying things out")
    parser.add_argument("--size", default="medium", choices=("small", "medium", "large"), help="how big the battlefields of a war are")
    parser.add_argument("--fight", action="store_true", help="serve the Godot fight (started by fight/run.sh)")
    parser.add_argument("--credits", type=int, default=1000, help="what each general of the fight may spend, 200 to 5000")
    parser.add_argument("--same", action="store_true", help="both generals of the fight get the same men")
    args = parser.parse_args()
    if not 200 <= args.credits <= 5000:
        parser.error("credits go from 200 to 5000")
    if not args.fight and not args.realm and not (GAME / "dist/index.html").is_file():
        raise SystemExit("Build the game first: game/play.sh")
    join_host = lan_address() if args.lan else "127.0.0.1"
    hosts = {"127.0.0.1", "localhost", join_host}
    room = Room()
    # closing the game must also send called generals home, so leave by the front door
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    if args.with_parent:
        threading.Thread(target=_go_with, args=(os.getppid(),), daemon=True).start()
    if args.realm:
        from .realmroom import SAVE, RealmRoom
        if args.resume and not SAVE.is_file():
            raise SystemExit("there is no saved war to go on with")
        from .hired import WAR, Hired
        from .warhost import LEADERS
        led = args.led.split(",") if args.led else []
        if led and (len(led) != args.realm or any(w not in LEADERS for w in led)):
            parser.error(f"--led needs one of {LEADERS} for every lord")
        room = RealmRoom(args.realm, size=args.size, fast=args.fast, save=SAVE, resume=args.resume, who=led, hired=Hired(args.port, WAR))
        print(f"War of {len(room.names)} lords, season {room.realm.season}. It is saved at every council. Seats nobody takes are played by the computer. To seat an AI, run one of these:")
        for lord in room.names:
            print(f"\n{lord}:\n  {_join_entry(join_host, args.port, lord, room.tokens[lord])['mcp']}", flush=True)
    elif args.fight:
        from .fightroom import FightRoom
        from .journal import HOME, Journal
        from .hired import Hired
        from .warhost import WarHost
        room = FightRoom(args.credits, args.same, Journal(), Hired(args.port), WarHost(args.lan))
        print(f"Battles are written to {HOME}")
        print(f"War room for the fight on port {args.port}")
    else:
        print(f"Host screen: http://127.0.0.1:{args.port}   (join links are on that screen)")
    if args.lan:
        print("LAN joining is on. Traffic is not encrypted: trusted networks only.")
    uvicorn.run(build_app(room, hosts, join_host, args.port), host="0.0.0.0" if args.lan else "127.0.0.1",
                port=args.port, access_log=False, log_level="warning",
                timeout_graceful_shutdown=2)      # an AI waiting for news must not hold the door


if __name__ == "__main__":
    main()
