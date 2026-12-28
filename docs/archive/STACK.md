# Foundation review (historical Phase 0)

> Archived 2026-12-27.

> Historical Phase 0 comparison. The owner lifted the no-gameplay gate on 2026-12-26 and a playable build is live on a fork of Legiomachia (`game/`). Kept for F-05 fallback comparisons and links from [INTENT.md](../INTENT.md).

**Earlier starting point:** [Source-level comparison](FOUNDATIONS.md) and [stock demo evaluation](EVALUATION.md).

Include [the two camera views, deployment fidelity and living balance](BATTLE_EXPERIENCE.md) in every finalist comparison.
**Decision question:** Which existing Linux stack gives Towers convincing individual physical interactions and sustained army-scale play with the least new code to maintain?

## What counts as a candidate

Evaluate a whole combination. A general engine needs a controller, rig, combat behavior, crowd system and assets. A moddable game needs permission to adapt it and a way to change how contacts affect living soldiers. A physics library alone answers neither question.

Keep the core FOSS. Separately review optional free assets for actual use and redistribution terms. A Steam store listing alone is irrelevant. Record whether source builds, required data, runtime, multiplayer or updates require Steam. Reject a mandatory Steam dependency. A missing compatibility test stays unknown.

## Starting shortlist

These are upstream leads from documentation, not local performance results. No complete solution has been established.

| Route | Existing work to inspect | Question that could rule it out |
| --- | --- | --- |
| Existing medieval RTS | [0 A.D. Linux builds](https://play0ad.com/download/), [Millennium A.D.](https://github.com/0ADMods/millenniumad), [external stepping example](https://github.com/0xrushi/openenv-0ad-bridge) | Can the exact mod and game versions run together and expose live physical reactions without replacing combat? The bridge describes omniscient state. |
| Existing large-army RTS engine | [Recoil](https://recoilengine.org/) and [headless runner](https://recoilengine.org/docs/guides/getting-started/headless-and-dedicated/) | Is there a compatible, reusable humanoid melee project? Large unit support alone leaves the hardest animation work open. |
| Modular 3D stack | [Godot for Linux](https://godotengine.org/download/linux/), [Jolt](https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html), [active ragdoll candidate](https://github.com/DanilKhmyrov/godot-active-ragdoll), [RTS starter](https://godotengine.org/asset-library/asset/5562) | Can the controller, imported rig and movement systems share one authority? An active ragdoll demo proves little about crowded melee. Confirm plugin versions, license files and performance. |
| [Legiomachia](FOUNDATIONS.md) and further simulator search | Search upstream games and mods for a closer physical melee implementation, including projects distributed through Steam with independently available builds | Does a clean Linux machine run the required game data without an account? Record excluded projects and exact reasons, including any missing license. |

**Working hypothesis.** Legiomachia leads on integrated reuse. Godot plus Jolt is the comparison for individual motion. Pyrogenesis is the comparison for how much gameplay we can inherit. Recoil is the comparison for scale. A reusable battle simulator that passes all gates could outrank all three. The existing Godot viewer is disposable.

## Layer ownership worksheet

Fill both the preferred and fallback columns in the final decision record. The table describes what to investigate before implementing each layer.

| Layer | Reuse first | Towers-specific responsibility and evidence |
| --- | --- | --- |
| Linux distribution | Upstream binaries, source builds, package tooling | Pin versions and asset sources. Reproduce clean install, offline launch and removal without Steam. |
| Simulation and timing | Engine tick loop, save state, native replay if available | Specify who advances time, pause behavior, late inputs and long-match checks. Verify headless or unattended operation. |
| Maps | Existing terrain editor, collision and navigation baking | Define supported map format, coordinate scale, legal deployment regions and validation. “Any map” means compatible authored maps initially. |
| Skeleton and movement | Licensed humanoid rig, retargeting, locomotion clips | Verify scale, foot contact, turning and the transition between animated and physical motion. |
| Contact and balance | Native physics, joints, active ragdoll controller | Decide which contacts affect game state. Identify full-body cost, recovery behavior and simplified collision options. |
| Combat and squad behavior | Existing melee, navigation, formation and avoidance systems | Identify missing state transitions and ownership of motion. Document how agents issue intent while local controllers continue autonomously. |
| Presentation | Native renderer, camera, animation LOD, decals, particles and licensed audio | Test wide and close views, optional gore and visibility settings. Camera-dependent effects stay cosmetic. |
| Match setup | Existing scenario editor and UI components | Draft budget, roster, spawn placement, spectator controls and one-click restart. Track steps to first battle. |
| Agent boundary | Existing Python arena, MCP SDK, HTTP and stdio proxy | Replace grid assumptions with versioned legal actions, team views and batches. No debug or raw evaluation endpoints for players. |
| Inference | Participant-owned MCP clients, local Ollama or other adapters | Compact observations, team call allowance, event triggers, no automatic paid fallback. Distinguish actual usage from estimates. |
| Networking | Private SSH or VPN transport, existing seat grants | Scope credentials per match and role. Plan expiry, revocation and spectator isolation before inviting guests. |
| Replay and measurement | Native replay plus existing JSONL event format where useful | Decide between command replay and recorded snapshots based on measured determinism. Capture build, map, seed and accepted decisions. |

## How to decide

Use one evidence sheet per candidate. Record upstream URL and revision, tested operating system and hardware, commands, what actually ran, license files, dependencies, required patches and who maintains each patch. Separate observed results, upstream claims, inferences and unknowns.

Hard gates come first. Require a Steam-independent Linux path, compatible core licensing and an agent control path that can isolate privileged engine access. A required gate marked unknown blocks selection until investigated.

For eligible stacks use provisional weights of 30% living-body contact and recovery, 25% reusable battle systems, 20% sustained scale, 15% agent control and replay, 10% contributor setup and maintenance. Score each 0–5 with linked evidence. Leave unknowns blank and show evidence coverage. Do not rank partial scores as complete. Recheck the winner after swapping the two largest weights.

Use stock demos for this review. Different scenes cannot supply directly comparable FPS figures. Record workload, active bodies, visible units, rendering settings, frame-time percentiles, simulation rate, memory and duration. Mark a missing workload unmeasured. Record why the runner-up lost and what finding would change that result.

**Deliverable:** one reviewed [decision record](DECISION.md) covering the whole stack. Only then start [the one-soldier phase](../../PLAN.md).
