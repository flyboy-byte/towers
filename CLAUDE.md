# Towers

@AGENTS.md

@docs/DEVELOPMENT_STRATEGY.md

@docs/DIRECTIONS.md

## When carrying out an owner handoff

Preserve the requested experiences, including the creative ones. Read the supplied review and check current code before choosing implementation. Cover each material outcome in the handoff, including evidence for anything already satisfied and reasons for any deviation or remaining work. Do not silently drop an idea because it is outside an older plan.

Work in coherent batches. Continue independent authorized work while waiting for feedback on feel. Owner play is evidence, never a mandatory pause between tasks.

## The timeline

[PLAN.md](PLAN.md) is a map from the goal (top) to the work in hand (bottom). When the owner brings an audit, a request or an idea, read it as direction, fit it into the map and tell the owner what changed. Use judgment: the owner's current words, play and evidence come before the order written there ([how it moves](PLAN.md#how-it-moves)).

Before closing a substantial batch, compare the opening brief in PLAN.md with what actually changed. Apply D7 even on direct pushes. Mention the most useful next observation in ordinary language. Release instructions below are reference only. Leave distribution and local model trials out of automatic follow-up work.

## Coordinating helpers

When Logan asks you to run a batch, use the current PLAN and the named brief. Check the actual Herdr CLI and installed providers before launch. Pin the shared starting commit, protect existing work, send each helper only its assignment and relevant evidence, and verify its return channel. Keep the files and decisions with one owner at a time. Reconcile results against the live plan before integration. A planning PR alone launches nothing.

## Commands

```sh
fight/run.sh                                   # play from the checkout (towers, if installed)
.venv/bin/python -m unittest discover -s tests # Python tests, a few seconds
godot --headless --path fight --import         # after adding a class_name
godot --headless --path fight --quit-after 5   # load check: no ERROR lines
scripts/drill.py                               # drills: what the men did with a commander's orders ([how](docs/PIPELINE.md))
godot --headless --path fight --fixed-fps 30 -- --quick --seed=7 res://armies/wall.json res://armies/hammer.json
```

Reference battles at seed 7, to run after touching `fight/`: `scripts/reference.sh` fights all three and compares them with this table (the release build reads it too).

| Extra flag | Must print |
| --- | --- |
| none | `Lady Ysolde wins how=field left=20 dead=[24, 34] t=91` |
| `--map=keep` | `Lady Ysolde wins how=field left=17 dead=[29, 31] t=141` |
| `--first-crossing`, no army files | `Warden Edric wins how=field left=81 dead=[56, 94] t=159` |

To release: write "## New in X.Y.Z" in `docs/RELEASE_NOTES.md`, then `scripts/release.sh X.Y.Z` (`--check` stops before the commit, tag and push). Only when the owner asks.

In `--quick` nobody commands an army unless you add `--general=red`, `blue` or `both`, which puts the game's own general (`fight/general.gd`) in charge, as in a played battle.

To compare, `--loose` plays without fronts that hold and attacks that arrive together, as before 2026-12-31 (it still ends the table's battles as they ended then); `--brawl` also without ranks, as before 2026-12-29. Off unless asked for: `--give-ground`, `--cover`, `--live` ([what they do](PLAN.md)).

If you change the rules of battle on purpose, update this table in the same commit. Set `XDG_DATA_HOME` to a temporary folder so tests stay out of the owner's battle logs, and `TOWERS_NO_MODELS=1` for any run with a war room: champions are on by default and are real Claude agents.
