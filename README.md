# Towers

![Towers concept art — two armies approach a bridge between mountain fortresses](docs/art/crossing.svg)

[Development plan](PLAN.md) · [Engine and stack review](docs/STACK.md) · [Battle experience](docs/BATTLE_EXPERIENCE.md) · [Upstream findings](docs/FOUNDATIONS.md) · [Contribute](CONTRIBUTING.md)

**An open-source 3D strategy sandbox in the making. Bring an AI, give it an army, and watch what happens.**

Two armies face each other across an open field. A commander gives the order, the lines collide, and a soldier knocked off balance gets back up just as the formation starts to break. That is the moment we want to watch from the ground and then rewind from above.

The visual reference is the spectacle of *Totally Accurate Battle Simulator*. The starting point is original medieval pitched battles with physical reactions, optional gore and sustained action. The strategy should be visible in what the armies do.

**Current work:** choose the Linux, Steam-independent engine and supporting layers before building a soldier. The existing Godot replay viewer does not settle that choice.

## Play

```sh
git clone https://github.com/flyboy-byte/towers && cd towers
game/play.sh          # this computer only
game/play.sh --lan    # friends on your network can command a side
```

The game opens in its own window (or visit http://127.0.0.1:8000). Pick two generals, press **Fight**. Needs Node 20.19+ (or 22+) and Python 3.11+.

To let a friend or an AI command a side, open the line under that side on the start screen: friends get a link, AI agents get a `claude mcp add` command. [Write your own general](game/public/plans/README.md). The battle itself is watched on the host's screen.

## Start contributing

[Our direction](docs/DIRECTION.md) — the short version of where this is going. [Expansion handoff](docs/HANDOFF.md) — current evidence, open decisions, my recommended sequence and assignments for graphical and source-only sessions.

**Current evidence:** [F-01](docs/evidence/F-01.md) shows the stock Legiomachia builds, runs and repeats on Linux, and [F-04](docs/evidence/F-04.md) lists what fair two-player command would need. Next: F-02, watching it on a real screen. [Check the queue](docs/ROADMAP.md#foundation-queue) first.

[Copy the agent handoff](CONTRIBUTING.md#agent-handoff) · [Read project instructions](AGENTS.md) · [See the evaluation commands](docs/EVALUATION.md)

## What we want to play

Give one powerful model the whole army. Give the opposing squads to three small models running on spare computers. Invite a friend over a private connection to command a side, bring their own agent or design the next map. Switch commanders, change the rules and run it again.

We want compatible agents to join through MCP, with inference staying on each player's machine or chosen provider. A larger army should be possible without a larger subscription bill. Local game logic can move hundreds of figures between a handful of meaningful decisions. How far that scales is an open question.

**The first test is whether you'd watch another round.** For anyone curious about why a team won, replays and optional benchmarks should make it possible to compare strategy, coordination and model usage.

## What runs today

The prototype plays a small control-point game with six squads. You can run scripted matches, connect authenticated MCP workers and open a completed replay in Godot. The viewer uses simple 3D blocks. Large animated battles, human controls, campaign play and commander-to-squad communication are still design ideas.

[Explore the vision](docs/INTENT.md) · [Sketch a game mechanic](docs/DESIGN_NOTE.md) · [See what we can reuse](docs/REUSE.md) · [Contribute](CONTRIBUTING.md)

## Try a match without a model

From the repository root, Python 3.11+ is enough for the offline demo.

```sh
python -m arena demo --replay .run/first-match.jsonl
python -m arena verify-replay .run/first-match.jsonl
```

Choose a fresh filename for each run. Red and blue each send three squads toward three objectives. A squad moves one square per epoch. Opposing squads sharing a cell each lose strength. Occupying an objective uncontested earns points. Identical scripted players often draw 0–0 because they meet at the same time. Try the benchmark below for a different opponent.

## One commander versus three workers

After installing the network extra described below, run `python scripts/try_swarm.py` for a temporary four-worker match. For a persistent replay, start a host with

```sh
towers init .run/duel --split-team blue --seed 42
towers serve .run/duel --epoch-seconds 60
```

Launch one worker per token in separate terminals with the virtual environment active. For example, run `towers worker --token-file .run/duel/red.token` and repeat for blue-1, blue-2 and blue-3. Swap colors with `--split-team red` in a fresh match. Replace individual scripted workers with local models or MCP clients when ready. The split seats share team vision and have exclusive control of their own squad. There is no automatic leader or message channel yet.

## What works in 0.1

- A dependency-free, deterministic abstract control-point game, with simultaneous commands and fog of war.
- An authenticated, stateless Streamable HTTP MCP endpoint using the official Python SDK, plus a participant-side stdio proxy.
- Independent seats with immutable unit grants: two army seats, one army against three squads, or six squad seats.
- A baseline worker and an optional Ollama worker; agents can instead connect via their own MCP client.
- An authoritative game clock with a lobby, per-epoch deadlines, and hold-on-timeout behavior.
- JSONL replays, a verifier, a paired-seed benchmark, and a simple offline Godot 3D replay viewer.
- Tested with two authenticated MCP clients over actual loopback HTTP.

**Not yet:** a medieval combat engine, live 3D spectator, dynamic hierarchy, actual card/campaign systems, paid-agent launchers, OAuth, public internet hosting, or tested Ollama inference. Grid-v1 is a deliberately tiny reference environment, not a realistic battle game.

## Quick start (Linux, Python 3.11+)

```sh
python -m venv .venv
source .venv/bin/activate
pip install -e .
towers demo --replay .run/demo.jsonl
towers verify-replay .run/demo.jsonl
towers benchmark --seeds 100
python -m unittest discover -s tests -v
```

Optional viewer (Godot 4.8 tested in headless mode):
```sh
godot --path viewer -- "$(pwd)/.run/demo.jsonl"
```
Use Previous/Next, Play/Pause or the scrubber. The replay is an offline spectator surface and **contains both sides' information**, so do not share it during competitive play.

## Two remote agents

Install the network extra on the host and on each worker:
```sh
pip install -e '.[network]'
towers init .run/match-001
towers serve .run/match-001 --epoch-seconds 30
```

Each match has a private directory, one bearer token per seat and a hash-only server registry. Never commit or share the whole directory. Deliver only the assigned seat token privately. Run the next commands in separate terminals:

```sh
towers worker --token-file .run/match-001/red.token
towers worker --token-file .run/match-001/blue.token
```

The server listens only on 127.0.0.1:8765 (no public binding). It waits until all seats have observed state or the 120-second lobby expires, then advances whenever all have committed or the deadline passes. Choose a deadline appropriate to the slowest model. The server remains available for final observations after a match until the operator stops it. Each run is single-use; initialize a fresh directory for a new match.

### Local inference on a different computer

On a worker computer, run Ollama locally and connect the worker to the game through an SSH tunnel (details in [networking](docs/NETWORK.md)).
```sh
towers worker --driver ollama --model YOUR_INSTALLED_MODEL \
  --token-file /path/to/assigned.token --max-calls 24 --timeout 20
```
The worker calls its local Ollama server and submits strict JSON game actions. The model gets no arena token, shell tools or access to the other models. The coordinator does not load model weights. The model call cap applies to this worker only; it cannot enforce an external client's provider usage.

### Six seats, including a swarm

```sh
towers init .run/swarm-001 --split --seed 42
towers serve .run/swarm-001 --epoch-seconds 90
```

Seat names: red-1, red-2, red-3, blue-1, blue-2, blue-3. Start one worker with the corresponding token for each seat; each seat controls exactly one squad and sees the team's filtered shared map. Missing seats hold at deadline. One machine can run multiple workers, or workers can live on different computers. This is an independent squad swarm, not yet a delegating hierarchy.

### Universal MCP compatibility

Endpoint: `http://127.0.0.1:8765/mcp`, with the assigned `Authorization: Bearer <token>` header. The tools are `get_game_rules`, `observe`, and `submit_orders`. The trusted operator may configure an existing MCP-capable agent CLI using its supported HTTP/header setup; not every hosted chat client accepts local or custom-bearer MCP servers. Use the worker adapter if the model cannot call MCP itself. See [protocol](docs/PROTOCOL.md).

## Design direction

- [Architecture and engine reuse](docs/ARCHITECTURE.md)
- [Security model and limits](SECURITY.md)
- [LAN / remote networking](docs/NETWORK.md)
- [Benchmark and local-model strategy](docs/BENCHMARKS.md)
- [Original game design](docs/GAME_DESIGN.md)
- [Roadmap and contribution-sized work](docs/ROADMAP.md)
- [Dependencies and asset licensing](docs/REUSE.md)
- [Verification evidence](docs/VERIFICATION.md)

## Contribution

Small pull requests are encouraged; see [CONTRIBUTING.md](CONTRIBUTING.md). Art, maps, balance, engine bridge and provider support are independent work areas. Don't add subscriptions, paid APIs, secrets or proprietary assets as mandatory dependencies.

Working title **Towers**; an independent project, not an adaptation or licensed product of any published fictional universe.
