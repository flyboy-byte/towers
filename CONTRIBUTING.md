# Contributing to Towers

Welcome! A contribution can be a small design note, balance test, bug fix, asset contribution, engine integration, benchmark or documentation improvement.

1. Pick a task in docs/ROADMAP.md or discuss a small proposal via a GitHub issue.
2. Branch from main; keep the change focused. A design-only PR is valid without Python experience.
3. State what was actually tested versus read/inferred; document failures, tradeoffs, and external asset provenance.
4. Run `python -m unittest discover -s tests -v`. If modifying the MCP boundary, install the network extra and ensure the integration test is not skipped. If modifying the viewer, run its headless smoke test using an offline replay.
5. Open a PR. Do not put credentials, personal addresses, raw private model prompts, or paid/inference logs into the repository. Do not test against another person's machine without explicit permission.
6. Discuss dependencies, licensing and security changes before merging. Keep unit grants and filtered observations enforced server-side.

A suggested cousin-friendly starting point is T-03 or T-04. Design in plain Markdown or use Blender for original models; list asset licenses and sources. Don't need to know anything about the networking code. Maintain separate original rule proposals so rejected designs don't break the system.

Automated agents: no broad file access or secrets are required for contributions. Use fresh generated tokens confined to temporary test directories.
