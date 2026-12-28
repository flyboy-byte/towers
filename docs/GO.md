# The Go battle core

A native core that runs a battle with no viewer, in `go/`. Parked: the game is the Godot fight in `fight/`; this was built beside the older browser game.

```sh
cd go
go run . -bench 600 -seed 7    # one battle, timing and digest
go run .                       # JSON lines on stdin: start, order, run, snapshot, quit
```

`{"cmd":"start","seed":7,"realtime":true}` makes the battle advance on its own at 60 ticks a second, whether or not anyone is watching.

## Has

Mirrored europe-mid field army, orders by company with a runner delay, melee, crossbows, spears against horse, morale and routing, victory, repeatable runs (same seed, same digest, checked on one machine).

## Missing before it can replace anything

Formations and facing, pathfinding and terrain, real projectiles, captains, banners and generals, stamina, the other maps, plans, and a viewer. Damage and morale numbers are tuned by eye, not matched to JavaScript.

## Speed, 2026-12-26, this laptop

| | men | ms per tick |
|---|---|---|
| Go core | 684 | about 0.6 |
| JavaScript (`game/tools/bench.mjs field S`) | 587 | about 2.1 |

Not a fair comparison: the Go core does much less work per man. It shows headroom, not a measured speed-up.
