"""Game authority: capability checks, synchronized batches, host-only replay."""
from dataclasses import dataclass
from pathlib import Path
import json
import threading
import time
from .engine import Engine


class ArenaError(ValueError):
    pass


@dataclass(frozen=True)
class Seat:
    name: str
    team: str
    units: tuple[str, ...]


class Arena:
    def __init__(self, engine: Engine, seats: list[Seat], replay: Path | None = None):
        self.engine = engine
        self.seats = {s.name: s for s in seats}
        if len(self.seats) != len(seats):
            raise ArenaError("duplicate seat")
        owned = {u["id"]: u["team"] for u in engine.snapshot()["units"]}
        claimed = set()
        for s in seats:
            if not s.name or s.team not in ("red", "blue") or not s.units:
                raise ArenaError("invalid seat")
            for uid in s.units:
                if owned.get(uid) != s.team or uid in claimed:
                    raise ArenaError("invalid or overlapping unit grants")
                claimed.add(uid)
        if claimed != set(owned):
            raise ArenaError("every starting unit must have exactly one seat")
        self.pending = {}
        self.seen = set()
        self.lock = threading.RLock()
        self.replay = replay
        if replay:
            replay.parent.mkdir(parents=True, exist_ok=True)
            # No accidental replay overwrite.
            with replay.open("x", encoding="utf-8") as f:
                f.write(json.dumps({"type": "start", "state": engine.snapshot(),
                                    "seats": [{"name": s.name, "team": s.team, "units": s.units}
                                              for s in seats]}) + "\n")
        self.started_at = time.monotonic()

    def rules(self, name):
        s = self.seats[name]
        return {**self.engine.rules(), "seat": s.name, "team": s.team,
                "controlled_units": list(s.units)}

    def observe(self, name):
        with self.lock:
            seat = self.seats[name]
            self.seen.add(name)
            return {**self.engine.observe(seat.team), "seat": name,
                    "controlled_units": list(seat.units),
                    "submitted": name in self.pending}

    def submit(self, name, epoch, orders):
        with self.lock:
            seat = self.seats[name]
            if self.engine.done:
                raise ArenaError("match finished")
            if type(epoch) is not int or epoch != self.engine.epoch:
                raise ArenaError("stale or future epoch; observe again")
            if not isinstance(orders, list) or len(orders) > len(seat.units):
                raise ArenaError("invalid batch length")
            canonical = {}
            alive = {u["id"] for u in self.engine.snapshot()["units"]}
            for order in orders:
                if not isinstance(order, dict):
                    raise ArenaError("order must be an object")
                uid, action = order.get("unit"), order.get("action")
                if not isinstance(uid, str) or uid not in seat.units or uid not in alive:
                    raise ArenaError("unit not controlled or inactive")
                if uid in canonical:
                    raise ArenaError("duplicate unit")
                if action == "hold" and set(order) == {"unit", "action"}:
                    pass
                elif action == "move" and set(order) == {"unit", "action", "x", "y"}:
                    x, y = order["x"], order["y"]
                    if (type(x) is not int or type(y) is not int or
                            not 0 <= x < self.engine.width or not 0 <= y < self.engine.height):
                        raise ArenaError("invalid target")
                else:
                    raise ArenaError("invalid order schema")
                canonical[uid] = order.copy()
            if name in self.pending:
                if self.pending[name] == canonical:
                    return {"accepted": True, "epoch": epoch, "duplicate": True}
                raise ArenaError("seat already committed")
            self.pending[name] = canonical
            return {"accepted": True, "epoch": epoch}

    def advance(self, *, force=False):
        """Host-only. Never exposed as a contestant tool."""
        with self.lock:
            if self.engine.done or (not force and len(self.pending) < len(self.seats)):
                return False
            orders = {uid: order for batch in self.pending.values() for uid, order in batch.items()}
            missing = sorted(set(self.seats) - self.pending.keys())
            pre_epoch = self.engine.epoch
            self.engine.advance(orders)
            self.pending.clear()
            self.started_at = time.monotonic()
            if self.replay:
                with self.replay.open("a", encoding="utf-8") as f:
                    f.write(json.dumps({"type": "step", "epoch": pre_epoch, "orders": orders,
                                        "timed_out": missing, "state": self.engine.snapshot()},
                                       sort_keys=True) + "\n")
            return True


def make_seats(engine, split=False):
    result = []
    for team in ("red", "blue"):
        units = tuple(u["id"] for u in engine.snapshot()["units"] if u["team"] == team)
        if split:
            result.extend(Seat(f"{team}-{i+1}", team, (uid,)) for i, uid in enumerate(units))
        else:
            result.append(Seat(team, team, units))
    return result
