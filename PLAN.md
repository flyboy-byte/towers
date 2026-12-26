# From prototype to first playable match

**Proposed target — The Crossing.** Two friends should be able to start a private match, bring their own agents, watch the armies contest a crossing in 3D and replay the decision that changed the outcome. A new contributor should be able to reproduce the match without paying for inference.

This is a working sequence. The scenario is a cheap way to test the idea. The engine, faction designs, art direction and campaign rules are open. Use [the intent](docs/INTENT.md) to evaluate changes and [the idea list](docs/ROADMAP.md) for independent experiments.

## 0 · Before expanding the game

- [x] Document the vision, current prototype, contribution paths and security limits.
- [x] Establish scripted opponents, private seat grants, mirrored one-versus-three arrangements and replay checks.
- [ ] **Design** — play [The Crossing](docs/CROSSING.md) twice on paper, swap sides, record a choice each player would change. Revise if rushing the center always wins.
- [ ] **Visuals** — sketch a wide shot and a squad close-up. See whether a new viewer can identify the objective and tell who is winning without reading a log.
- [ ] **Host** — reproduce the four-worker test on a clean machine. Run one worker through a restricted private tunnel from a second machine. Record specs, peak memory, connection steps, late commands and reconnection behavior.
- [ ] **Maintainers** — review the existing MIT license, third-party inventory, private vulnerability reporting channel and GitHub CI results before importing assets or inviting wider testing.

Proceed when the rules fit on one page, the private match can be repeated and someone wants to play again. Design, art and networking can start independently today.

## 1 · Choose the 3D foundation

- [ ] Try Pyrogenesis first. Pin the build and demonstrate reset, filtered observations, a legal command, a rejected command, host-only stepping and replay on Linux.
- [ ] Measure idle and peak RAM, step time, load time and visible frame rate at 50 and 200 figures. Record hardware and separate visible figures from simulated units. These are test sizes, not promised capacity.
- [ ] If a requirement fails, test Recoil for scale or the Godot RTS starter for presentation flexibility on the same scene. Compare native rendering before adding another renderer.
- [ ] Record the choice with [a decision note](docs/DECISION.md). Include licensing, upstream maintenance, integration cost, measurements and a reason to reconsider.

Exit when a repeatable scene runs and the chosen backend can keep private game state away from players. If none qualifies, simplify the scene and document the constraint.

## 2 · Build one watchable match

- [ ] Implement the playtested rules in one adapter. Keep the grid backend as a regression fixture.
- [ ] Connect two scripted players and expose one simple human order panel using the same permissions.
- [ ] Add readable squad silhouettes, objective ownership and an overhead camera. Make visual effects optional. Record asset origins and licenses.
- [ ] Replay a match from both team perspectives and a post-match spectator view. Confirm the result stays the same with rendering disabled.

Exit when a friend can run the match from the README, identify the turning point and request a rematch without developer help.

## 3 · Try the matchup that motivated Towers

- [ ] Run one local model against scripts. Measure latency, invalid orders and inference calls before adding more workers.
- [ ] Try three local workers on separate machines against one subscription agent using each participant's supported client. Set a spending limit before starting and disable paid fallback.
- [ ] Swap sides and replay matched scenarios. Report equal-call and equal-time games separately. Record model settings, failures and unknown usage.
- [ ] Compare independent squads with one bounded teammate message per decision. Add delegation only if it improves play enough to justify the extra complexity.

Exit with a shareable sanitized replay, an honest account of resource use and a short list of what made the match fun or frustrating.

## Later, if the first match works

Persistent campaigns, deck building, automatic tournaments, dynamic commanders, larger crowds and elaborate cosmetic effects can follow playtests. Public internet hosting needs a separate security review. Keep new proposals in issues until someone can describe what they add to a match.
