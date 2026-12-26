"""Simple deterministic paired-seed benchmark; no inference spending."""
import json
import random
from collections import Counter
from pathlib import Path
from time import perf_counter
from .core import Arena, make_seats
from .engine import GridEngine
from .worker import baseline


def random_objective(obs, rng):
    result = []
    for u in obs["units"]:
        if u["id"] in obs["controlled_units"]:
            x, y = rng.choice(obs["objectives"])
            result.append({"unit": u["id"], "action": "move", "x": x, "y": y})
    return result


def benchmark(seeds=30):
    if not 1 <= seeds <= 10000:
        raise ValueError("seeds must be between 1 and 10000")
    totals = Counter()
    score_diff = 0
    epochs = 0
    start = perf_counter()
    for seed in range(seeds):
        for baseline_side in ("red", "blue"):
            e = GridEngine(seed)
            a = Arena(e, make_seats(e))
            rng = random.Random(seed)
            while not e.done:
                for seat in a.seats:
                    obs = a.observe(seat)
                    orders = baseline(obs) if seat == baseline_side else random_objective(obs, rng)
                    a.submit(seat, e.epoch, orders)
                a.advance()
            totals["draw" if e.winner == "draw" else "baseline" if e.winner == baseline_side else "random"] += 1
            score_diff += e.scores[baseline_side] - e.scores["blue" if baseline_side == "red" else "red"]
            epochs += e.epoch
    return {"engine":"grid-v1", "matches":2*seeds, "paired_seeds":seeds,
            "outcomes":{k:totals[k] for k in ("baseline","random","draw")},
            "baseline_mean_score_margin":score_diff/(2*seeds),
            "epochs":epochs, "model_calls":0,
            "wall_seconds":round(perf_counter()-start,4)}


def verify_replay(path: Path):
    """Verify grid-v1 recorded state, not fairness/auth or the integrity of the log source."""
    lines = [json.loads(line) for line in path.read_text().splitlines() if line.strip()]
    if not lines or lines[0]["type"] != "start":
        raise ValueError("missing start")
    e = GridEngine(lines[0]["state"]["seed"])
    if e.snapshot() != lines[0]["state"]:
        raise ValueError("initial state mismatch")
    for i, frame in enumerate(lines[1:], 1):
        if frame["type"] != "step" or frame["epoch"] != e.epoch:
            raise ValueError(f"unexpected epoch at record {i}")
        e.advance(frame["orders"])
        if e.snapshot() != frame["state"]:
            raise ValueError(f"state mismatch at record {i}")
    return {"verified_frames":len(lines), "complete":e.done, "winner":e.winner}
