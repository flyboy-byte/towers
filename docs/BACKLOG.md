# What the audits found

Every actionable finding from the four audits in [audit/](audit/), sorted by what the player feels. [PLAN.md](../PLAN.md) says what is being worked on; this is where the next item comes from. Status is from **reading the code on 2026-12-27**, not from playing. C = command, T = troops, W = weekend, P = polish.

## 1. Giving orders

Built 2026-12-27, not yet played: nothing / selected / everyone are separate; newer waiting orders replace older ones for the same companies, "later" never pushes out "now", a fifth is refused; right-click moves or attacks (order wheel removed), with the targets outlined first; Hold, Charge, Fall back and More, the rest behind More; flags and paths for moves, "Order received" on arrival, the captains' latest report on the panel; formation, target, timing, guard, fake retreat, swap, pause and speed; runner wait in battle time.

Open:
- "Order received" also shows when an order came too late (the report line says so) (P)
- A flag or mark for attack orders, not only moves (P)
- Hide the rest of the interface while only watching (P)
- One line: enemy seen by kind, and what is killing you (C)
- A waiting offer shows a countdown until answered (C)
- Generals keep thinking in real time while the player pauses or slows (C, W)
- Check the panel on a real screen and the phone's hold gesture (P)

## 2. Surrender and exchange

Open:
- Banner marked and cause named before men give up, with an answer offered ("isolated: open a retreat") (P, W)
- Count separately: killed, fled, gave up, stayed, hurt, exchanged, lost (P, W)
- Company as what is shown, each man still judged himself; nobody far off is captured for sharing a name (P)
- Sworn quarter honoured by itself, breaking it deliberate; a choice only where no terms exist (P)
- One exchange offer at a lull with numbers, names and effect; each prisoner counted once (P)
- Play once before touching the threshold; compare the same collapse with and without terms (P, W)
- Test: wounded loner, rout, fake retreat, successful rescue (P)

## 3. Siege ending

Open:
- Ring shown: both counts, progress of 10, rising or falling (today one text line) (W, P)
- Knocked-down men decide nothing, on either side (W)
- Attackers qualifying at time-out get one unbroken try; old rule stays selectable while testing (W, P)
- Say "held at great cost", losses beside the winner (W)
- Test: ring empty, tied, 9.5 s held, defenders arriving in overtime, breach with no troops (W, P)

## 4. Soldiers acting sensibly

Open:
- Holding men leave their place to help, but toward their own target, not the friend in trouble (T)
- Bogged riders wheel out toward their own side, sometimes through the enemy (T)
- Shooters cannot shoot while falling back; falling back goes straight back, showing backs to flankers (T)
- Hurt men and fire break walls and formations for good (T)
- Standard bearer has no keeping-behind sense (T)
- Fire-pot thrower refuses any throw with a friend near, so he mostly stands (T)
- Heavy spearman's throw is blocked by his own front rank (T)
- Ballista cap is 3 per 1000 credit, so up to 15 at 5000: play decides whether that is too many (T)
- Price against worth: shield, lancer, heavy spear, fire-pot, surgeon, berserker, sword look weak; archer, halberd strong. From seven small battles on an older build: recount before changing (T)
- Nothing tallies damage blocked, wounds healed or men sent back, so support troops' worth is invisible (T)

Done: ballista stopped by walls and woods; board names "cut off" and flanked; officers join a company when placed; axemen never flee. Not rechecked: whether "cut off" still fires too often and flank warnings too rarely.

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
