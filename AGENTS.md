# Towers agent instructions

Start at [the roadmap](docs/ROADMAP.md#foundation-queue), [current handoff](docs/HANDOFF.md), and [contribution workflow](CONTRIBUTING.md#evidence-workflow). If given a task ID or file ownership list, stay inside it.

The owner lifted the Phase 0 no-gameplay gate on **2026-12-26**. The main game is the Godot fight in `fight/` ([README](fight/README.md)), with its war room in `arena/fightroom.py`. The older browser game lives in `game/` (fork of Legiomachia `e3ee9c5`, MIT) with a desktop installer (`game/install.sh`) and LAN/MCP war room in `arena/warroom.py`. See [PLAY_WITH_AGENTS.md](docs/PLAY_WITH_AGENTS.md), [MAPS.md](docs/MAPS.md), and [GRID_ARENA.md](docs/GRID_ARENA.md). Earlier Phase 0 rules live in [docs/archive/phase0.md](docs/archive/phase0.md).

## Priorities

- Towers is a game people should enjoy watching and playing with friends. For design work, explain what the player decides or what the spectator sees.
- Check existing licensed components before building new systems. Preserve lightweight hosting and affordable agent participation.
- Keep proposed features distinct from verified behavior. F-02 (real-screen visual/FPS review) is still the main missing visual evidence.
- Treat architecture docs as hypotheses, not guarantees. Engineer first: read the code and reason to the answer. Don't write bloated test piles or scripts just to prove a point.

## Working rules

- Read `README.md`, `SECURITY.md`, `docs/ARCHITECTURE.md`, and the relevant files before changes.
- Work in small, reviewable commits. Maintainers and agents working for them push straight to `main` (use your own git worktree when another session holds the main checkout); outside contributors open a PR.
- Never expose an underlying engine debug or eval interface to players. Keep authoritative simulation stepping in the host where fairness matters, identity derived from request auth, immutable seat ownership, filtered observations and bounded orders.
- Don't add generic command/file tools. Never use real subscription credentials in tests or commit any tokens. Only spend model usage if the maintainer explicitly asks. Don't publish or contact people outside the requested repo/task.
- Report RAN / READ / INFERRED / UNCHECKED for meaningful claims. Run the existing tests when you change code. Maintain the offline grid-v1 reference backend and deterministic replay verification. Keep 3D rendering cosmetic and optional where practical.
- For imported code/assets, record provenance, version, license and changes. Don't recreate any specific protected game or fictional-world artwork.
- If access fails, finish independent checks, document the precise blocker and mark missing results UNCHECKED. Stop before unapproved spending, credential use or licensing commitments. Do not infer that Linux or an engine failed from a restricted runner.
