# What the audits found

Every actionable finding from the four audits in [audit/](audit/), sorted by what the player feels. [PLAN.md](../PLAN.md) says what is being worked on; this is where the next item comes from. Status is from **reading the code on 2026-12-27**, not from playing. C = command, T = troops, W = weekend, P = polish.

## 1. Giving orders

Open:
- Nothing selected, selected, everyone: make them three things; today nothing selected means the whole army (P)
- A new order for the same companies, picked in any order, replaces the waiting one; never recall a sent runner; a "later" order never silently replaces a "now" one (P)
- Test a fifth waiting order (the oldest is dropped) and an order already riding (P)
- One gesture each: click selects, right-click ground moves, right-click enemy attacks, Escape closes; four buttons, the rest under *more*; inspecting a man keeps the selection (P)
- Right-click must not mean two things (wheel and move); dragging for a line must not steal clicks; Shift-pan and touch stay separate (P)
- Attacking a man means his whole kind on that wing: show that area before sending (P)
- Destination flag and path; flag changes when the runner leaves; company marked on arrival; a dead or replaced order says why (P)
- Hide the rest of the interface while only watching (P)
- Show the player the reports the AI reads: "order came too late", "3 turned back" (C)
- One line: enemy seen by kind, and what is killing you (C)
- A waiting offer shows a countdown until answered (C)
- Generals keep thinking in real time while the player pauses or slows (C, W)

Done: formation, target and "later" choices; guard, fake retreat and swap; pause and speed buttons; runner wait counts battle time; orders-left count; shaken companies named on the board. These were added as more controls, which is part of today's clutter: keep the ability, hide the buttons.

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
- **Saved wars choose differently after reload** (save the random state, version the save, keep old saves working) (W)
- Battle log records build, engine, rules, purse, memory, champions and model calls (W)
- Sort cut-short games: rematch, crash, timeout, dull (W)
- `arena.fairness`: call it seat appearances; keep siege sides out of the ranking (W)
- Comparing AIs: same build, study off, same money, swap sides on one seed; keep that apart from the learning games (W)
- Learned history is stored by colour: check what a new general on that colour inherits (W)
- The AI studies your last games by default and you learn nothing about it: show its habits, or make fresh the default (C)
- Same commands, legal and illegal, run against `fightroom.py` and `room.gd` (P)

## 6. Nobody has tried

- A full war by hand or live agents; restart it midway (W)
- A cousin or friend on a phone: reconnect, delay, setup (W); Android app on a real phone (P)
- Frame rate at 50, 100, 200 a side on the owner's screen; a second machine (W)
- One recorded close fight: banners against the new ground, what hides what, sound, missed clicks (P)
- An agent disconnecting mid-battle (W)

## Method (how to work)

One owner for `reins.gd`; one active task, played by the owner before the next; scripted armies for repeats and one Sol match as the final check; ask afterwards which decision mattered; back up the saves folder before a new build; no new troops, resources, maps or rewrite (P, W).
