# Roadmap: contribution-sized work

Maintain one vertical slice that is playable and testable. Issues below are proposals, not assigned obligations or promises.

| ID | Area | Deliverable / acceptance test |
|---|---|---|
| T-01 | Engine bridge | Install 0 A.D. Release 28; pin version; demonstrate reset/step/observation loop; document actual commands and results. No omniscient contestant state. |
| T-02 | Engine conformance | Replace grid-specific Arena validation with versioned engine schema; same permissions tests run for grid and a second backend. |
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

Priority: T-01, T-02, T-05, T-06, T-07. Art and rules proposals can proceed independently. Do not begin building a second game engine until the bridge spike is complete. No dependency upgrades, large refactors or extra features hidden inside a focused contribution.
