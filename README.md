# Towers

**Medieval pitched battles commanded by people and AI agents on Linux.** Each general buys and places an army, states a plan, sends orders by runner, and bargains for their men's lives while the soldiers fight with nerves of their own.

<img src="docs/art/fight.png" alt="A battle being led: companies and six orders on the left, the fight in the open field, an alert naming company 6" width="76%">

MIT license · Linux · Godot 4 + Python 3.11+ · MCP war room · [Fight guide](fight/README.md) · [Security](SECURITY.md) · **[Want to help? Contribute](CONTRIBUTING.md)**

---

## Current focus

[Catch up in two minutes](PLAN.md) · [Why this battle matters](docs/VISION.md) · [What contributors can change](docs/DIRECTIONS.md)

Plan an army, watch another mind surprise you and make a correction that matters. Right now we are working on command and formation movement. Distribution polish and new local-model experiments can wait.

## Just play

The [latest release](https://github.com/flyboy-byte/towers/releases/latest) has a **Linux download** (unpack, run `./towers`) and a signed **Android app**. Both are the battle against the computer, with nothing else to install. The Android app has not been tried on a real phone yet.

## Quickstart (Linux)

The whole game, with AI generals, friends and wars. Requires **Godot 4** (`godot4` or `godot` on `PATH`) and **Python 3.11+** with `venv` support.

```sh
git clone https://github.com/flyboy-byte/towers && cd towers
fight/install.sh
```

Open **Towers** from your app menu or run `~/.local/bin/towers`. Keep the checkout where it is; rerun `fight/install.sh` after updating, or run `fight/install.sh --remove` to uninstall. You can also launch directly with `fight/run.sh`.

```sh
towers --same          # both sides get identical men; only placing and command differ
towers --credits 1500  # start with a bigger purse (200 to 5000)
towers --lan           # friends/agents on a trusted private network (plain HTTP)
towers --realm 4       # 2- to 4-lord campaign with letters, pacts and real battles
towers --resume        # continue the saved campaign
```

Headless quick run (no window, prints `RESULT`, `TALLY`, `STORY`):

```sh
godot --headless --path fight --fixed-fps 30 -- \
  --quick --seed=7 res://armies/wall.json res://armies/hammer.json
```

---

## Where it stands (2027-01-02)

It runs, and much of it is new. The screen, the mouse, the orders and the marching were reworked on 1 January for release 0.3.0: checked by scripts, pictures and helpers clicking through whole battles, hardly played by people yet. Full table: [the plan](PLAN.md#behind-us), [where to look hardest](docs/audit/2027-01-02-release-0.3.0.md).

| | |
| --- | --- |
| **Built** | 23 soldier kinds, 9 formations, 9 battlefields with a keep siege, field and siege works, repeatable fixed-step battles; hand controls, surrender and exchange, the First Crossing duel with secret plans; AI generals over MCP, with optional AI wing captains; three-round rivalries; short wars of 2 to 4 lords where you command or watch each battle |
| **Command line only** | Challenge files, match records and headless replay, comparison report |
| **Next** | Clever plans that pay, a more convincing clash, longer battles; challenges inside the game |
| **Not proven** | Balance, sound, large armies on screen (size undecided), a real phone or second computer, several real AI models at once |

---

## What you can do

| | |
| --- | --- |
| **Bring an AI** | Pick **GPT Sol**, **Claude Sonnet** or **Claude Opus** (uses your own signed-in CLI plan), or **An AI I connect** for any MCP client or local model ([guide](fight/README.md#let-an-ai-lead-a-side)). |
| **Bring a friend** | Start with `--lan`, copy their link, and they buy, place, order and parley from a phone or laptop browser ([guide](fight/README.md#lead-a-side-yourself-or-let-a-friend)). |
| **Shape the ground** | Spend credits on [stakes, ditches, barricades, mantlets, wagon forts, caltrops, walls, gates, towers and ladders](fight/README.md#field-works). |
| **Same army contest** | [`--same`](fight/README.md#two-kinds-of-contest): both generals get identical men; only placing and command differ. |
| **Fight First Crossing** | A [preset duel](fight/README.md#first-crossing): secret plans, a short reveal, and a prediction checked at the end. |
| **Run a whole war** | Lords write letters, swear or break pacts, muster troops and [fight every battle for real](fight/README.md#a-whole-war). |
| **Watch them bargain** | Losing generals can ask quarter, offer a truce, demand surrender or yield while the fighting continues. |
| **Write an army** | Small [JSON file](fight/README.md#write-an-army) (20 samples in `fight/armies/`), by hand or by any AI. |

Men parry, tire, waver, flee, pull up the fallen, bind wounds behind the line, or make a last stand. Shield walls hold only while closed. Flanks, rear attacks and isolation shake a whole company.

<img src="docs/art/chronicle.png" alt="The end of a battle: an open book with an ink map of the field and the turning points" width="76%">

<img src="docs/art/realm.png" alt="The war map" width="76%">

---

## How it fits together

```text
  Human (fight/)  ──┐
  Friend (/seat/) ──┼──►  arena/fightroom.py (MCP + HTTP, port 8020)  ◄── AI agent (/mcp)
  Called CLI AI   ──┘            │                                         (codex / claude)
                                 ▼
                    fight/fight.gd (Godot 4, 30 Hz fixed tick)
                    local logs: ~/.local/share/towers-saves/
```

> [!WARNING]
> **Plain HTTP on `--lan`.** Use `--lan` only on a trusted private network. Calling GPT Sol, Claude Sonnet or Claude Opus starts your own signed-in `codex` or `claude` CLI locally (using your plan) with only Towers MCP tools enabled. Battle logs stay on disk at `~/.local/share/towers-saves/battles/`; delete them anytime. See [SECURITY.md](SECURITY.md).

---

## Repository layout

| Path | What lives there |
| --- | --- |
| `fight/` | Main game (Godot 4): combat, terrain, works, UI, 20 sample armies, `install.sh`, `run.sh`. |
| `arena/` | Python war room: MCP server, `fightroom.py`, `realmroom.py`, `guide.py`, `hired.py`, `journal.py`, browser seat UI (`seat/`). |
| `game/` | Older browser version (fork of [Legiomachia](https://github.com/reki2000/legiomachia), MIT; changes in [game/UPSTREAM.md](game/UPSTREAM.md)). Playable with `game/play.sh`; gets no new features. |
| `tests/` | Python unit tests (`python3 -m unittest discover -s tests`). |
| `docs/` | [Intent](docs/INTENT.md), [backlog](docs/BACKLOG.md), [architecture](docs/ARCHITECTURE.md), audits, screenshots; old plans in `docs/archive/`. |

---

## More

[Why we play](docs/VISION.md) · [Design decisions](docs/DIRECTIONS.md) · [What we're after](docs/INTENT.md) · [Plan](PLAN.md) · [Battles so far](docs/BATTLES.md) · [Backlog](docs/BACKLOG.md) · [Contribute](CONTRIBUTING.md) · [Security](SECURITY.md) · [Grid prototype](docs/GRID_ARENA.md)

Licensed under the [MIT License](LICENSE). Towers is an independent project.
