# F-04 follow-up · Can a thin adapter control Legiomachia fairly?

Status: complete, source-only (nothing run). 2026-12-26, Claude. Answers session B of the [handoff](../archive/HANDOFF.md). Upstream `e3ee9c5`; Towers reviewed at `9843c99`. Paths are under upstream `src/`.

**Verdict: yes for one field battle with medieval armies, probably without patching upstream.** The adapter has to own authority, visibility and order records itself.

## Who can change a regiment's orders

| Source | Effect on a player's regiment | Adapter answer |
| --- | --- | --- |
| Player `issue` (`sim/world.js`) | Delayed; a newer order replaces the pending one | Never re-send an identical order |
| Built-in commander | Skips `manual` regiments (`sim/command.js:291,305`) | Keep `manual` true |
| Rally (`sim/ai/regiment.js:79-81`) | Clears `manual` | Set it again after each step for owned regiments |
| Army collapse (`sim/command.js:80-88`) | Forces rout when badly outnumbered | A game rule. Keep it and report it |
| Following a leader (`sim/ai/regiment.js:84,188`) | Resets order to `hold` every tick | The general's guard cannot be ordered; don't offer it |
| Target dies or move arrives (`sim/ai/regiment.js`) | Falls back to `hold` | Local behavior. Report as finished |
| Carthage event (`eras/carthage.js:63-68`) | Takes over cavalry | Not used with `europe-mid` on both sides |

No patch is needed because each fix is a write or a filter from outside, between steps.

**One catch for the owner's autonomy goal:** `manual` does two jobs. It marks who commands, and it also switches off some sensible automatic moves, such as flood evacuation (`sim/dynamics.js:85`) and feigned-retreat spacing (`sim/command.js:263`). Individual soldiers still fight, flinch, cover friends and rout on their own. If regiments should also save themselves while owned, upstream needs the two meanings split. That would be a real patch.

## An order's record

Regiments have a stable `id` (`sim/agent.js:174`). The adapter stores seat, sequence, tick seen, regiment, action and tick accepted. It can wrap `applyOrder` from outside for the applied tick. Superseded: replaced while pending. No longer applicable: the regiment is dead or routing at apply time. Since routing can overwrite an applied order, report current order separately from the last one applied.

## What a commander may see

| Own regiments | Enemy regiments in sight |
| --- | --- |
| id, type, men left of initial, centre, facing, current and pending order, engaged, morale, stamina, share fleeing | type, rough count, centre, facing |

Never: enemy morale, orders, stamina, pending orders, reserve status, or anything out of sight. All fields exist on the regiment (`sim/ai/regiment.js:41`).

The simulator has no fog of war. Soldiers only limit how far they look, scaled by weather and smoke (`sim/world.js:258-259`). The adapter must decide "in sight" itself, for example by distance from any own soldier. Hills and woods would not hide anyone without extra work.

## The reason that would make us abandon this

The browser runs the simulation and draws from its live objects (`main.js`). A player watching that way holds the whole truth. Fair remote play needs the host to run the only simulation and send the screen an approved view. If the renderer can't draw from such a view without a rewrite, keep matches host-screen only or reopen the choice. That is the next thing to read, and it matters more than the order fixes.

## Addendum: can the screen draw from an approved view?

READ and INFERRED by a Sonnet agent at `e3ee9c5`; nothing run. **Medium work for a field battle, not a rewrite.**

- The renderer, minimap, sound and camera read live sim objects (`render/bodies.js:556-665`, `ui/minimap.js:66`, `audio/sound.js:163-190`, `camera/camera.js:202-313`), and the panels show enemy morale and orders (`main.js:636-718`).
- Route: keep `bodies.js` and fill never-stepped stand-in soldiers from host snapshots. Roughly 400-600 new lines and 100 changed. Effects such as blood must be sent as events.
- Size by arithmetic: about 6 kB per snapshot at 500 soldiers, about 63 kB/s per player at 10 a second.
- Use a different cosmetic seed on the client, or it can derive hidden enemy details.
- Strongest doubt: animation depends on a lot of changing sim state, so sampled snapshots may smear attacks and deaths.
- Cheaper fallback: players get a top-down map of what they may see, and 3D stays on the host screen or after the match.
