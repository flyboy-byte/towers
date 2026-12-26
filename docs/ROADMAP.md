# Contribution ideas

> Backlog only. [Phase 0](../PLAN.md) selects the engine and supporting layers before gameplay work.

Follow the [working plan](../PLAN.md) for the proposed sequence. This page lists optional work.

This is a collection of experiments. The team has yet to choose an engine or milestone order. [Start with the vision](INTENT.md).

## Playable and visual experiments

- **T-13 · Replay direction.** Pick a turning point in a recorded game. Sketch a wide shot and a close shot. Ask a viewer what changed without showing them the score.
- **T-14 · A reason to withdraw.** Paper-test two linked battles with a shared roster. Record one situation where saving a squad helped and another where it cost the match.
- **T-15 · Reuse an effect.** Find a compatible licensed animation or particle effect. Try it on one squad, document provenance and compare frame time with it disabled. Verify the replay outcome stays identical.

## Other ways to help

Maintain one vertical slice that is playable and testable. Issues below are proposals, not assigned obligations or promises.

| ID | Area | Deliverable / acceptance test |
|---|---|---|
| T-01 | Engine bridge | Install 0 A.D. Release 28; pin version; demonstrate reset/step/observation loop; document actual commands and results. No omniscient contestant state. |
| T-02 | Engine conformance | Order validation now lives in the engine. Add a versioned engine schema; same permissions tests run for grid and a second backend. |
| T-03 | Design (cousin-friendly) | Propose three original squad types and two objectives with explicit costs/rules and a one-page paper playtest. No coding required. |
| T-04 | Art (cousin-friendly) | Build one original unit silhouette & one terrain set or curate permitted CC0 assets with source manifest. |
| T-05 | Security | Review request identity, seat scope, tunnel docs; add revocation/expiry, cross-seat and malformed-payload tests; no public deployment. |
| T-06 | Local workers | Run baseline plus Ollama on two real Linux machines over tunnels; capture timing, memory and error rates, no secrets. |
| T-07 | Subscription agents | Test documented Codex, Claude Code, Antigravity MCP client settings with manually assigned tokens; no API fallback or provider bypass. |
| T-08 | Swarm | Add scoped teammate mailbox, supervisor delegation contract, centrally budgeted agent registry; test duplicate grants and conflicting orders. |
| T-09 | Rendering | Live authorized spectator adapter and original 3D battle prototype with one engine; replay determinism independent of effects. |
| T-10 | Benchmark | Paired seeds, map holdouts, metrics schema, decision cap, invalid/timeout logs, baseline ladder; generate result from replay. |
| T-11 | Strategy | Draft/roster/campaign prototype as data-driven rules; human playtest and unit balance tests. |
| T-12 | Infra | Match lifecycle queue, node health and per-match isolation; run on low-resource hardware and record actual measurements. |
