# Towers

@AGENTS.md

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
| none | `Lady Ysolde wins how=field left=14 dead=[24, 30] t=117` |
| `--map=keep` | `Baron Roderic wins how=keep left=27 dead=[26, 16] t=64` |
| `--first-crossing`, no army files | `Warden Edric wins how=field left=97 dead=[38, 81] t=127` |

If you change the rules of battle on purpose, update this table in the same commit. Set `XDG_DATA_HOME` to a temporary folder so tests stay out of the owner's battle logs, and `TOWERS_NO_MODELS=1` for any run with a war room: champions are on by default and are real Claude agents.
