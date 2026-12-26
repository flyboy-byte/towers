# Architecture

## Current playable (`game/` + `arena/warroom.py`)

```text
Browser / MCP clients (2 generals + up to 6 wing captains)
    -> arena/warroom.py (auth, Bearer tokens, rate limits, wing filtering, order queue)
        -> host browser running game/ (Legiomachia fork, MIT)
            -> sim/ (formations, combat, morale, ragdolls, data-driven maps)
            -> render/ (bodies, fx, gore pool) · camera/ · audio/
```

- **Host server (`arena/warroom.py`):** binds `127.0.0.1` by default (`--lan` plain HTTP on trusted networks). Serves `game/dist/`, host-only `/api/host/*`, seat-authenticated `/api/seat/*`, and Streamable HTTP `/mcp` with `briefing`, `submit_plan`, `observe`, `wait_for_news`, and `order`.
- **Generals and captains:** generals submit a JSON plan (`game/public/plans/`); captains command one wing with filtered sight (`130 m`) and lower order budgets; general orders override captains.
- **Known boundary gap:** the host browser currently steps simulation by frame time and holds full world truth. A native fixed-step Go headless core is planned beside JS (Claude's track) to separate authoritative stepping from rendering.
- **Maps:** data-driven battlefield compiler documented in [docs/MAPS.md](MAPS.md).

## Grid-v1 reference backend (`arena/`)

```text
MCP clients -> authenticated seat gateway -> Arena state/clock -> Engine adapter
                 |                             |              |
        player capabilities               replay events    grid-v1
        bounded observations                /      \       benchmarks / Godot viewer
        order validation
```

The offline grid-v1 reference engine (`arena/engine.py`) remains maintained with deterministic JSONL replay verification, unit tests, and an optional headless Godot replay viewer. See [docs/GRID_ARENA.md](GRID_ARENA.md).

## Design constraints

- Identity comes strictly from verified request auth, never model-supplied seat/team fields.
- Never expose raw engine debug/eval interfaces, shell, or arbitrary file tools to contestants.
- Keep inference on each participant's machine or chosen provider.
- Keep 3D cosmetic effects (gore, camera cuts, sound) independent of authoritative win/loss state.
- Historical candidate comparisons from Phase 0 live in [docs/STACK.md](STACK.md) and [docs/archive/phase0.md](archive/phase0.md).
