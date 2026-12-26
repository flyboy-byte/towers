# Towers · expansion handoff

26 December 2026 · Reviewed Towers [50f2a3d](https://github.com/flyboy-byte/towers/tree/50f2a3dd9501a21fccc1ed5968dbcbb79329e000) and the reports against [Legiomachia e3ee9c5](https://github.com/reki2000/legiomachia/tree/e3ee9c5ee6f77668c8d168b5ed173b78efbd0406).

**Start here if you have ten minutes.** Read the next two sections. Check [the queue](ROADMAP.md#foundation-queue) for developments since this snapshot. The next missing observation is what an ordinary clash looks like on real hardware. The next engineering question is whether an agent can give a delayed order and still own its outcome. Neither requires building another simulator.

The owner's [intent](INTENT.md) takes precedence over recommendations here. [Plan](../PLAN.md) sets phase order. [Decision 001](decisions/001-foundation.md) is a proposal awaiting review. This document gives my assessment and a route through the choices. It does not accept the fork or authorize implementation.

## What I would protect

The best version of Towers is a match you want to show a friend because a general made a confident prediction and a handful of ordinary soldiers changed what happened. You can watch the whole line bend from above, drop to ground level to see why, and rewind to the order that started it. The friend can bring a different model, take a side or just watch. A rematch should take seconds to set up once everything is installed.

The reference video supplied a beautifully simple opening. Hand both sides an allowance, let them choose and arrange their armies privately, reveal the two plans and press Start. Preserve that as the lowest-cost mode. The moment a new player must configure a cluster, read a research paper or buy API credits to see a battle, we have lost something important.

The ambition goes beyond deployment. A commander should be able to adapt over a long fight, delegate or choose to leave. Soldiers should make local decisions throughout, including when everything is going well. The viewer should understand an order, see where obedience made sense, and see why someone did something else. Human players should have the same game information and command limits as the roles they occupy.

## My judgment on the foundation

**Legiomachia has earned the first serious viewing.** I would keep its simulation and native renderer together if the close-up experience passes and a narrow control boundary looks maintainable. I would not commit to a permanent fork just because the license and headless speed look encouraging. A fork takes ownership of regressions, release packaging, compatibility and future fixes. Pin a clean upstream baseline and keep a short list of local changes and their reasons.

The most important doubt I have about Claude's proposal is the phrase “a few known lines.” The immediate fixes might be small. The consequences span command ownership, clock behavior, replay and which facts an agent is allowed to know. Budget for that work before advertising competitive results.

The strongest argument against my recommendation is that the thing we most want to watch might be the part the candidate does least well. If healthy soldiers slide through contact, snap into canned poses and only become convincing once they fall, the problem may reach deeper than art. Look at the live controller, animation and collision together. If the movement sells the hit but the scene looks flat, investigate camera height, silhouettes, foot placement and lighting before replacing the engine.

One soldier remains the first gameplay milestone after selection. If we adopt an existing battle simulation, isolate an existing soldier and understand it. A blank scene and a newly written controller would throw away much of the reason to reuse upstream.

## What the evidence establishes

| Evidence | What we can use | Limit |
| --- | --- | --- |
| [Towers harness](VERIFICATION.md) | Authenticated seats, filtered grid observations, an offline runner, replays and MCP clients already exist. | The grid and block viewer are separate from the medieval simulation. Passing grid tests says little about its timing or visibility. |
| [F-01](evidence/F-01.md) | Claude reports a Linux build, offline browser startup and three repeatable same-seed headless runs with 502 starting soldiers. Mean simulation step was 1.1–1.35 ms on the reported 5500U machine. | No real GPU result, per-frame tail latency, long-session stability or exact world-state match. The output counts alone cannot establish deterministic replay. |
| [F-03](evidence/F-03.md) | Distribution review found no mandatory Steam runtime or obvious blocker in the inspected source and dependencies. | Recheck required notices, branding, dependencies and any new assets before distributing a build. Keep the development server private. |
| [F-04](evidence/F-04.md) | Pending-order replacement, restored automation, hidden-state exposure and frame-dependent stepping are identified in source. | A mirrored live trial has yet to establish fair control. |
| [F-06 draft](decisions/001-foundation.md) | A concrete proposal exists. It suggests a fork, local standing orders and event-triggered intervention. | F-02 remains the missing visual judgment. F-05 should address a particular unresolved gap if needed. |

READ is my status for the above reports. Their RAN sections belong to the people who performed those runs. I did not independently reproduce them in this handoff. An unchecked roadmap box can mean a submitted report awaits review. Check the actual report before spending another session.

## Next session A · somebody with a real screen

**F-02.** Use the pinned stock Linux setup from [F-01](evidence/F-01.md) and [evaluation notes](EVALUATION.md). Use the medieval field at normal difficulty and confirm the era on screen. The stock benchmark can silently fall back on invalid input. Keep the demo local. No integration, model calls or new test harness needed.

1. **Before Start.** From above, explain both armies to a friend. Can you see front and rear ranks, gaps, reserves and different equipment? Try positioning an individual versus a regiment. Record which controls are exposed and what is instead defined by scenario code. A source-level placement call does not prove there is an editor.
2. **First contact.** Follow one ordinary standing soldier. Describe the second before impact, the contact itself and the next two seconds. Do feet slide? Does a shield or body react? Does the soldier regain balance? Separate a survivable hit from a knockdown and a death. If an event never occurs, say so.
3. **A decision in motion.** Follow one group as an order changes, morale drops or a formation deforms. Can you tell why the movement changed without reading internal variables? What would a new viewer misunderstand?
4. **Camera and time.** Move from overview to ground and back. Try pause and slow motion. Record clipping, camera friction, visual clutter and any stutter. Note hardware, actual resolution, browser, quality settings and measured frame time only if already available. A subjective impression is useful when labeled.
5. **Verdict.** Name one moment worth replaying and the first thing that spoiled it. Choose keep, investigate a specific gap, or reject. Include the strongest reason to disagree. Put the result in docs/evidence/F-02.md. Include game time or recording timestamps where possible. A short report from a human is sufficient.

My proposed deciding question is whether you would watch a second fight with the interface hidden. If not, explain whether the problem was movement, visibility, pacing or lack of consequential choices. Those lead to different fixes.

## Next session B · source-only work, if assigned

**F-04 follow-up.** A remote agent without graphics can trace one order and one observation at the pinned source. Read the existing report first. Focus only on what the report leaves unresolved. Write a short addendum in docs/evidence/F-04-control.md. No changes to the simulator.

Trace who can issue, replace or clear the order, when it becomes effective, what a rout and rally do to ownership, and how to identify the result without exposing hidden units. For one observation, list the minimum fields a commander needs and where those values could come from. Mark any omniscient field or inference about unseen opponents. Point to exact source symbols, distinguish wrapper changes from upstream patches and name one architectural reason to abandon the proposed integration. If the existing report already answers a question, link that paragraph.

The deliverable is a boundary decision. Can a narrow adapter enforce this contract, or must we maintain invasive changes? Stop after the answer. A script that repeats the earlier headless benchmark adds little here.

## Decision after those reports

| Finding | Recommendation |
| --- | --- |
| Motion reads well, the machine sustains it, and authority can be isolated | Ask the maintainer to accept or amend Decision 001. Keep the upstream renderer for the first local slice. |
| Motion is convincing except for one identifiable defect | Scope F-05 to that defect. Compare the same moment in an existing demo. |
| Living contact is the main failure | Look at the stock Godot active-ragdoll example. Price the missing crowd, terrain and combat work before choosing it. |
| CPU is fine but the view stutters | Separate rendering load from simulation time. Compare close and wide views with similar visible counts before blaming the simulation. |
| Player views require the full world, or automatic orders cannot be isolated | Investigate host-only play with delayed spectator replay. Do not present remote competitive play as ready. |
| Reuse requires replacing movement, rendering and command together | Reopen the stack comparison. A large upstream codebase offers little savings if those parts must all be replaced. |

## Expansion after the foundation decision

These are proposed slices for discussion. Keep the [phase gates](../PLAN.md). Each slice should leave a visible result someone else can reproduce. Stop at the first failed assumption.

### 1. Understand one soldier

Follow a single existing fighter from spawn through locomotion, contact, recovery and rest. Identify the source of pose, velocity and decisions at every transition. Preserve local movement, collision and animation where they work. Keep camera-only effects out of game state. The first output should be a short sequence another person can inspect, plus the few upstream symbols that own it.

### 2. Make a clash readable

Go from two fighters to five per side, then twenty. Watch whether groups stay legible and whether local reactions spread naturally. If they jam, document where navigation and physical separation fight each other. Try optional effects after movement is readable. Gore should help sell impact without carrying the whole scene. Preserve an effects-off setting for low-end machines.

### 3. Give players the opening from the video

Reuse a field and a small roster. Offer two equal budgets and private drafts. A proposed draft lists an allowed unit type, ranks, files, anchor and facing. The host derives cost, counts and footprint from the pinned roster. Validate bounds, terrain and overlap before revealing either side. Start with regiment anchors if individual placement proves expensive. Disclose that tradeoff. Visible gaps and an uneven line matter more than how many coordinates the player can type.

First make this work with two saved legal drafts. Then try one manually authored army against stock behavior. Only after the setup works should an agent generate the same bounded draft. The game must remain useful when every subscription is offline.

### 4. Give an order and see what happened

Keep the Python host responsible for seats, visibility, budgets and acceptance. If Legiomachia wins, evaluate one private Node process per match as the sole simulation authority. It owns the tick counter, advances only through the agreed clock and returns events. A browser can show an approved view. How cheaply the existing renderer can consume that view is unresolved. Do not build a second game simulation inside the browser.

Define the smallest useful record for an order: seat, sequence, observed tick, regiment, requested action, accepted tick, expected delay and final disposition. Duplicate delivery must not restart a delay. A later intentional order may supersede the earlier one. Distinguish applied, superseded, rejected and no longer applicable. A late or silent model should leave existing standing orders in effect in continuous play. Preserve the existing grid's hold-on-timeout behavior in its own mode.

Keep control authority separate from behavior. A regiment can temporarily retreat or regroup autonomously while the same human or AI retains command rights. Rallying should not hand a player's seat back to the stock general. This is the intersection between fairness and the owner's soldier-autonomy goal.

### 5. Make the soldiers' choices visible

Start with the behavior already described in [FEELINGS](FEELINGS.md). Before adding new psychological variables, expose one existing causal chain. For example, a banner falls, nearby confidence drops, a group hesitates and a companion closes a gap. This is an illustrative story. Only display causes supported by actual simulation events.

I would separate a soldier's current confidence, short-lived reactions and longer motive only if each changes a visible decision. Give a spectator a way to follow one named soldier and see a short event history. Keep internal state private from opponents. If an extra trait changes no behavior a viewer can notice, leave it out. Avoid per-soldier language model calls.

### 6. Let the general change its mind

Start with one opening plan and one review opportunity, following [LEARNING](LEARNING.md). Each side gets a compact account of what it could see and a choice to keep or revise its plan. Save the initial expectation, observed outcome and revised public intent. Show the two plans side by side after the match. Never require a private reasoning transcript.

If that is interesting, add event-driven reviews with cooldowns and one team-wide allowance. Let local rules handle routine actions. A long battle should consume inference when choices matter. A retreat, offer of terms or surrender should eventually be an explicit game outcome with consequences for survivors. Keep cross-match memory optional. Separate fresh starts from veterans and never feed an agent the omniscient replay as if it had seen those facts in play.

### 7. Invite a friend and try the swarm

First repeat a private match on two machines with scripted seats. The host keeps full state, each participant keeps their model credentials and the viewer gets only its authorized perspective. Test disconnect and rejoin, replacement of a compromised seat and spectator delay before wider play. The current bearer system is limited to trusted private tests. See [security limits](../SECURITY.md) and [network notes](NETWORK.md).

Then compare one commander with three smaller independent workers. Swap sides. Track model calls, late decisions, invalid orders and whether an intervention changed the outcome. Give the team a shared allowance. Three workers with 24 calls each are a different experiment from one with 24. Equal calls still do not mean equal cost. Only introduce a new communication channel if a replay shows a coordination problem it could solve.

## What I would defer

A second renderer, a generic map importer, training pipelines, persistent economies, public matchmaking, automatic subscription launching, extensive benchmarking and an agent for every soldier can all wait. Preserve the future map goal by keeping scenario-specific coordinates and deployments out of the host. Exercise a second stock map before designing an editor. A human should be able to set up and watch a match before becoming a server administrator.

## How to leave the next handoff

Link the exact source revision, one result somebody can inspect and one observation that could overturn your recommendation. Use RAN, READ, INFERRED and UNCHECKED honestly. Update the task's report link without marking it accepted on the maintainer's behalf. Follow [contribution rules](../CONTRIBUTING.md) for publication. If the next session needs a real screen, say that in the first sentence. A page of useful evidence beats ten pages of restated architecture.
