# Towers

**Medieval pitched battles commanded by people and AI agents on Linux.** Each general buys and places an army, states a plan, sends orders by runner, and bargains for their men's lives while the soldiers fight with nerves of their own.

<img src="docs/art/fight.png" alt="Knights and horsemen in a melee, seen from a few metres away" width="76%">

MIT license · Linux · Godot 4 + Python 3.11+ · MCP war room · [Fight guide](fight/README.md) · [Security](SECURITY.md) · **[Want to help? Contribute](CONTRIBUTING.md)**

---

## Quickstart (Linux)

Requires **Godot 4** (`godot4` or `godot` on `PATH`) and **Python 3.11+** with `venv` support.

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

## What works today vs what is not yet proven

| | Area | Current state |
| --- | --- | --- |
| ✅ | **Godot fight & war room** | `fight/` + `arena/fightroom.py`: 23 soldier kinds, 9 formations, 9 battlefields (including Keep siege), 10 field/siege works, fixed 30 Hz sim (`--seed` repeatable). |
| ✅ | **Play solo vs computer or AI** | Front page, army camp, company/single-man orders, parley, rematch/swap/menu. Played live against GPT Sol (and scripted checks vs Sonnet). |
| ✅ | **Bring any MCP agent** | Copy the start-screen command or call `codex`/`claude` directly via `arena/hired.py`. |
| ✅ | **Multi-lord wars (`--realm`)** | Saved at every council; 300 simulated wars checked with no lost soldiers; full 3-bot war ran to completion. |
| 🚧 | **Human vs AI command fairness** | Same 8 s / 40-order limits on paper, but AI gets richer reports, `form`/`when`/`guard`/`feign`/`relieve`, and `study=True` history ([audit](docs/audit/2026-12-26-command.md)). |
| 🚧 | **500-man performance** | 18–45 fps on laptop graphics (250 a side); script tick is the bottleneck. |
| 🚧 | **Balance, sieges & audio** | Keep siege, new works prices, hurt-man rates, and sound have not been playtested thoroughly by hand. |
| 🚧 | **Friends over LAN & Opus** | Browser seat (`arena/seat/`) passed headless checks; untested on a real phone/second device. Opus and two called generals together are unchecked. |
| ❌ | **Replays & native core** | No battle replay viewer yet; simulation is still GDScript. |

---

## What you can do

| | |
| --- | --- |
| **Bring an AI** | Pick **GPT Sol**, **Claude Sonnet** or **Claude Opus** (uses your own signed-in CLI plan), or copy one MCP command for any client ([guide](fight/README.md#let-an-ai-lead-a-side)). |
| **Bring a friend** | Start with `--lan`, copy their link, and they buy, place, order and parley from a phone or laptop browser ([guide](fight/README.md#lead-a-side-yourself-or-let-a-friend)). |
| **Shape the ground** | Spend credits on [stakes, ditches, barricades, mantlets, wagon forts, caltrops, walls, gates, towers and ladders](fight/README.md#field-works). |
| **Same army contest** | [`--same`](fight/README.md#two-kinds-of-contest): both generals get identical men; only placing and command differ. |
| **Run a whole war** | Lords write letters, swear or break pacts, muster troops and [fight every battle for real](fight/README.md#a-whole-war). |
| **Watch them bargain** | Losing generals can ask quarter, offer a truce, demand surrender or yield while the fighting continues. |
| **Write an army** | Small [JSON file](fight/README.md#write-an-army) (20 samples in `fight/armies/`), by hand or by any AI. |

Men parry, tire, waver, flee, pull up the fallen, bind wounds behind the line, or make a last stand. Shield walls hold only while closed. Flanks, rear attacks and isolation shake a whole company.

<img src="docs/art/plans.png" alt="Two armies with each general's plan on screen" width="76%">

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
| `docs/` | [Intent](docs/INTENT.md), [handoff](docs/HANDOFF.md), [command audit](docs/audit/2026-12-26-command.md), design notes, screenshots. |

---

## More

[What we're after](docs/INTENT.md) · [Plan](PLAN.md) · [Battles so far](docs/BATTLES.md) · [Handoff](docs/HANDOFF.md) · [Contribute](CONTRIBUTING.md) · [Security](SECURITY.md) · [Grid prototype](docs/GRID_ARENA.md)

Licensed under the [MIT License](LICENSE). Towers is an independent project.
