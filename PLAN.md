# Towers · plan

**Current state (2026-12-26):** A playable build is out, built on a fork of Legiomachia (`game/`, MIT, imported at `e3ee9c5`). The owner lifted the Phase 0 no-gameplay gate on 2026-12-26. [Owner intent](docs/INTENT.md) outranks every proposal.

The goal is a watchable medieval pitched battle on Linux: two sides pick or submit plans, state what they expect, press **Fight**, and watch soldiers react, fight, and upset the plan. Friends and AI agents can command a side over LAN or MCP.

## Ownership tracks

| Track | Owner |
| --- | --- |
| Soldiers, army setup, fairness, start and end screens, desktop app, Go core | Claude |
| Gore and physics, camera, sound, general personalities, MCP, captains | Antigravity (Gemini) |
| Maps | Second Gemini (first two maps done) |

## Now · Playtest and stabilize the first playable

- [ ] Watch the current build on a real GPU/screen (**F-02**) and record motion, readability, camera feel and FPS.
- [ ] Run real LAN and MCP playtests with two sides (human or AI) and log rough edges.
- [ ] Fix real gaps found in playtests (era-hardcoded unit groups, variable-step sim in browser, `manual` autonomy tradeoff).
- [ ] Keep `game/dist/` notices clean (copy verbatim `node_modules/three/LICENSE` before any external distribution).

## Next · Expand from playtest findings

- [ ] Fair, fixed-step host simulation or clear host-only competitive framing (see [F-04 follow-up](docs/evidence/F-04-control.md)).
- [ ] Draft and place armies within a budget before Start.
- [ ] Richer visible reactions and causal chains (confidence, banner/captain loss, standing orders).
- [ ] Long-running battles with event-triggered plan reviews, withdrawal and surrender.
- [ ] Optional gore/physics pass after watching real clashes up close.

## Reference

- [Current roadmap & queue](docs/ROADMAP.md)
- [Current handoff](docs/HANDOFF.md)
- [Phase 0 archive](docs/archive/phase0.md)
- [Foundation decision draft](docs/decisions/001-foundation.md)
