"""Small deterministic reference game. No game-engine dependency."""
from dataclasses import dataclass, asdict
from typing import Protocol
import random

TEAMS = ("red", "blue")


@dataclass
class Unit:
    id: str
    team: str
    x: int
    y: int
    strength: int = 3


class Engine(Protocol):
    """Authoritative environment; no directly exposed agent or network APIs."""
    epoch: int
    done: bool
    width: int
    height: int
    def rules(self) -> dict: ...
    def snapshot(self) -> dict: ...
    def observe(self, team: str) -> dict: ...
    def validate_order(self, order: dict) -> None: ...
    def advance(self, orders: dict[str, dict]) -> None: ...


class GridEngine:
    """Original abstract control-point game. Coordinates and strength are fictional."""
    width = 13
    height = 9
    max_epochs = 24
    score_target = 18
    vision = 3

    def __init__(self, seed: int = 1):
        self.seed = seed
        self.epoch = 0
        self.done = False
        self.winner = None
        self.scores = dict.fromkeys(TEAMS, 0)
        self.units = {}
        # Mirrored terrain/starting state; seed selects objective spacing only.
        spacing = random.Random(seed).choice((2, 3))
        self.objectives = [(6, 4 - spacing), (6, 4), (6, 4 + spacing)]
        for team, x in (("red", 1), ("blue", 11)):
            for i, y in enumerate((2, 4, 6)):
                uid = f"{team}-{i+1}"
                self.units[uid] = Unit(uid, team, x, y)

    def rules(self):
        return {"engine": "grid-v1", "width": self.width, "height": self.height,
                "actions": ["move", "hold"], "max_epochs": self.max_epochs,
                "score_target": self.score_target, "vision": self.vision,
                "summary": "Earn control points by occupying objectives alone. One grid step per epoch. "
                           "Opposing squads sharing a cell lose one strength per epoch. "
                           "Same-team squads may share a cell. Highest score at game end wins. "
                           "Omitted orders hold. All seats submit simultaneously; timeout uses hold."}

    def snapshot(self):
        return {"engine": "grid-v1", "seed": self.seed, "epoch": self.epoch,
                "width": self.width, "height": self.height,
                "objectives": [list(p) for p in self.objectives],
                "scores": self.scores.copy(), "done": self.done, "winner": self.winner,
                "units": [asdict(u) for u in self.units.values() if u.strength > 0]}

    def observe(self, team):
        if team not in TEAMS:
            raise ValueError("invalid team")
        full = self.snapshot()
        own = [u for u in full["units"] if u["team"] == team]
        full["units"] = [
            u for u in full["units"] if u["team"] == team or any(
                abs(u["x"] - a["x"]) + abs(u["y"] - a["y"]) <= self.vision for a in own)]
        full["team"] = team
        return full

    def validate_order(self, order):
        """Validate game-specific fields after the arena checks ownership."""
        action = order.get("action")
        if action == "hold" and set(order) == {"unit", "action"}:
            pass
        elif action == "move" and set(order) == {"unit", "action", "x", "y"}:
            x, y = order["x"], order["y"]
            if (type(x) is not int or type(y) is not int or
                    not 0 <= x < self.width or not 0 <= y < self.height):
                raise ValueError("invalid target")
        else:
            raise ValueError("invalid order schema")

    def advance(self, orders):
        if self.done:
            raise ValueError("match finished")
        # Apply simultaneous movement before resolving any contest.
        for uid, order in orders.items():
            u = self.units[uid]
            if u.strength <= 0 or order["action"] == "hold":
                continue
            dx, dy = order["x"] - u.x, order["y"] - u.y
            if dx:
                u.x += 1 if dx > 0 else -1
            elif dy:
                u.y += 1 if dy > 0 else -1
        cells = {}
        for u in self.units.values():
            if u.strength > 0:
                cells.setdefault((u.x, u.y), []).append(u)
        for members in cells.values():
            if len({u.team for u in members}) > 1:
                for u in members:
                    u.strength -= 1
        for p in self.objectives:
            present = {u.team for u in cells.get(p, []) if u.strength > 0}
            if len(present) == 1:
                self.scores[next(iter(present))] += 1
        self.epoch += 1
        alive = {u.team for u in self.units.values() if u.strength > 0}
        self.done = (self.epoch >= self.max_epochs or max(self.scores.values()) >= self.score_target
                     or len(alive) < 2)
        if self.done:
            # Objective score is primary; equal scores are a draw.
            a, b = (self.scores[t] for t in TEAMS)
            self.winner = "red" if a > b else "blue" if b > a else "draw"
