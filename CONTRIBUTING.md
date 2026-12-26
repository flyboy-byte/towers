# Contributing to Towers

The playable build lives in `game/` (fork of Legiomachia, MIT) with the war room host in `arena/warroom.py` and desktop installer in `game/install.sh`. The owner lifted the Phase 0 no-gameplay gate on 2026-12-26; see [PLAN.md](PLAN.md), [docs/ROADMAP.md](docs/ROADMAP.md), and [docs/archive/phase0.md](docs/archive/phase0.md).

## Agent handoff

Check [docs/HANDOFF.md](docs/HANDOFF.md) and [the queue](docs/ROADMAP.md#foundation-queue) first and pick **one** scoped task. Keep ownership clear when multiple sessions run in parallel (use a separate git worktree if another session owns the main checkout).

### Graphical session · F-02

```text
Work on flyboy-byte/towers, F-02 only. Read AGENTS.md, the foundation queue
and docs/BATTLE_EXPERIENCE.md. Watch the current playable build on real
hardware. Record placement limits, living contact, camera readability,
measured performance if available, and one moment worth replaying. Write
docs/evidence/F-02.md. If you cannot see the game, say so and stop. Do not
infer visual quality from source. No gameplay changes or subscription calls.
Follow the repository publication workflow and report the revision.
```

## Evidence workflow

Maintainers commit straight to `main`. Outside contributors use a short branch and a PR. Check existing reports and open PRs first so work is not duplicated.

Create the path specified by the queue using [the evidence template](docs/evidence/TEMPLATE.md). Keep upstream installations outside Towers. Include short sanitized results, not dependency trees or private logs. Review local links and run `git diff --check`. Start the commit or PR title with the task ID. Leave the box open until the maintainer accepts the report.

**Checking someone else's work:** open the lines it cites, or repeat the command behind a claim that would change a decision. If it's wrong, fix the report in place and say what you saw.

## Areas you can help with

- **Playtesting & F-02:** run `game/play.sh`, watch a clash on a real screen, and report readability, motion, audio, camera feel, and FPS.
- **Generals & tactics:** write a JSON plan in `game/public/plans/` (see [plans README](game/public/plans/README.md) and [SUBAGENTS.md](game/public/plans/SUBAGENTS.md)).
- **Maps:** author a data-driven battlefield following [docs/MAPS.md](docs/MAPS.md).
- **AI agents & MCP:** test real clients using [docs/PLAY_WITH_AGENTS.md](docs/PLAY_WITH_AGENTS.md) and report rough edges.
- **Grid-v1 reference backend:** offline prototype, benchmarks, and optional Godot replay viewer — see [docs/GRID_ARENA.md](docs/GRID_ARENA.md).

## Open a change

Use a branch in your fork (or a contributor branch with write access), commit only the files for that change, and open a PR against `main`. Discuss new runtime dependencies, permission changes, or asset licensing first.

For Python changes, run from the repo root (Python 3.11+):

```sh
python -m venv .venv
source .venv/bin/activate
python -m pip install -e '.[network]'
python -m unittest discover -s tests -v
python scripts/try_swarm.py
```

For JS changes, run `node --check` on touched files and keep `game/` checks offline (`npm ci --ignore-scripts` if installing dependencies).

In the PR describe what changed, what ran, what you inferred, and what remains untested. Use generated credentials only and keep match directories out of Git. Read [SECURITY.md](SECURITY.md) before changing network behavior.
