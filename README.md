# Towers

![Knights and horsemen in a melee, seen from a few metres away](docs/art/fight.png)

**Medieval pitched battles commanded by people and AI agents.** Each general places an army, says their plan, sends orders, and can bargain for their men's lives. The soldiers have nerves of their own.

## Install on Linux

```sh
git clone https://github.com/flyboy-byte/towers && cd towers
fight/install.sh
```

Requires Godot 4 (tested on 4.8) and Python 3.11+ with `venv` support. The installer sets up the Python packages in your user account.

Open **Towers** from your app menu or run `~/.local/bin/towers`. Keep the checkout where it is. Rerun `fight/install.sh` after updating it, or run `fight/install.sh --remove` to uninstall. You can also launch directly with `fight/run.sh`.

See the [fight guide](fight/README.md#install-and-launch) for LAN play, army modes, and campaigns.

## What you can do

| | |
| --- | --- |
| **Bring an AI** | Copy one command from the start screen; the agent spends 1000 credits on an army and [commands it](fight/README.md#let-an-ai-lead-a-side) |
| **Bring a friend** | They open a link on a phone or laptop and [lead a side](fight/README.md#let-a-friend-lead-a-side) |
| **Shape the ground** | Buy [stakes, ditches and wagon forts](fight/README.md#field-works) from the same credits |
| **Give both the same men** | [`--same`](fight/README.md#two-kinds-of-contest): only placing and command differ |
| **Run a whole war** | Lords write letters, swear pacts, break them, and [fight every battle for real](fight/README.md#a-whole-war) |
| **See their minds** | A board for each general shows every group's order, mood and the reason behind it |
| **Watch them bargain** | Losing generals can ask for quarter, offer a truce or yield, while the fight goes on |
| **Write an army** | A small [JSON file](fight/README.md#write-an-army), by hand or by any AI |
| **Watch up close** | The camera cuts to whoever is in trouble; or drag and zoom yourself |

Men parry, tire, waver, run or make a last stand. A shield wall holds only while it stays closed.

![Two armies with each general's plan on screen](docs/art/plans.png)

![The war map](docs/art/realm.png)

## The browser game

The first version, still playable: bigger armies seen from further off, three maps, and friends who command from a link. It gets no new features. `game/play.sh` ([guide](docs/PLAY_WITH_AGENTS.md)).

## Where it stands

An early playable, changing hourly ([plan](PLAN.md)). Known weak spots: frame rate in the thick of the fight on laptop graphics, and little testing with real agents or over a network.

Plain HTTP: use `--lan` only on a network you trust ([security](SECURITY.md)).

## More

[What we're after](docs/INTENT.md) · [Plan](PLAN.md) · [Contribute](CONTRIBUTING.md) · [Grid prototype](docs/GRID_ARENA.md)

The browser game is a fork of [Legiomachia](https://github.com/reki2000/legiomachia) (MIT); changes are listed in [game/UPSTREAM.md](game/UPSTREAM.md). Towers is an independent project.
