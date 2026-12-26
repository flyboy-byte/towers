# Towers roadmap

[PLAN.md](../PLAN.md) defines the phase gates. This queue defines the next individual contributions. The [battle experience](BATTLE_EXPERIENCE.md) describes what players should see.

## Foundation queue

[Expansion handoff](HANDOFF.md) · F-02 is the next missing observation. A separately assigned F-04 follow-up can examine control boundaries without a graphical session. F-06 remains proposed.

Use one ID per contribution. Check the evidence directory and open PRs before starting. An unchecked box means the evidence has yet to be accepted. A failed experiment can satisfy a task when it identifies a reproducible limitation.

- [ ] **F-01 · Linux baseline** — report submitted. Follow [the pinned stock commands](EVALUATION.md) in an isolated checkout. Record exact revisions, environment, dependency installation, test and build results, and two same-seed medieval field runs. Compare outcomes separately from timing. Check offline startup if possible. Deliver `docs/evidence/F-01.md`. Stop before modifying upstream or writing an adapter. [Report ready for review](evidence/F-01.md).
- [ ] **F-02 · Spectator and placement review** — follows F-01 or an independently working stock installation. Use [both views and placement checks](BATTLE_EXPERIENCE.md). Report what a player can place, what happens on Start and which reactions occur before a fall. Record camera, scene, timestamps and observed limitations in `docs/evidence/F-02.md`. Needs a graphical session. A friend can do this without coding.
- [ ] **F-03 · Distribution audit** — independent of F-01. Check the pinned candidate's code, required assets, dependency licenses, clean Linux build and runtime services separately. Cite exact paths and unresolved rights in `docs/evidence/F-03.md`. No asset imports. [Report ready for review](evidence/F-03.md).
- [ ] **F-04 · Command fairness** — independent source audit. Trace two mirrored player orders from submission to application, replacement and cancellation. Examine team-specific automation, observation boundaries and replay timing. Give source locations and concrete failure cases in `docs/evidence/F-04.md`. No bridge implementation.
- [ ] **F-05 · Focused comparison** — use a gap in F-01–04 to pick one competing stock demo from [the stack review](STACK.md). Evaluate the same gap and record the maintenance tradeoff in `docs/evidence/F-05.md`. Skip with a reason if no comparison is necessary.
- [ ] **F-06 · Decision review** — synthesize accepted findings in `docs/decisions/001-foundation.md` using [the template](DECISION.md). Include unresolved gates, the strongest alternative and reversal criteria. A recommendation stays proposed until the maintainer records the decision. [Proposal ready](decisions/001-foundation.md).

## Later backlog

The T-series below is a pool of ideas. Revisit after F-06. The first planned gameplay milestone is one soldier.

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
