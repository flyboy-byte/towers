# Towers · Where to invest the next development effort

28 December 2026 · [Source snapshot 99e7a869](https://github.com/flyboy-byte/towers/tree/99e7a869) · Companion to [the vision](VISION.md) and [development strategy](DEVELOPMENT_STRATEGY.md). No gameplay, builds, benchmarks, screenshots or provider calls were requested or performed. This is a component and product review. It proposes development choices, not an order to implement them all.

## Current reading · 29 December

Start with [the updated synthesis](audit/2026-12-29-command-and-purpose.md) and [field cases](COMMAND_FLOW.md#formation-cases). The component analysis below preserves the earlier reasoning. The live plan now separates expressing an order (3) from moving and remaining in formation (3F). F2 is available for comparison. Packaging and local inference are outside the main effort under [D7](DIRECTIONS.md#d7--where-alpha-effort-goes).

## The central tension

The more compelling the battle becomes, the more attention it takes from the person trying to win it. A better camera can actually make commanding worse. An AI receives a report without having to look away from a cavalry charge, find a banner in a crowd and remember which key now selects it. A human does all three. Equal army budgets do not resolve that asymmetry.

The owner's report is specific. They enjoy watching, notice trouble late and struggle to direct the right troops. Enlarging menus has made play less enjoyable. Treat this as a failure of the transition between watching and acting. There is no evidence yet that the human needs easier enemies, more buttons, slower soldiers or a different engine.

**My recommendation:** make the next leap in Towers the ability to enjoy a spectacular fight and still save it. Design the same encounter for three roles. A watcher should anticipate what could go wrong. A human general should be able to intervene without leaving the action. A delegated captain should be able to act under an intelligible standing instruction when the general is looking elsewhere.

See [command and menu flow](COMMAND_FLOW.md) for source findings and the proposed interaction. See [engine positioning](ENGINE_REVIEW.md) for a separate treatment of rendering, physics and speed. [The decision record](DIRECTIONS.md) explains what carries lasting weight.

## One encounter that ties the project together

Imagine a familiar ford. A friend is watching. A local captain has orders to keep the reserve east of the river. The opposing model feints toward the crossing and your center begins to fold. Your captain asks whether to commit. You can authorize it, take over directly or order a retreat to preserve the reserve. The friend can see a threat behind the hill that your captain cannot. The camera helps the friend understand it without feeding that knowledge to your seat.

You lose the ford and recover a company that had surrendered. The chronicle distinguishes the loss of the objective from the lives saved. Your friend thinks your opening deployment made the defeat inevitable. You hand over the same opposition without waking another model. Now the evening has a second act.

This scene is a design probe. It does not require new terrain, a diplomacy overhaul or a complete local network before useful parts can be built. If the most interesting choice is whether to free prisoners, improve that rescue. If the joy comes from arguing over the opening, prioritize a portable challenge. If the captain is what makes it exciting, follow delegation. Let different evidence lead to different work.

## Component audit

Paths are inspection starting points in the reviewed tree. The suggested changes below are hypotheses. An existing control is evidence of capability, not evidence that a player can find it under pressure.

| Component and anchor | Preserve | High-value next move | Avoid or reconsider |
| --- | --- | --- | --- |
| Home and matchup, [front.gd](../fight/front.gd) | Quick local duel and distinct watch, play and AI routes | Make the last satisfying matchup easy to repeat. State role, opponent and potential spend before launch. | A new destination for every feature. Distinguish role, scenario and connection only when the choice matters. |
| Deployment, [camp.gd](../fight/camp.gd) | Field placement, formation editing, presets and budgets | Try repeat formation, undo or a field-side comparison of two counters. Preserve work through backing out. | Permanent encyclopedia, hidden budget changes or fitting the whole shop over the battle |
| Selection and controls, [reins.gd](../fight/reins.gd) | Direct gestures, explicit selection and delayed orders | Stabilize company identity through rout and rally. Confirm recipient and location before commitment. | Auto-selecting everyone or changing hotkey meaning because another group vanished |
| Command delivery, [command.gd](../fight/command.gd) | Distance, runners, conditional orders and the possibility of being too late | Distinguish issued, waiting, delivered, unable and visibly executing. Expose the reason when an order fails. | Removing strategic delay to disguise confusing feedback |
| Camera and HUD, [camera.gd](../fight/camera.gd), [hud.gd](../fight/hud.gd) | Spectator direction, captions and voluntary manual control | Preserve orientation during intervention. Hold a wide shot before the close-up and offer a return to the previous view. | Camera stealing aim, stacked warnings, tactical spoilers and compulsory dramatic pauses |
| Input surfaces, [touch.gd](../fight/touch.gd), [seat](../arena/seat/index.html) | Different ways to participate | Keep the same command meaning, ownership and confirmation. Design for a finger covering the destination and reconnecting after delay. | Shrinking desktop controls to phone size or assuming a remote seat sees the host's screen |
| Combat and weight, [combat.gd](../fight/combat.gd), [lod.gd](../fight/lod.gd) | Reach, guard, crowd work and visual detail tiers | Trace one ugly impact through rules, pose, camera and sound. Correct the first layer that lies. | Per-weapon rigid bodies everywhere, camera-dependent damage, sacrificing responsiveness for peak headcount |
| Morale, aid and prisoners, [accord.gd](../fight/accord.gd), [care.gd](../fight/care.gd) | Soldiers have motives and surrender can be reversible | Make the cost and opportunity of a rescue legible. Show why rally failed and what remains possible. | Prison management chores before a player cares enough to attempt a rescue |
| Siege and objectives, [siege.gd](../fight/siege.gd), [relief.gd](../fight/relief.gd) | Coordinated breach, time pressure and relief | Separate waiting for equipment from inability to act. Ask when the last useful decision occurred. Compare withdrawal, delaying and escape objectives on familiar ground. | Extending an inevitable result with more health, rewarding kills when the task is delay |
| Pacing and sound, [fight.gd](../fight/fight.gd), [sound.gd](../fight/sound.gd) | Simulation time distinct from presentation | Let a player hear urgency without reading the entire feed. Give the most important cue space and a visible equivalent. | Constant alarms, overlapping identical horns or a hidden speed change that affects competition |
| AI claims and identity, [duel.gd](../fight/duel.gd), [records.py](../arena/records.py) | Checkable predictions, distinct participants, repeat opponents | Show a specific declared expectation beside the observed turn. Distinguish a general, model version, controller and history policy. | Claiming access to private reasoning or treating a handful of wins as a permanent personality |
| Rivalry and comparison, [series.py](../arena/series.py) | Dramatic rematches and fresh adaptation | Label what changed each round. Keep competitive evidence in a separate report with side, terrain, history and team budget. | Calling a fresh redraft a controlled mirror. The host series gives both a fresh plan each round. |
| Chronicle and experiments, [what_if.gd](../fight/what_if.gd), [replay.gd](../fight/replay.gd) | Last battle available for inspection and another attempt | Link an important event to the relevant decision and its uncertainty. Let a friend try the opening cheaply. | Claiming identical seeds isolate causation. An unchanged retry can diverge and a recorded opening cannot improvise. |
| Sharing and compatibility, [record.py](../arena/record.py), [challenge.py](../arena/challenge.py) | Existing record and scenario formats | Try one exportable, owner-selected public challenge with plain compatibility feedback and an offline opponent. | Accounts, cloud hosting, private logs, instructions disguised as data or provider secrets in shared files |
| AI host and MCP, [fightroom.py](../arena/fightroom.py), [room.gd](../fight/room.gd) | Agent choice, bounded seats and host authority | Show who owns a wing, what the seat knows, where time and calls go and what happens on failure. Check corresponding local and hosted rules together. | More model calls for cosmetic commentary or letting a report bypass player visibility |
| Friends and delegation, [war.gd](../fight/war.gd), [local_war.gd](../fight/local_war.gd) | Offline play and private remote participation | Give a friend or one local captain responsibility for a wing. Include reclaim, refusal, timeout and an understandable standing order. | Making players coordinate several machines just to start a duel |
| Short wars and the larger world, [realmroom.py](../arena/realmroom.py) | Choosing to command or watch each encounter | Let one act of mercy, betrayal or survival change a later choice. Show who remembers and why. | A new resource economy before there is a remembered relationship. Two sides with captains do not establish independent diplomacy. |
| Platform and maintenance, [architecture](ARCHITECTURE.md), [measurement](../arena/measure.py) | Open development, ordinary machines, reproducible local play | Track both time to try an idea and time to receive an order. Keep releases explicit about the build and supported features. | Assuming a packaged phone build has main's features or benchmarking only the easiest scene |

## Investment choices rather than a compulsory sequence

**Highest confidence — remove accidental difficulty.** A batch can cover stable bindings, an off-screen locator, clean cancellation and acknowledgement together. Keep ordinary commands rapid even at full speed. This helps direct play, makes delegation safer to override and improves the usefulness of the camera changes already made.

**Highest creative upside — turn an argument into another match.** The Proving Grounds may initially be a better route through the existing chronicle. Let the player select a dilemma, change the opening and compare meaningful outcomes. If people never want to try another arrangement, examine whether the field supports different answers before adding a laboratory interface.

**Most distinctive experiment — a trusted subordinate.** Give one local captain a bounded job before multiplying seats. Compare the same assignment with direct control and ordinary scripted autonomy. Ask which decision the person could now make, what went wrong and whether they would delegate again. A win alone cannot tell us whether command became more enjoyable.

**Longer bet — social consequences.** Let someone offer mercy knowing the opposing player may remember it. Preserve what each party could see. Explore a short evening with two friends and two captains. If they want independent diplomacy, investigate the costs of alliances, neutral actions, betrayal and multi-party victory before changing two-team assumptions.

**Watch list — engine and scale.** Keep content iteration and tactical correctness independent of render quality. A measurement or changed requirement can promote this work immediately. The present evidence supports diagnosis and option preservation, not a migration project.

These can overlap. If the owner asks for a particular direction, the priority language here must not be used to discard it.

## How to tell which game people actually want

| What happens voluntarily | Interpretation to challenge | Better next investment if it repeats |
| --- | --- | --- |
| They stop watching the charge to stare at the roster | “They need more stats” | Stable spatial selection and concise acknowledgement |
| They pause repeatedly even when the desired order is obvious | “The enemy is too smart” | Reduce input friction, then consider time policy |
| They keep changing six soldiers and replaying | “They want a huge roster” | Formation experiments, faster reset and trustworthy comparison |
| They keep asking a captain for status | “They want more chat” | Better reporting, decision boundaries and intervention |
| They skip the replay but send a friend the setup | “The chronicle needs more pages” | Portable challenges and fast handover |
| They remember a rescue after losing the siege | “Every soldier needs levels” | Recognizable survivors and an objective that lets a retreat count |
| They only enjoy building | “Ship more features faster” | Ask what they create in the editor that they cannot yet create in play |

No metric substitutes for a real preference. A single anecdote can justify removing a clear frustration. Expensive commitments deserve stronger evidence. Keep a place for delight that nobody thought to measure.
