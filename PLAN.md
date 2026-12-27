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

**Order:** controls first, because every other mechanic is judged through them. Then surrender and exchange together. Then the siege ending. Each is finished and played before the next starts. No new mechanics until then.

Proposed shape of the first three:

1. **Far simpler controls for the player.** One way to do things: click a company, right-click where to go or whom to fight. A small bar with four buttons (hold, charge, fall back, more) that appears only when something is selected; everything else in one right-click wheel. Smaller panels, a clear marker showing where the men will go and what they were told. Remove the second rows of buttons. AI play is unaffected.
2. **Surrender you can read.** A company gives up together, only when beaten and cut off: weapons dropped, kneeling, a banner lowered. The captor chooses: take them or not. Much rarer than now.
   Seen 2026-12-27: in the owner's own battle 40 of 145 men gave up and 100 died, after the rule was already tightened. The owner's first order came at 58 s and six were sent in 164 s, against about 150 men.
3. **Exchange as a moment.** An offer with names and numbers, accepted or refused, then the men walk home where you can see them. Not automatic at every lull.
4. **One thing at a time:** build one, the owner plays it, then the next.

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
