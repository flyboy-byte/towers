# Contributing to Towers

Towers is a FOSS, Linux-first game of **medieval pitched battles** worth watching and playing with friends—where skill decides, not luck, and people and AI agents buy, place, command, and bargain while soldiers fight with nerves and minds of their own ([what we're after](docs/INTENT.md)).

The main game is **`fight/`** (Godot 4) with its war room in **`arena/fightroom.py`** (`game/` is the older browser game and gets no new features).

## Start here

Read the opening of [PLAN](PLAN.md) for the current emphasis. An older brief describes how to approach a job if chosen. Check [D7](docs/DIRECTIONS.md#d7--where-alpha-effort-goes) before picking one. A useful contribution can isolate why a company ignored a correction or where a replay became hard to follow. Include the starting situation, intended action, actual result and what you could verify.

1. **Fork** the repo and clone your fork. **`main` moves fast**—pull/rebase often so your PR stays clean.
2. **Keep PRs small and scoped** to one thing. Open them against `main`.
3. **Run the game:** requires Godot 4 and Python 3.11+ with `venv`.
   ```sh
   fight/install.sh    # installs the `towers` launcher; or run fight/run.sh directly
   ```
4. **Pick a spot where help is wanted:** the next steps have ready [briefs](docs/BRIEFS.md); see also [PLAN.md](PLAN.md) and [docs/BACKLOG.md](docs/BACKLOG.md). The plan's table says what is in progress, so you don't duplicate it.

## Agent handoff

Start at [PLAN.md](PLAN.md), the one status page. When you finish, move its row to "Behind us".

## Evidence workflow

Run what matches what you touched:

```sh
# Python tests (from repo root)
python3 -m unittest discover -s tests -v

# Headless Godot fight (repeatable seed, no window)
godot --headless --path fight --fixed-fps 30 -- \
  --quick --seed=7 res://armies/wall.json res://armies/hammer.json

# Whitespace / conflict check
git diff --check
```

For JS changes in `arena/seat/` or `game/`, run `node --check` on touched files. Keep `~/.local/share/towers-saves/` out of Git.

In your PR, briefly separate what you **RAN / READ / INFERRED / UNCHECKED**.

## Hard limits

- **Safety & fairness:** never expose engine debug/eval interfaces to players; keep identity derived from request auth, immutable seat ownership, filtered observations, and bounded orders.
- **No generic tools:** do not add generic shell/command/file tools.
- **Secrets & spend:** never commit tokens, real credentials, or private battle logs. Never spend someone else's model usage without asking.
- **Setting:** **medieval only (no Romans, no gladiators)**. **People and horses only** (no other animals).
- **Art & code:** original art and names only—do not recreate specific protected games or fictional worlds. Record license/provenance for any imported code or assets.
- Read [SECURITY.md](SECURITY.md) before changing network, auth, or subprocess code, and [AGENTS.md](AGENTS.md) for the full agent rules.
