# Fight

Two armies placed by whoever wrote them, who can send orders while they fight. Built in Godot to judge the look and feel of the fighting beside `game/`.

```sh
fight/run.sh                                        # the two sample armies
fight/run.sh res://armies/mine.json res://armies/hammer.json
```

Drag to turn, right-drag to move, wheel to zoom, **C** story camera, **1/2/3** speed, **Space** pause, **R** again.

## Write an army

Ask any AI: "Read fight/README.md and write me an army that beats hammer.json." Save it in `fight/armies/`.

```json
{
  "commander": "name over your army",
  "says": "your plan, said aloud",
  "advance_after": 14,
  "orders": {},
  "units": [ {"type": "shield", "group": "centre", "x": 0, "z": 8, "count": 14, "gap": 1.0} ]
}
```

The samples are 50 a side (`big_*.json` are larger). At most 120 men a side, and no lord has more than 10 knights, 24 horse or 24 halberds. `x` runs along the line (-30 to 30, negative is your left), `z` is how far back from the middle (3 to 28). `advance_after` is how long you hold before marching, in seconds from the start (the fight opens at 4).

| type | what it is |
|---|---|
| shield | tower shield, hard to hurt, hits weakly |
| sword | quick, sometimes carries a buckler |
| pike | very long reach, poor when crowded |
| archer | shoots 38 m, fragile |
| halberd | heavy blows that floor men and beat shields |
| horse | fast, a charge floors men; dies on a braced pike line |
| knight | armoured, very hard to kill, his fall shakes everyone near |

Things that decide battles: shields and pikes shoulder to shoulder cover each other, and lose that when the line opens. Nobody can guard three ways. Horse needs a run-up and is weak standing still. Halberds open knights. Fear spreads from men who run.

## Repeat or compare

`-- --seed=7` gives the same land, men and nerves; the seed is printed at the start. Battles still vary a little with frame rate when watched. For fast results with no window, and who did the killing:

```sh
godot --headless --path fight --fixed-fps 30 -- --quick --seed=7 res://armies/wall.json res://armies/hammer.json
```

## Command during the battle

Edit your army file while the fight runs. The game re-reads it every second and your men obey:

```json
"orders": {"knights": "charge", "left": "hold"}
```

Orders: `advance`, `hold`, `charge`, `fall_back`. Name a `group` from your units, or `all`. A routing man stops listening.

All art is made in code here.
