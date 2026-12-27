# Contributing to Towers

The main game is the Godot 4 fight in `fight/` with its war room host in `arena/fightroom.py` and desktop installer in `fight/install.sh`. The older browser game lives in `game/` (fork of Legiomachia, MIT) and stays playable, but gets no new features. See [README.md](README.md), [PLAN.md](PLAN.md), and [docs/HANDOFF.md](docs/HANDOFF.md).

## The goal

Medieval battles that are fun to watch and play, where skill decides and not luck, and where you can beat a friend or an AI. Long fights, bold AI commanders, hundreds of men, then sieges. Full wishes: [docs/INTENT.md](docs/INTENT.md). Where help is wanted: [PLAN.md](PLAN.md).

Limits: medieval only (no Romans, no gladiators), horses are the only animals, original art and names. Players get no engine debug or eval access; no generic command or file tools; no tokens in the repo; never spend anyone else's model usage.

**Forking? Pull the latest `main` first. It moves fast.**

## Agent handoff

Check [docs/HANDOFF.md](docs/HANDOFF.md), [PLAN.md](PLAN.md), and [docs/INTENT.md](docs/INTENT.md) first and pick **one** scoped task. Keep ownership clear when multiple sessions run in parallel (use a separate git worktree if another session holds the main checkout).

### Visual review · F-02

Real-screen visual and FPS review is still the main missing visual evidence. Watch `fight/run.sh` on real hardware, record placement clarity, living contact, camera readability, measured FPS (e.g., 100 / 250 / 500 men), sound, and one moment worth replaying. Write `docs/evidence/F-02.md` using [the evidence template](docs/evidence/TEMPLATE.md). Do not infer visual quality from source.

## Workflow

Maintainers and agents working for them commit small, reviewable changes straight to `main` (`git pull --rebase`, never force-push). Outside contributors use a short branch and open a PR against `main`.

Keep commits free of personal data, tokens, dependency trees, and local save/battle logs (`~/.local/share/towers-saves/`). Review local links and run `git diff --check`. When reporting results, separate **RAN / READ / INFERRED / UNCHECKED** honestly.

**Checking someone else's work:** open the lines it cites, or repeat the command behind a claim that would change a decision. If it's wrong, fix the report in place and say what you saw.

## Areas you can help with

- **Playtesting & F-02:** run `fight/run.sh` (or `towers`), watch clashes on a real screen, and report readability, command feel, audio, and FPS.
- **Sample armies:** add or tune JSON armies in `fight/armies/` (see [fight/README.md](fight/README.md#write-an-army)).
- **Maps & works:** inspect `fight/world.gd` and `fight/works.gd`; note any terrain, pathing, or siege-work bugs.
- **AI agents & MCP:** test real MCP clients against `fight/run.sh`, check `arena/guide.py`, or report rough edges in `arena/seat/` (browser friend seat).
- **Grid-v1 reference backend:** offline prototype and tests — see [docs/GRID_ARENA.md](docs/GRID_ARENA.md).

## Checks

For Python changes (Python 3.11+):

```sh
python -m venv .venv
source .venv/bin/activate
python -m pip install -e '.[network]'
python3 -m unittest discover -s tests -v
```

For Godot fight checks (headless, deterministic seed):

```sh
godot --headless --path fight --fixed-fps 30 -- \
  --quick --seed=7 res://armies/wall.json res://armies/hammer.json
```

For JS changes in `arena/seat/` or `game/`, run `node --check` on touched files. Keep `game/` checks offline (`npm ci --ignore-scripts` if installing dependencies). Read [SECURITY.md](SECURITY.md) before changing network, auth, or subprocess behavior.
