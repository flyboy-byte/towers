# What the audits found

Every actionable finding from the four audits in [audit/](audit/), sorted by what the player feels. [PLAN.md](../PLAN.md) says what is being worked on; this is where the next item comes from. Status is from **reading the code on 2026-12-27**, not from playing. C = command, T = troops, W = weekend, P = polish.

## 1. Giving orders

Built 2026-12-27, not yet played: nothing / selected / everyone are separate; newer waiting orders replace older ones for the same companies, "later" never pushes out "now", a fifth is refused; right-click moves or attacks (order wheel removed), with the targets outlined first; Hold, Charge, Fall back and More, the rest behind More; flags and paths for moves, "Order received", "Too late" or "Order lapsed" on arrival, the captains' latest report on the panel; formation, target, timing, guard, fake retreat, swap, pause and speed; runner wait in battle time; charge marks; the last three captains' reports; a suggested answer when a picked company is cut off or flanked; a line of what you see and what is killing you; their offer counts down with Accept and Refuse.

Open:
- Hide the rest of the interface while only watching (P)
- Generals keep thinking in real time while the player pauses or slows (C, W)
- Check the panel on a real screen and the phone's hold gesture (P)

## 2. Surrender and exchange

Built 2026-12-27, not yet played: men give up only when really in trouble, kneel and drop arms first; sworn quarter is automatic; one exchange offer at a lull with numbers and names, accept or refuse; the end screen counts stayed, fled, killed, hurt, gave up, exchanged, lost; the banner names cut off or flanked.

Open:
- Play it: how often men give up now; does a generals' answer arrive inside a lull (P, W)
- Compare the same collapse with and without terms before touching thresholds (P, W)

## 3. Siege ending

Built 2026-12-27, not yet played: ring counts and progress of 10 with rising or falling; knocked-down men count for neither side; one unbroken last try at time-out (`--old-siege` restores the hard cut-off); the result says what it cost.

Open:
- Play it: tense or not, and whether the panel overlaps the phone's buttons (W, P)
- Cases to check by playing: empty ring, tied, overtime, breach with no troops (W, P)

## 4. Soldiers acting sensibly

Built 2026-12-27, not yet played: holding men help the friend in trouble; stuck riders break out away from the enemy; falling back keeps faces to close enemies; formations return after rest or fire; standard bearers keep behind; fire-pot and heavy spear throw; support work is counted; "cut off" is stricter and flank warnings easier.

Open:
- Ballista cap is 3 per 1000 credit, so up to 15 at 5000: play decides whether that is too many (T)
- Price against worth: recount from new battles before changing (T)

## 5. Saves and records

Open:
- Battle log also records rules and model calls (build, engine, purse, memory and champions are now recorded) (W)
- Sort cut-short games: rematch, crash, timeout, dull (W)
- Comparing AIs: same build, study off, same money, swap sides on one seed; keep that apart from the learning games (W)
- Learned history is stored by colour: check what a new general on that colour inherits (W)
- The AI studies your last games by default and you learn nothing about it: show its habits, or make fresh the default (C)

Done: saved wars keep their random state and format version, with legacy fallback and fresh credentials on reload (W); battle log records build revision (`git` short hash or `unknown`), Godot engine version if available, purse, and memory mode (`studied`/`fresh`) (`arena/journal.py`); `arena.fairness` labels the count column `Seat appearances` and excludes siege battles from the general ranking; compared `arena/fightroom.py` and `fight/room.gd` on legal/illegal orders (budget, cooldown, invalid move, conditional order, surrender) and fixed `when` falsy non-dict acceptance in `warroom.py` and trailing-newline group regex in `room.gd`.

## 6. Nobody has tried

- A full war by hand or live agents; restart it midway (W)
- A cousin or friend on a phone: reconnect, delay, setup (W); Android app on a real phone (P)
- Frame rate at 50, 100, 200 a side on the owner's screen; a second machine (W)
- One recorded close fight: banners against the new ground, what hides what, sound, missed clicks (P)
- An agent disconnecting mid-battle (W)

## Method (how to work)

One owner for `reins.gd`; one active task, played by the owner before the next; scripted armies for repeats and one Sol match as the final check; ask afterwards which decision mattered; back up the saves folder before a new build; no new troops, resources, maps or rewrite (P, W).
