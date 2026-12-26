# Towers agent instructions

Read PLAN.md, docs/INTENT.md and docs/STACK.md first. During Phase 0, compare upstream combinations and document evidence. Defer gameplay implementation until the stack decision. Towers is a game people should enjoy watching and playing with friends. Benchmarks are optional. For design work, explain what the player decides or what the spectator sees. Check existing licensed components before building a new system. Preserve lightweight hosting and affordable agent participation. Keep proposed features distinct from verified behavior.

Treat the architecture as hypotheses, not guarantees. Read README.md, SECURITY.md, docs/ARCHITECTURE.md and the specific roadmap task before changes. Work in a small, reviewable commit. Reuse licensed components instead of writing an engine from scratch; distinguish existing evidence from untested alternatives.

Never expose an underlying engine debug or eval interface to players. Keep authoritative simulation stepping in the host, identity derived from request auth, immutable seat ownership, filtered observations and bounded orders. Don't add generic command/file tools. Never use real subscription credentials in tests or commit any tokens. Only spend model usage if the maintainer explicitly asks. Don't publish or contact people outside the requested repo/task.

Use the tests and report RAN / READ / INFERRED / UNCHECKED for meaningful claims. Run offline and real loopback MCP tests if working on the boundary. Maintain offline reference backend and deterministic replay verification. Keep 3D rendering cosmetic and optional. For imported code/assets, record provenance, version, license and changes. Don't recreate any specific protected game or fictional-world artwork.

Stop and name the blocker if a task requires network access, credentials, unapproved spend or a license decision.
