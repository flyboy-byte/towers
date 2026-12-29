# Towers

@AGENTS.md

@docs/DEVELOPMENT_STRATEGY.md

@docs/DIRECTIONS.md

## When carrying out an owner handoff

Preserve the requested experiences, including the creative ones. Read the supplied review and check current code before choosing implementation. Cover each material outcome in the handoff, including evidence for anything already satisfied and reasons for any deviation or remaining work. Do not silently drop an idea because it is outside an older plan.

Work in coherent batches. Continue independent authorized work while waiting for feedback on feel. Owner play is evidence, never a mandatory pause between tasks.

## Audits, reviews and feature requests

[PLAN.md](PLAN.md) is one timeline: the goal at the top, the work in hand at the bottom. We always work on the bottom row. When the owner gives an audit, a review, a feature request or an idea: read all of it as direction first, give every idea a place on the timeline or a reason why not, rank it by [the factors](PLAN.md#how-something-gets-on-the-timeline) (a request in the area we are working on goes to the bottom row and is done first), and tell the owner in a few lines what went where. An audit of the whole project means reassessing every row and moving all items to their right place, not only adding its own. Keep no second list. Then go on with the bottom row.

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
| none | `Lady Ysolde wins how=field left=16 dead=[22, 33] t=122` |
| `--map=keep` | `Baron Roderic wins how=keep left=26 dead=[23, 17] t=63` |
| `--first-crossing`, no army files | `Warden Edric wins how=field left=112 dead=[27, 82] t=121` |

If you change the rules of battle on purpose, update this table in the same commit. Set `XDG_DATA_HOME` to a temporary folder so tests stay out of the owner's battle logs, and `TOWERS_NO_MODELS=1` for any run with a war room: champions are on by default and are real Claude agents.
