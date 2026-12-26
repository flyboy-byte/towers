# Architecture / design constraints

```text
MCP clients -> authenticated seat gateway -> Arena state/clock -> Engine adapter
                 |                             |              |
        player capabilities               replay events    grid-v1 now
        bounded observations                /      \       Pyrogenesis candidate
        order validation             benchmarks    viewer  Recoil candidate
```

The host owns an authoritative, deterministic clock. Actors do not control time; a decision may commit a batch exactly once. An omitted action holds. All input is validated before mutation. The game exposes filtered observations, not engine internals. MCP is for coarse decisions, not per-frame motion.

Reference backend `arena/engine.py` implements a narrow Engine protocol. The current Arena assumes grid-v1 action schema, state unit grants and action validation; it is a starting seam, **not a drop-in arbitrary-game abstraction yet**. Before adopting a second backend, version typed schemas per environment and delegate environment-specific legal action validation while retaining authorization, time limits and logging in the common layer.

## Existing foundations to investigate

Pyrogenesis (0 A.D.) is the primary 3D engine candidate: mature ancient-world art/animations, gameplay JavaScript, C++ engine, formations, pathfinding, and an RL HTTP interface in source. 0 A.D. Release 28 published February 18, 2026. The openenv-0ad-bridge proof of concept can drive this interface, but its omniscient snapshots must not become contestant observations. Inspect current engine version and adapter compatibility; use loopback-only engine bridge, authoritative stepping, ensure replay parity. A proper mod should create original asymmetric scenarios (mirrored for benchmarks), not recreate a protected game.

Recoil is the alternate for much larger unit counts. Its docs explicitly support headless simulation/replay analysis; Lua bridge needs development and benchmark validation. Do not implement both initially.

Godot 4 is an optional spectator/client and art prototyping tool, not a second authoritative simulation running in parallel. The current viewer uses its native scene graph, mesh primitives, camera and UI; no custom rendering engine. It reads completed grid-v1 JSONL replays. If Pyrogenesis visuals satisfy the game later, prefer its renderer over rebuilding it in Godot. If a new visual layer is eventually needed, consume event snapshots, never run a competing simulation.

## Agent topology

Version 0.1 partitions units statically. A future hierarchy needs a delegation transaction (parent retains or transfers exclusive write authority), role-bound observation levels, teammate message caps, event subscriptions, budgets, dynamic membership, and a conflict policy. Parent recommendations are advisory until accepted by the authorized seat. Never allow two actors to control one unit simultaneously without an explicit arbitration rule. Only the trusted scheduler can grant new agent slots.

Keep agent identity/credentials independent of model names. A coordinator launches the provider clients on the participants' own machines, measures what usage they expose, and passes only game data. The MCP server shouldn't launch arbitrary subprocesses or use subscription OAuth tokens. A local model worker can execute one call per decision; future optimizations include short observations, delta updates, policy caching, event-based wakeup, bounded summaries, and local rule policies between LLM decisions.

## Data and scaling

Reference engine is tiny and CPU-only. Simulation state is in RAM; JSONL is append-only by design (not tamper-proof); no database required. Eventually use SQLite for match metadata, ratings, and aggregate metrics, with artifacts stored separately. Run multiple isolated matches only after benchmarking CPU/memory; no heavy cluster/Kubernetes required. Separate the control plane, optional visualization, and inference.

## Extension interface targets

EngineAdapter: reset(seed, scenario), observe(seat), legal_actions(seat), validate_batch, step(all_orders), snapshot, terminal, replay, describe_capabilities. ProviderWorker: start, obtain_observation, propose_batch, submit, record_usage, cancel. MatchOrchestrator: register seats, authenticate grants, schedule, aggregate orders, score, produce releaseable replay. Version these contracts and add conformance tests before accepting another engine.
