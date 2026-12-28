# Initial verification (2026-12-26)

> Archived 2026-12-27. Smoke test of the grid prototype on 2026-12-26.

Environment: Python 3.12.16, MCP SDK 1.29.0, HTTPX 0.28.1, Uvicorn 0.52.1, Godot 4.8 stable, Linux workspace. This is a development smoke test, not a security certification or hardware performance study.

## RAN

- `python -m unittest discover -s tests -v`: 15 tests passed, including the real SDK HTTP integration. Tests include participant-side stdio proxy roundtrip, missing/invalid bearer credentials, invalid Origin rejection, red/blue observation separation, enemy and overlapping unit grants, malformed/atomic orders, stale epochs, retries and deterministic replay checking.
- `python -m arena benchmark --seeds 100`: 200 games (both side assignments per seed), 198 baseline wins, 0 randomized-policy wins, 2 draws; 2,866 epochs, 0 model calls, ~0.18 s in this workspace. Grid game only; no inference or 3D rendering in this measurement.
- `python -m arena demo --replay .run/first.jsonl`: deterministic symmetric draw after 7 epochs; `verify-replay` matched all 8 frames.
- `godot --headless --path viewer --quit-after 5 -- "$(pwd)/.run/first.jsonl"`: loaded 8 frames, exit 0. This tests loading, scene creation and scripting in headless mode, not GPU visual quality.
- Manually launched a loopback MCP server with six independent baseline worker processes and separate tokens; all six exited 0 after a completed seven-epoch match; 0 missing-seat timeouts, about 6.46 s elapsed after worker launch.

The SDK emitted a Pydantic forward-reference configuration warning in the stdio proxy smoke test; the authenticated calls completed successfully. Investigate on future SDK upgrades.

## READ

- Official MCP SDK docs and current installed SDK signatures.
- 0 A.D. Release 28 / archived RL interface source and openenv-0ad-bridge README; Recoil headless docs and Godot asset pages. References in REUSE.md.

## INFERRED

- A CPU-only coordinator should be cheap relative to model inference. The modular worker arrangement should allow distribution across a LAN. Measure resource use on actual hosts.
- A sufficiently specialized cheap policy or multi-model architecture may beat a powerful model in constrained scenarios. No evidence of that matchup yet.

## UNCHECKED

- Actual external LAN / Tailscale / WireGuard / SSH setup; cousin participation.
- Ollama model inference or any subscription agent integration; provider entitlement, reasoning configuration, and usage.
- 0 A.D./Recoil install, RL compatibility, game integration, and 3D mass-unit performance; real GPU rendering of viewer.
- Browser/client OAuth and public hosting, denial-of-service hardening, formal audit, dynamic agent hierarchy, campaign/card system.

Re-run tests, inspect tool-level failures and benchmark mirrored side variance before drawing conclusions. The local loopback test is not proof of internet security.
