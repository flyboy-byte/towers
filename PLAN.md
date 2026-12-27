# Towers · where it stands

**Working again, 2026-12-27.** Playable and pushed. [What the owner wants](docs/INTENT.md) outranks everything here.

## Play it

`fight/install.sh` once, then open **Towers**. After pulling changes, close it fully and open it again. Rules and controls: [fight/README.md](fight/README.md).

## What works

- Fight the computer, an AI general (Sol, Sonnet, Opus, or your own over MCP), watch two AIs, or start a war of 2 to 4 lords.
- Nine fields, one of them a keep to storm with a ram, siege towers and rolling mantlets.
- Flanks and isolation break companies; a once-per-battle withdrawal; medic tents, quarter and prisoner exchange; Haiku champions inside single soldiers.
- AI generals show their reasoning, write the summary when they win, and remember past battles after a restart.
- Purses from 1000 to 5000.

Results so far: [docs/BATTLES.md](docs/BATTLES.md).

## Just merged, not yet seen (2026-12-27)

Shelby's work is in: a near-photoreal look from CC0 scans, men sheltering behind shields under arrows, and a first Android version (touch controls, play without a war room, build preset). Nobody has judged the look or the frame rate on screen, or run it on a phone. The seat rules now exist twice (`arena/fightroom.py` and `fight/room.gd`): change both together.

## The main job now: from working to fun (owner, 2026-12-27)

The new look is liked. The mechanics are rough, and playing by hand is a mess.

**What is wrong, in one line:** there are many mechanics and none feels finished. A mechanic is finished when a watcher **sees** it happen, **knows why**, and a player **had a say** in it, with one obvious action.

| Mechanic | See it | Know why | Have a say |
| --- | --- | --- | --- |
| Selecting and ordering | weak: markers and panels compete | weak | **bad by hand**; fine for AIs |
| Surrender | men slip away to a pen | no | none |
| Exchange | men walk back | barely | one tick before battle |
| Medic tents | labelled ring | partly | where to pitch it |
| Flanks and being cut off | a text reason | partly | yes, but orders are slow to give |
| Siege | engines and ring | the clock ending is unclear | placement, then little |

The "see it / know why / have a say" marks are a first judgement from the code and battle logs, for the owner to correct.

The shape of the work comes from the [polish review](docs/audit/2026-12-27-polish.md), which is better than the first draft here. The aim: **a decision should feel consequential.** The test case is moving reserves to save a flank: spot the danger, answer fast, watch whether runners and men arrive in time.

**1. One order you can trust** (first patch, no combat or timing changes)
- *Nothing selected*, *selected* and *everyone* are three different things. Nothing selected sends nothing; everyone has its own button. Today an empty selection means the whole army.
- A new order to the same companies replaces the waiting one whatever order they were picked in. Today it can spend a runner on the old one.
- A sent runner is never recalled silently, and a "later" order never quietly replaces an immediate one.

**2. One gesture per command**
- Click a soldier or banner: that company, with name and strength. Right-click ground: move, with a flag and path. Right-click an enemy: attack, showing how wide the target is. Escape: close or deselect.
- Four buttons (hold, charge, fall back, more). The other orders live under *more* only, not also on a right-click wheel. Inspecting a soldier does not drop the selection.
- The flag changes when the runner leaves; the company is marked when the order arrives.
- Passes when, in four of five tries, the first move order works and no order goes to the whole army by accident. Clicks per minute is not the goal.

**3. Surrender with a warning**
- First only show the causes, without changing numbers: the banner marked, the reason named, a possible answer offered. Then count who escaped, gave up, stayed, was hurt. Play before changing the threshold.
- Quarter already sworn is honoured by itself; breaking it is a deliberate act. A real choice only where no terms are agreed.
- One exchange proposal at a lull, with numbers, notable names and what accepting does. Every prisoner counted exactly once.

**4. A siege climax**
- Show both eligible counts and progress from 0 to 10; knocked-down men do not count, for either side.
- Then one change: attackers who qualify when time ends get one unbroken attempt. No casualty victory. Show the cost beside the winner.

**Alongside, without slowing this:** fix the saved-war divergence; run the same legal and illegal commands against `arena/fightroom.py` and `fight/room.gd`; one recorded close fight to check the new textures, banners and clicks.

**Rules for this stretch:** one person owns `reins.gd`; one task is active and the owner plays it before the next; local scripted armies for repeats, one Sol match as the final check. No new troops, resources, maps or native rewrite.

Seen 2026-12-27: in the owner's own battle 40 of 145 men gave up and 100 died, after the rule was already tightened.

Everything else the four audits found, with what is done and what is open: [docs/BACKLOG.md](docs/BACKLOG.md).

## Next, in order ([weekend audit](docs/audit/2026-12-27-weekend.md))

0. **Look at the new graphics on the real screen.** If they stutter or hide what the men are doing, that comes first.

1. **Saved wars change their future.** After a reload the computer lords give different orders (reproduced by the audit). Save the random generator's state with the war.
2. **The keep needs a clear finish.** Show attackers and defenders in the ring and progress out of ten. Try overtime: if the attackers qualify when time runs out, they get one unbroken attempt. Do knocked-down men count? Decide, the same for both sides.
3. **Records that can be compared.** Log the build, rules and seed with each battle; count seats, not models, in `arena.fairness`.
4. **Surrender rate and command speed**, person against AI: play and judge.
5. **Play what nobody has:** a full war, a friend on a phone, 200 a side on screen, sound.

## Later, if wanted

Recruiting mid-battle · fuller parley · medic banners and more terms · tired men and reserves · champion duels · taking the standard · computer armies that plan sieges · battle replays · one scarce thing in wars.

## Old papers

[HANDOFF](docs/HANDOFF.md) says how it fits together. [The two audits](docs/audit/) are a snapshot from 2026-12-26, much of it since fixed. `docs/ROADMAP.md` and the other design papers belong to the older browser game.
