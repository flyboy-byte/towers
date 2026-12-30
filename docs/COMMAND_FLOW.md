# From watching to commanding and back

[D2](DIRECTIONS.md#d2--watching-must-leave-room-to-command) · Design brief and source audit at [99e7a869](https://github.com/flyboy-byte/towers/tree/99e7a869). No game run. The owner reports that watching the fight delays their reaction, and by the time they recognize trouble it can be hard to find and direct the intended troops. Bigger menus have made this worse. The code establishes possible mechanisms, not the sole cause.

## Formation cases

**29 December · proposed comparisons for rows 3 and 3F.** The original analysis below predates the F2 alternative. Start with [reins](../fight/reins.gd), [order sight](../fight/order_sight.gd), [command](../fight/command.gd) and [march](../fight/march.gd). Follow a single order across them before changing a panel.

Use the same deployment, camera and opponent orders. Try one stroke and F2 separately. First reproduce at leisure, then under pressure. Preserve the seed, build and intended order. Record the first divergence in the existing handoff, even if the final position looks fine.

| Situation | What to look for | If it fails |
| --- | --- | --- |
| Put spears just short of an enemy | The preview distinguishes ground from an attack and shows facing. A moving target cannot silently convert the committed order. | Compare the preview, submitted target and receipt. |
| Span a gap with two companies | They retain useful left/right order. Preview shows the whole frontage. A reversed drag makes facing intelligible. | Inspect slot assignment and crossing routes before changing spacing. |
| Pass a narrow opening, then defend | Ranks may compress while moving. Leave space to unfold on the far side. Recover the requested line when feasible. | Separate travel shape from destination shape. Show why impossible ground forced a compromise. |
| Redirect one company before arrival | Its old destination stops pulling it back. Its neighbor keeps the original assignment. | Inspect selection, queued legs and superseded runners separately. |
| Draw defenders away with a passing enemy | A defender can fight nearby without abandoning the ground in pursuit. | Check whether the assignment survives incidental contact. Compare an explicit attack. |
| Intervene during a collapse | Keep the fight visible. Distinguish sent, received, moving and unable to comply. | Find where the available time went before adding a shortcut. |

**Results, 29 December (scripts, nobody has played it).** *Redirect:* failed after the click. The order that attacks at the end of a march was dropped for the whole group when one of them got a new order (`command.gd`), and the rest walked to the middle of a line that included the company sent away (`march.gd`). Both fixed: the neighbour attacked after 9 s, where it had stood for 30 s. *Narrow opening:* two companies formed up beyond the bridge before and after the change. *Defenders drawn away:* nobody left the ground he was told to hold in the one battle tried, except prisoners; men on such ground no longer go to help a neighbour and turn back after 6 m (read from the code, not seen to matter yet). *Ground beside an enemy:* the preview and the order agreed in both mouse schemes. *Intervening in a collapse:* open.

**A captain's discretion is a design question.** Try locking the objective, explicit facing and pursuit boundary while allowing local avoidance and temporary compression. If blocked, explain the compromise briefly over the company. Compare with stricter obedience when the player deliberately wants a risky stand. Preserve the ability to cancel. Do not silently take command away.

### Did the correction still matter?

Choose a threatened flank and a plausible success condition such as keeping the crossing until relief arrives. Replay fixed opposition with no relief, immediate relief and progressively later relief. Record the visible warning, order issue, receipt, first useful contact and loss of the position in simulation time. Keep human search time separately in wall time, including slowdown.

If immediate relief fails, reconsider the chosen maneuver or starting position. If early relief works but the warning comes too late, investigate sight and signaling. If the warning is clear and the order arrives but the march stalls, study routing. If success varies nonlinearly, report the successful intervals. Repeat on different ground before generalizing.

A scripted run can expose missed assignments. It cannot establish that a person noticed the warning, enjoyed the urgency or preferred F2.

## The ten seconds to design around

You are watching a charge. Your center starts to run. You know the reserve should cover the ford. You have to find it, make sure the riders are selected, send them and get back to the charge. The enemy keeps moving. You should be able to lose because you committed too late. You should understand whether you lost because the order was late, the runner was late, the reserve broke or you accidentally sent the archers.

Spend attention on **whether to save the center or exploit the flank**. Remove the attention spent rediscovering the controls.

## The strongest source finding

In [reins.gd](../fight/reins.gd), inspect _living_in (596–603), roster labels (1024–1034), number keys (1145–1161) and overhead tags (1282–1312). All count the companies currently eligible in list order. If A, B, C are numbered 1, 2, 3 and B has no living non-fleeing men, C can become 2. If B rallies, C can move back to 3. The roster and keys can agree perfectly while the player's memory fails. When no eligible slot matches, the number handler returns without clearing the previous selection. A follow-up order may still use it.

**First candidate for implementation:** assign a stable slot to a company for this battle. Use one mapping for cards, tags, keyboard and controller equivalents. Display why an unavailable slot cannot respond. Never silently redirect the order to a neighbor, the previous selection or everyone. Make a failed selection unmistakable before allowing a follow-up field order. Rally restores the same slot. Keep explicit access to companies beyond nine and late reinforcements. Do not consume nine permanent tiles to solve an identity problem.

Distinguish selectability from headcount. A surviving soldier may be fleeing, held, sheltered, down or unable to execute the requested action. Consult command eligibility before promising obedience. A routed company can still be meaningful for rally. Avoid disabling the exact action that might recover it.

## Where the time goes

| Moment | Read or inferred pressure | Proposed smallest useful change |
| --- | --- | --- |
| Notice | A close shot can hide a second front. A caption can compete with the clash. | A short directional cue tied to a visible friendly change. Bundle repeated losses. Let the player choose to look. |
| Locate | A list name gives little spatial context when troops overlap or are off-screen. | Hover or tap a compact company mark to outline it on the field. Explicit second action centers it. Preserve camera return. |
| Select | Numeric identities can shift. Box selection may catch the wrong group under pressure. | Stable slots, clear selected name and count, distinct nothing/one/several/all states. Allow one-action return to a previous group. |
| Decide | The player already knows the destination. Searching a menu costs time. | Keep direct move, attack and drawn formation on the field. Show contextual actions only for the active selection. Keep specialist orders discoverable. |
| Send | A right click near a moving enemy can have different intent from a move to ground. | Show the resolved verb and target before release. Give a clear cancel path. Preserve an explicit ground move near an enemy. |
| Confirm | Queued, dispatched, arrived and chosen action are different facts. | One evolving receipt by the selected company. Show why a command is waiting, superseded or impossible. Keep the full history behind inspection. |
| Return | The battle moves while the player is reading. | Keep the previous zoom and bearing. Resume directed shots only by choice. Let an unimportant receipt fade. |

Existing pieces worth keeping include the waiting-order replacement logic, conditional orders, preview, runner progress, last reports and arrival banners in [reins.gd](../fight/reins.gd). Connect them before adding another overlay. An order that arrived can still fail to produce movement. Avoid reporting “charging” just because the runner arrived.

## Menus by job

**Home.** [front.gd](../fight/front.gd) already offers Quick battle, Challenge an AI, Watch a battle, First Crossing, A whole war and manual placement on desktop, plus a possible resume. Some labels describe a role, some a scenario and some a setup method. A new player may have to learn the project vocabulary before choosing. Try clearer descriptions or a remembered last matchup before adding another page. Keep First Crossing directly reachable. Name a primary action for the current situation and make returning safe.

**Matchup.** Let the player see at a glance who leads each side, the objective, whether this is live or deployment-only, history policy and potential cost. Keep connection diagnostics, network details and model configuration behind the affected seat. A disconnect should preserve the other choices.

**Deployment.** In [camp.gd](../fight/camp.gd) start with _build and _fill_shop. Keep terrain, price remaining and the selected formation visible together. Inspect a counter or prediction when needed. Preserve the deployment when backing out of a detail. Try a quick repeat of a previously legal formation. Never quietly spend credits or replace an army.

**Battle.** Default to the field. The common path needs a selection, a destination and acknowledgement. Keep infrequent diplomacy, advanced orders and detailed statistics available without displaying the whole catalog. Let a watcher hide the interface. A spectator changing to command needs immediate orientation, not the entire setup again.

**Verdict.** Lead with what decided it and the next interesting choice. Reproduce the same fight, change a deployment or invite a thinking rival back. Label missing live reactions and any potential provider use. Deep evidence and historical detail can remain one inspection away.

**Touch and small windows.** [touch.gd](../fight/touch.gd) maps hold to right click after 0.45 seconds and distinguishes drag from scroll. Make preview and cancellation visible before release. Allow explicit destination mode when holding over crowded units is impractical. A finger hides the target, so offset the feedback. Keep important actions usable without hover. Test designs against narrow landscape, desktop, long names and larger text when implementation is requested.

For every menu proposal, explain what leaves the default view, which decision gets faster and how the less frequent action is recovered. A bigger touch target may help. A bigger permanent panel may hide the very formation being ordered. A smaller panel with unreadable text is also a failure. Avoid arbitrary button quotas.

## Separate the clocks

[reins.gd](../fight/reins.gd) 966–994 holds waiting orders while paused. [fight.gd](../fight/fight.gd) 2014–2017 toggles pause back to normal speed and 2028–2042 reports pace and advances simulation time. Local controls, simulated runner time, provider wall time and host acceptance are different. A speed report alone does not prove equal thinking time.

- **Solo commander candidate.** Offer a deliberate planning hold or toggle using existing speed controls. Preserve the previous speed on release, including slow play. Let the human inspect, stage, revise and cancel while stopped. Preview the actual queue. Resume intentionally. No automatic slowdown on every alert. Check for conflicts with chat, menu focus and camera movement.
- **Live human vs AI.** Declare the policy before the match. Slowing simulation can give a remote model additional wall time. Trace wake, in-flight response, order acceptance, delivery and timeout separately. Consider bounded shared decision windows or a labeled assisted mode. An in-flight provider request may still finish and cost money. Do not promise a provider pause or silently spend extra calls.
- **Friends.** Local inspection must never silently freeze another player. Shared pauses need an agreed rule and visible resume state. Allow a person to delegate a wing under standing orders if they prefer real-time play.
- **Spectator and replay.** Separate playback controls from live authority. A viewer may inspect recorded action without changing a live competitive clock. No privileged tactical observations should leak into restricted command seats.

More time is a design choice. Stable selection is a usability issue. Fixing the latter should help even where pausing is forbidden. If players still struggle despite locating the right troops quickly, compare staged planning with delegation before changing all movement speeds.

## Evidence for a future implementation

These are scenarios for later review, not tests performed for this PR or mandatory pauses between tasks.

1. Lose company 2 while watching a charge. Press 3 for the reserve, then press the now-unavailable 2 and issue a move. Confirm that no unintended company marches. Rally 2 and repeat.
2. While zoomed in away from the threatened wing, find it, send relief and return. Notice lost camera context, panel obstruction, wrong recipients and time until the player knows the runner left.
3. Stage two orders in slow play, pause, replace one, resume. Compare the queued recipients, delivery times and an arriving model response against the announced rules.
4. Do the same rescue on touch without a keyboard. Check selection under a finger and the escape route from an accidental drag.
5. Let someone watch a close battle without instruction. Ask what they would do differently. If the answer is mainly “find the controls sooner,” the interaction still owns too much of the fight.

Record the first avoidable delay, wrong orders and recovery, rather than optimizing click count in isolation. Keep any new measurements local and proportionate. No always-on telemetry is needed.
