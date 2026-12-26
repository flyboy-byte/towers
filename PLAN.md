# Towers · development plan

**Current evidence:** [Upstream source audit](docs/FOUNDATIONS.md) · [Evaluation sheet](docs/EVALUATION.md). The first research pass found an integrated simulator. Verify its stock Linux build before making an engine decision.
**Current phase — choose the foundation. No gameplay implementation yet.** Read [owner intent](docs/INTENT.md) and [the stack comparison](docs/STACK.md) first. This plan supersedes earlier sequencing in design notes. The grid, Godot replay viewer and Crossing sketch are existing experiments. None selects the production engine or game rules.

The goal is a long, watchable medieval pitched battle on Linux. Set a budget, let rival agents assemble and arrange armies, then watch individual soldiers move, collide, stumble and fight. A friend can eventually watch, coach, or command. A good match should invite a rematch before anyone asks for statistics.

## 0 · Decide what to build on

- [ ] **0A · Define the comparison.** Record target Linux hardware, lowest acceptable frame rate, desired match duration, simultaneous figures and who hosts. Distinguish 400 visible figures from 400 fully simulated bodies. Record assumptions when hardware is unknown.
- [ ] **0B · Inventory upstream projects.** Compare existing battle games, moddable RTS simulations and general engines with reusable combat systems. Identify who supplies each [layer](docs/STACK.md). Search for a complete usable game before committing to individual plugins.
- [ ] **0C · Check the hard gates.** Trace build, assets and runtime separately. Verify Linux operation without a Steam login, client or owned game. Check source and redistribution rights for every mandatory component, including sample assets. Record required modifications and upstream maintenance.
- [ ] **0D · Gather evidence.** After desk research, inspect or run unmodified upstream demos on the same machine. Use existing scenes and commands. Record missing demonstrations as unknowns. No Towers soldier, map, bridge or editor work in this phase.
- [ ] **0E · Choose.** Write a [decision record](docs/DECISION.md) with pinned versions, layer owners, costs, runner-up, unresolved risks and reversal criteria. Agree on the engine and supporting stack before opening gameplay work. If the evidence is insufficient, name the single missing comparison and stay here.

**Exit evidence:** a reviewed decision that explains why the chosen combination saves work and still delivers the desired physical interaction. A familiar editor or a large unit count alone cannot settle this.

## 1 · One soldier, after selection

- [ ] Use one legally reusable rig, existing animation clips and a plain test surface. Document the import and scale. No custom character pipeline.
- [ ] Show idle, walk, turn and stop, then apply repeatable test impulses from the same starting pose. Demonstrate a light stagger, recovery, a heavy fall and rest. Reuse the upstream controller where possible.
- [ ] Record close and wide views. Check planted feet, clipping, joint stability and whether impact changes motion while the soldier is alive. Separate cosmetic effects from gameplay consequences.
- [ ] Measure the cost of animation, collision and active physics independently. Repeat resets and check for growing memory or unstable motion.

**Exit:** a contributor can reproduce the same sequence on Linux. If acceptable movement requires replacing the upstream animation or physics stack, reopen 0E before multiplying units.

## 2 · Two soldiers, then a group

- [ ] Demonstrate a readable one-on-one exchange with contact, reaction, interruption and a clear outcome. Compare animated contact with more physical reactions. Try optional licensed impact effects separately.
- [ ] Move to 5 per side, then 20. Inspect crowd jams, separation, facing, path recovery and resting bodies. Ordinary movement and fighting must run without model calls.
- [ ] Repeat with the camera pointed away. Camera position, visual quality and cosmetic gore must never decide a winner.

**Exit:** the exchange remains readable in a crowd and the same recorded actions lead to equivalent game results across camera settings. Document any nondeterminism.

## 3 · First battle worth watching

- [ ] Start on an open field with equal budgets, a small original roster and deployment zones. Let two scripted players draft and place squads. Start with one click and allow pause, free camera, speed control and rematch.
- [ ] Try 50, 100 and 200 per side as measurement points. Record frame times, simulation speed, peak memory and sustained performance. Stop increasing scale when the target machine falls behind.
- [ ] Load a second terrain through the same map contract. Check bounds, spawn regions, navigation, terrain collisions and blocked routes. Avoid hard-coded map coordinates.
- [ ] Ask a fresh spectator which decision changed the fight. Save the replay and the answer. Revise readability before adding more systems.

**Exit:** two different maps, one complete long-running match at a measured sustainable scale and a replay worth sharing.

## 4 · Hand command to agents and friends

- [ ] Connect the selected simulation through a private adapter. Prove filtered views, scoped orders, deadlines and replay capture with scripted MCP workers first.
- [ ] Reproduce the inspiration with one deployment decision per side. Add optional mid-match orders, coaching and direct human control through the same permissions. Keep spectator access separate.
- [ ] Try one local model, then a second computer through a private tunnel. Test reconnect, disconnection, late orders and guest removal. Use only assigned credentials. Keep inference on participant machines.
- [ ] Compare one subscription commander with three local squad agents. Cap team usage, log failures and swap sides. Add bounded messages and delegation as separate experiments.

**Exit:** two friends can set up, play or spectate, and repeat a match without sharing provider accounts. Measure setup time and report actual model usage where available.

## 5 · Expand from evidence

Choose the next feature from playtests. Candidates include persistent rosters, larger maps, commander changes, tournament scoring and richer effects. Keep [benchmark methodology](docs/BENCHMARKS.md) optional. Track work ideas in the [backlog](docs/ROADMAP.md).
