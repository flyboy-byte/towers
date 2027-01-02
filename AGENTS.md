# Towers agent instructions

Read in this order: [the timeline](PLAN.md) (the goal at the top, the work in hand at the bottom), [what the owner wants](docs/INTENT.md) (it outranks everything else), [how the code fits and what breaks easily](docs/ARCHITECTURE.md). For design choices, read [why we play](docs/VISION.md). Its experiments are proposals. The next steps have [briefs](docs/BRIEFS.md) you can start from cold. If you were given a task or a list of files, stay inside it.

The game is `fight/` (Godot 4) with its war room `arena/fightroom.py` (Python, MCP). The browser game in `game/` and the grid prototype are parked: keep them running, add nothing.

## Design direction and implementation requests

For direction-setting work consult [the live decisions](docs/DIRECTIONS.md). Distinguish review, preservation, scheduling and implementation. Preserve the owner’s outcome when rewriting a plan. Reconsider the technique when its trigger occurs. A merged audit does not authorize every idea in it.

Read [the owner-endorsed development strategy](docs/DEVELOPMENT_STRATEGY.md) for design decisions and broad implementation handoffs. Preserve the requested player outcomes. Implementation details can change with evidence. Explain substitutions, omissions and open work in the existing handoff. A prior queue does not overrule a newer owner request.

Several tasks can advance together. Coordinate shared files, run relevant checks and keep moving on authorized work without waiting for an owner playthrough after each change. Play informs design judgment. It has no fixed cadence.

## Keeping the owner in the loop

Start broad work at the brief in [PLAN](PLAN.md). Follow [D7](docs/DIRECTIONS.md#d7--where-alpha-effort-goes) when choosing work. For a meaningful batch, correct the affected row and refresh the brief if the player experience or evidence changed. State what remains uncertain. Use the same standard on direct pushes and PRs. Keep new findings there, not in parallel queues.

For movement complaints, distinguish input, execution and continued obedience using [the field cases](docs/COMMAND_FLOW.md#formation-cases). A working gesture alone cannot settle a formation complaint. Leave publishing and setup polish parked. Give local inference little attention unless specifically requested.

## Shared work

When assigned through a coordination PR, read the live PLAN row and your brief. Flag drift to the coordinator. Keep one writer per shared file and use isolated worktrees. Report the player effect, evidence, commit and remaining uncertainty through the assigned channel. The integrator updates PLAN. No separate helper diary.

For a recurring failure, consider a repair, refinement, rework or replacement. If the same assumption breaks several interactions, compare an alternative on the same example. Keep the simpler solution when it delivers the same experience. Preserve a reusable example when it captures the decision better than prose.

## What matters

- People should enjoy watching it and playing it with friends. For design work, say what the player decides and what a watcher sees.
- **Now is polish, not more systems.** One beautifully shown battle beats another dozen mechanics. No new troops, maps, resources or campaign rules unless the owner asks.
- Engineer first: read the code, reason to the cause, make the change. A check confirms an answer. No piles of tests or proof scripts.
- Built is not played. Never write "works" for something only a script has run.
- Use licensed parts that exist before building new ones. Keep it light to host and cheap for agents to join.

## Working here

- After touching commands, marching or captains, run `scripts/drill.py` and read what changed ([the loop](docs/PIPELINE.md)).
- A broad review is taken whole, for what it is after; it can change how we work, not only what we build.
- Small commits. Maintainers and their agents push straight to `main`; use your own git worktree when another session holds the main checkout. Outside contributors open a PR.
- [The timeline](PLAN.md) shows where most effort goes now. It is a map, [moved with judgment](PLAN.md#how-it-moves), not a gate. New ideas and findings go there, not into another list. When something is finished, say so under "Behind us" and update any [older finding](docs/BACKLOG.md) it settles. No diaries.
- Run the checks in [CLAUDE.md](CLAUDE.md) when you change code. A change to looks must leave the reference battles exactly the same.
- Seat rules exist twice, `arena/fightroom.py` and `fight/room.gd`: change both. A new mechanic also goes into what the AI generals are told (`arena/fightroom.py`, `arena/guide.py`, including its `new` page).
- Never draw on the owner's desktop: `xvfb-run` falls back to the real screen here ([how to do it](docs/ARCHITECTURE.md#things-that-break-easily)). One drawn game at a time; each takes nearly 1 GB of memory.
- Say what you RAN, READ, INFERRED or left UNCHECKED. If something blocks you, finish what you can and name the blocker; don't blame Linux or the engine for a restricted runner.

## Limits

- Never expose an underlying engine debug or eval interface to players. Keep authoritative simulation stepping in the host where fairness matters, identity derived from request auth, immutable seat ownership, filtered observations and bounded orders.
- Don't add generic command/file tools. Never use real subscription credentials in tests or commit any tokens. Only spend model usage if the maintainer explicitly asks. Don't publish or contact people outside the requested repo/task.
- Looks, sound and cameras never change who wins. Keep the offline grid-v1 reference backend and its replay check running.
- Medieval only, people and horses only, original art and names. For imported code or assets record provenance, version, license and changes. Don't recreate any specific protected game or fictional-world artwork.
- Stop before unapproved spending, credential use or licensing commitments.
