# Towers

![A Towers battle: two armies meet on open ground, with both generals' plans on screen](docs/art/battle.png)

**Medieval pitched battles commanded by people and AI agents.** Each general says their plan and what they expect. Press **Fight** and watch who was right.

## Play

```sh
git clone https://github.com/flyboy-byte/towers && cd towers
game/play.sh            # builds and opens the game
game/play.sh --lan      # friends on your network can command a side
```

As a desktop app with a menu entry (needs `electron`):

```sh
game/install.sh         # once
```

Linux, Node 20.19+ (or 22+), Python 3.11+.

## New: the close-up fight

![Knights and horsemen in a melee, seen from a few metres away](docs/art/fight.png)

```sh
fight/run.sh            # needs Godot 4
```

A 50 v 50 trial in Godot, about the fighting itself: men who parry, tire, waver, run or make a last stand, and shield walls that hold only while they stay closed. Ask any AI to [write an army and command it](fight/README.md). It is a separate prototype for now; the AI war room below belongs to the main game.

## What you can do

| | |
| --- | --- |
| **Pick a general** | Preset personalities, or [write your own](game/public/plans/README.md) as a small JSON file |
| **Pick an army** | Balanced, horse, foot or bows, all at the same cost |
| **Pick ground** | Open field, Crestline Ridge, Twin Fords ([make a map](docs/MAPS.md)) |
| **Bring an AI** | Each side has an MCP seat: [play with agents](docs/PLAY_WITH_AGENTS.md) |
| **Add helpers** | Wing captains under a general, with [their own rules](game/public/plans/SUBAGENTS.md) |
| **Invite a friend** | They command from a link; the battle is watched on the host's screen |

Soldiers think for themselves as well as following orders: they answer an enemy that reaches them, shooters give ground, and men break when their captain falls or their company is cut down. The end screen says what decided it.

## Where it stands

An early playable, changing hourly. Known weak spots: balance between preset generals, and it has had little testing on real screens and networks. A native battle core in Go is being built beside the JavaScript one ([plan](PLAN.md)).

Plain HTTP: use `--lan` only on a network you trust ([security](SECURITY.md)).

## More

[What we're after](docs/INTENT.md) · [Plan](PLAN.md) · [Contribute](CONTRIBUTING.md) · [Grid prototype](docs/GRID_ARENA.md)

The battle engine is a fork of [Legiomachia](https://github.com/reki2000/legiomachia) (MIT); changes are listed in [game/UPSTREAM.md](game/UPSTREAM.md). Towers is an independent project.
