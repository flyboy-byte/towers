# What can Towers reuse?

> Archived Phase 0 source review (26 December 2026). The owner lifted the no-gameplay gate on 2026-12-26 and a playable build lives in `game/`.

Phase 0 source review · 26 December 2026 · [Stack criteria](../STACK.md) · [Development gates](../../PLAN.md)

**Recommendation: evaluate Legiomachia first as a complete simulation.** It is the first candidate in this review where the same source tree contains an army simulation, individual contact and recovery, regiment orders, medieval content and a display-free runner. That changes the order of investigation. It does not settle the engine choice. No gameplay work is authorized by this note.

## Shortlist by what is hardest to replace

| Route | What we can point to | What could change the choice |
| --- | --- | --- |
| [Legiomachia](https://github.com/reki2000/legiomachia/tree/e3ee9c5ee6f77668c8d168b5ed173b78efbd0406) | JavaScript battle simulation, Node runner, Three.js presentation. Read the MIT license file and package manifest. No Steam requirement apparent there. | Linux launch, asset provenance, living contact quality, equal command access and stable replay still need evidence. Its existing art may not suit the intended close camera. |
| [Godot active ragdoll](https://github.com/DanilKhmyrov/godot-active-ragdoll/tree/09c62fdcc74f4706cad5a7a2a6d66fec1e53e99e) plus an RTS layer | The sample project targets Godot 4.7 Forward Plus. Upstream describes physical muscles, stagger and loss of balance. The default humanoid has 15 bodies. | Prefer if continuously simulated balance is essential and the complete simulator fails visually. At 400 figures the naive arrangement is 6,000 bodies before scenery. This is arithmetic, not a performance measurement. No shared controller with the RTS starter verified. |
| [Millennium A.D.](https://github.com/0ADMods/millenniumad/blob/91636b405ee8d0088ec3a34fba6074dbd5c9d0f3/mod.json) plus Pyrogenesis | Mod metadata actually declares version 0.28.5 and dependency 0ad=0.28.0. [OpenEnv bridge](https://github.com/0xrushi/openenv-0ad-bridge/tree/9f1e1bdd8aa9571c6c47ebdc2ddf27a890d6b1ec) documents external stepping. | A version declaration is weaker than a working install. The bridge exposes omniscient state. Do not give it directly to contestants. Reconsider if formation command and medieval assets matter more than visible physical response. |
| [Recoil](https://recoilengine.org/docs/guides/getting-started/headless-and-dedicated/) | The headless binary runs simulation. The dedicated binary only relays traffic. | Revisit for scale if a suitable humanoid game layer turns up. No reusable melee package verified in this review. |
| [EcsBattleSimulator](https://github.com/OmarItani-1995/EcsBattleSimulator) | Upstream lists Unity 6, Unity Entities and Unity Physics. | Exclude from the FOSS core due to required engine tooling, irrespective of Steam. |
| [Total Battle 2D](https://github.com/Ti-Loup/Total-Battle-2D) | Public C++/SDL3 project with a Steam SDK topic. | Hold pending licensing and build evidence. A tag cannot establish a mandatory runtime dependency. |

No quantitative ranking yet. Running unmodified Linux distributions and confirming rights to the required art remain hard gates. Original Towers rules, art direction and UI remain independent. No upstream source, assets or music are included in this review.

## Legiomachia source map

All paths below refer to [e3ee9c5](https://github.com/reki2000/legiomachia/tree/e3ee9c5ee6f77668c8d168b5ed173b78efbd0406). READ means inspected code or manifests. PROPOSED describes Towers work only if selected.

| Layer | READ | PROPOSED boundary or unresolved dependency |
| --- | --- | --- |
| Distribution | package.json uses ES modules, Three.js at runtime and Vite for builds. package-lock.json resolves Three 0.186.1. | Bundle locally. Verify a fresh offline launch after installation. Keep the browser optional on the host. |
| Time and simulation | tools/bench.mjs creates a World and calls update at 1/60 s. src/main.js also steps the world and varies step handling with population and frame timing. | One host clock. Record dt and command tick. Never run a second independent authoritative match in the spectator tab. |
| Data and maps | src/sim/stage.js builds stages. src/scenario/scenario.js builds deployments. src/terrain.js stores the active stage at module scope and imports Three. | Begin with named stock maps. Verify a map can change without changing rules. Arbitrary external map import is unproven. A headless run still needs Three installed. |
| Match isolation | src/util.js holds seeded random state at module scope. src/eras/index.js applies era tables and falls back to Rome for an unknown era. | Prefer one process per match initially. Validate pack IDs before launch. Reject silent fallback and record the actual pack. |
| Soldier | src/anim/human.js generates poses. src/sim/combat.js handles impacts and knockdowns. src/sim/ragdoll.js uses joint constraints. src/sim/world.js advances downed and recovering agents. | Check whether living soldiers visibly respond before a fall. Knockdown with get-up does not establish continuously simulated balance. |
| Crowd and command | src/sim/nav.js, agent.js and command.js provide navigation, regiments and automated orders. Some engineering behavior explicitly checks team zero. | Audit a mirrored open-field encounter first. Hold engineering scenarios out of competitive results until tested both ways. |
| Orders | World.issue sets manual control for non-AI orders, removes an existing pending order for the regiment and schedules a delayed replacement. World.applyOrder dispatches later. | Map a seat to stable regiment IDs. Track accepted, replaced, applied and inactive orders separately. Repeated agent polls must never reissue the same order. |
| Outcomes | src/sim/objective.js updates several modes. The benchmark reports population and state counts. | Start with one stock objective. Preserve upstream outcomes and define timeout/draw handling explicitly. |
| Spectator | src/main.js owns selection, orders, camera initialization and the display loop. | Prefer the existing visualization for evaluation. Explore a post-match spectator first. Never send full state to a playing client merely to hide it in the UI. |
| Agent access | No Towers-compatible MCP or player-filtered snapshot contract established. | Keep Python seat authentication, permission checks and batch validation. Expose a filtered game snapshot, no raw JavaScript or World objects. |
| Replay | tools/test.mjs checks selected final quantities with tolerances. | Compare intermediate states and event ordering as well. Use recorded state frames for playback if identical inputs diverge. |

## Proposed integration if this route wins

A participant's MCP client would talk to the existing Python host. The host would own seat grants, decision windows and the replay log. A private Node process per battle would own all simulation objects and the clock ticks requested by the host. Exchange versioned, bounded messages over local pipes. No additional public service is necessary. The rendering client could consume an approved replay.

The difficult part is translating time. Grid-v1 currently waits for all seats or a deadline and treats missing orders as hold. In a long battle, forcing a hold every time a model is silent could cancel useful orders. Define a separate continuous mode where silence preserves the current assignment and explicit hold changes it. Keep the grid contract intact. Log the observation tick, seat, sequence, submitted action, accepted tick, execution tick and final disposition. Avoid sending each soldier's state to a model.

A typical low-usage game would begin with one deployment choice per side. Local controllers then carry out the plan. Introduce a limited number of intervention windows only after that works. Compare the same recording with and without a human coach. Keep accounts and billing on the worker side.

## What would make us walk away?

If a hit looks like an animation switching instantly to a limp body, compare the Godot active-ragdoll demo before choosing. If the upstream renderer depends on private simulation objects too heavily for spectator separation, test post-match playback before commissioning another renderer. If mirrored orders or stage reset require extensive rewrites, revisit Pyrogenesis. If performance is the limiting factor, profile simulation and rendering separately before revisiting Recoil. Avoid porting a complete JavaScript simulation into Godot simply to preserve the current block viewer.

## Evidence limits

READ — listed files and linked upstream documentation. INFERRED — relative integration cost and host design. UNCHECKED — actual upstream Linux installs, network-free execution, visual quality, frame rate, bridge behavior, asset-by-asset rights, and third-party maintenance. The research environment had Node but no resolvable Three package. At the time of this review nothing had been run. Later results: [F-01](../evidence/F-01.md), [F-03](../evidence/F-03.md), [F-04](../evidence/F-04.md). The [evaluation sheet](EVALUATION.md) defines the next evidence to collect.
