# 001 · Build on a fork of Legiomachia

> Archived 2026-12-27. Superseded: on 2026-12-26 the owner said yes to the Godot game in `fight/`.

Status: **proposed** by Claude, 2026-12-26. The maintainer decides. F-06, written before F-02 (nobody has judged the look on a real screen).

## Recommendation

Fork Legiomachia and keep its simulation. Spend our effort on the AI general, army setup and the look of a clash. This replaces my earlier suggestion of Godot.

## Why

- It already has what would take longest to make: formations, morale, routing, chains of command, melee, ragdolls, 19 maps and a camera.
- A regiment is placed with one call, `b.reg(team, type, cols, rows, x, z, name)` (`src/eras/deploy.js`). An AI's army can be a list of those calls with a price per soldier. That is the draft-and-place game without a new editor.
- It installs, builds and runs offline on Linux ([F-01](../evidence/F-01.md)) under MIT with no art files ([F-03](../evidence/F-03.md)).
- Fair control looks possible from an outside adapter for one field battle ([follow-up](../evidence/F-04-control.md)). Visibility, order records and a spectator view are still real work.

Godot with Jolt gives better physics and a blank page: formations, pathing, morale and combat would all be ours to write. Pick it only if the look here cannot be fixed.

## What it does not give us

| Owner wants | What's there | Cost to close |
| --- | --- | --- |
| Gore | Blood particles only | Severed limbs are feasible because figures are built in code from joints; effort unmeasured |
| Physics | Flinch and nudge while alive; ragdoll on knockdown or death | Good enough for crowds unless close-ups say otherwise |
| Any map | Maps are written as code; no import | A map format later. One field first |
| Fair replay | Browser step size follows frame rate | One fixed-step authoritative run, and the screen only shows it |

It is also young (first commit September 2026), so expect to maintain our fork rather than track upstream.

## How an AI general would command

1. **Before the battle:** it picks regiments within a budget, places them and writes a short plan the audience can read.
2. **Standing orders with triggers:** "hold until their cavalry commits, then charge their left". The game runs the triggers, so no model is polled while nothing happens.
3. **Interventions on events only:** a wing breaks, the reserve is needed, a flank appears. Team-capped. Silence keeps the current orders.
4. **What it sees:** its own regiments in full, enemy regiments only when in sight, never individual soldiers.
5. **After:** plan against what happened. That comparison is the argument friends will have.

One host process runs the battle; agents reach it through the existing Towers seats; browsers watch.

## What would change this

- Close up, a clash reads as dolls falling over, and animation work cannot fix it.
- The frame rate on the target machine is poor at a few hundred soldiers.
- Filtering the view or running the screen from a separate authoritative run turns into a rewrite.

## Next

Watch a battle up close (F-02). If it passes: one agent-written army placed on the field and fought against the built-in one.
