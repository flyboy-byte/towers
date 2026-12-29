# Towers

@AGENTS.md

@docs/DEVELOPMENT_STRATEGY.md

@docs/DIRECTIONS.md

## When carrying out an owner handoff

Preserve the requested experiences, including the creative ones. Read the supplied review and check current code before choosing implementation. Cover each material outcome in the handoff, including evidence for anything already satisfied and reasons for any deviation or remaining work. Do not silently drop an idea because it is outside an older plan.

Work in coherent batches. Continue independent authorized work while waiting for feedback on feel. Owner play is evidence, never a mandatory pause between tasks.

## The timeline

[PLAN.md](PLAN.md) is a map from the goal (top) to the work in hand (bottom). When the owner brings an audit, a request or an idea, read it as direction, fit it into the map and tell the owner what changed. Use judgment: the owner's current words, play and evidence come before the order written there ([how it moves](PLAN.md#how-it-moves)).

## Commands

```sh
fight/run.sh                                   # play from the checkout (towers, if installed)
.venv/bin/python -m unittest discover -s tests # Python tests, a few seconds
godot --headless --path fight --import         # after adding a class_name
godot --headless --path fight --quit-after 5   # load check: no ERROR lines
godot --headless --path fight --fixed-fps 30 -- --quick --seed=7 res://armies/wall.json res://armies/hammer.json
```

Reference battles at seed 7, to run after touching `fight/` (they can run side by side):

| Extra flag | Must print |
| --- | --- |
| none | `Baron Roderic wins how=field left=10 dead=[45, 28] t=126` |
| `--map=keep` | `Baron Roderic wins how=keep left=28 dead=[29, 14] t=71` |
| `--first-crossing`, no army files | `Warden Edric wins how=field left=93 dead=[46, 89] t=129` |

In `--quick` nobody commands an army unless you add `--general=red`, `blue` or `both`, which puts the game's own general (`fight/general.gd`) in charge, as in a played battle.

If you change the rules of battle on purpose, update this table in the same commit. Set `XDG_DATA_HOME` to a temporary folder so tests stay out of the owner's battle logs, and `TOWERS_NO_MODELS=1` for any run with a war room: champions are on by default and are real Claude agents.
