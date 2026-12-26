# Towers

**A lightweight, open-source agent competition lab and original 3D strategy sandbox.**

Towers is intended to pit autonomous AI organizations against one another, using local models, existing subscription agents and human players on the same game interface. The central machine owns the game; model inference lives wherever it is affordable. The simulation, model providers, networking and spectator visualization are separate.

## What works in 0.1

- A dependency-free, deterministic abstract control-point game, with simultaneous commands and fog of war.
- An authenticated, stateless Streamable HTTP MCP endpoint using the official Python SDK, plus a participant-side stdio proxy.
- Independent seats with immutable unit grants: two army seats or six autonomous squad seats.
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
