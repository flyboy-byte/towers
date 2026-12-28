# Build time before battle: scope (2026-12-27)

**Proposed, nothing built.** The owner likes the idea and has decided nothing else. From reading the code; the only thing run was adding up the ready army files. Status lives in [the plan](../PLAN.md).

## Recommendation

1. **Build the assembly animation.** It is looks only and fits in the 4 seconds the men already stand still at the start.
2. **Do not add build points everywhere. Try them on the keep only, behind a flag:** 80 each side, leftover worth nothing, ram 40, siege tower 30. Open fields, contests and wars stay as they are.

## Today (READ)

| Work | Credits | Where and who |
| --- | --- | --- |
| Stakes, ditch, barricade, wagons, caltrops | 3, 4, 6, 11, 2 a metre (2 to 20 m) | Any map, either side |
| Mantlet; two assault ladders | 14; 6 | Any map, either side |
| Stone wall, gate, stone tower | 10, 14, 16 a metre | Any map, either side (the keep's own are free) |
| Ram; siege tower (`belfry`) | 180; 200 | Keep attacker only |

- **One purse** pays for men and works (1000 to 5000, usually 3000 in the duel). **12 pieces** a side at most.
- **A separate allotment already exists** where men are not bought: same-army contests give 80 for works (keep attacker 400), and a war lord on their own land gets 80.
- On the keep, ram plus siege tower is 380: 38% of a 1000 purse, 13% of 3000.
- The ready keep armies are not equal: the attacker's costs 1628 (422 of it engines), the defender's 977 (RAN, summed). The game does not check army files against the purse.

## Part 1: watching it go up

| Piece | What you see |
| --- | --- |
| Stakes, barricade, mantlet, wagons | Tip up from the ground one after another, a knock each |
| Ditch | Sinks and its bank rises |
| Ram, siege tower | Go up in three stages |
| Keep walls, anything already there | Nothing; only bought works |

- **When:** after the reveal card (which covers the field), during the first 4 battle seconds, when nobody moves anyway. No new step or button, nothing to skip, no wait when there are no works.
- **Reuses** the meshes in `fieldworks.gd` and `engines.gd`. Each piece is one mesh, so it moves as a whole; stakes going in one by one would need the builders reworked.
- **Men working** comes second. There is a hammering-like swing (`overhead`, `chop`) but no digging pose and no shovel.
- **Same seed, same battle:** only `WorksView` moves nodes; `Works` is already complete. New figures or dust would throw Godot's shared dice and change the battle ([why](ARCHITECTURE.md#things-that-break-easily)), so they need the dice reseeded just before the first tick. Check with the `--quick` `CHECK` lines.
- **Cost:** at most 24 nodes moving for 4 seconds (INFERRED: tiny). Frame rate UNCHECKED.

## Part 2: could a side be disadvantaged?

**Yes, if the two sides get different use from the same number.** Leftover points cost nothing, but the other side got something free. A horse army is the clear case: its own stakes and ditches stop its own horses. A computer or small model that sends no works loses the whole share. The most it can lose is the allotment: 80 is 3% of a 3000 purse, 8% of 1000.

The keep is already unequal by role and is left out of the general rankings, so it is the safe place to try.

| Option | Decision gained | A watcher sees | Who can lose out | Fairness |
| --- | --- | --- | --- | --- |
| a. One purse (now) | Men or works | Whatever was bought | Keep attacker pays much for engines | Equal money, simple |
| b. Equal allotment everywhere | Which works | Works in most battles | Horse armies, weak models, open fields | Equal number, unequal use |
| c. Works take time (later start, tired men) | Works or fresh men | Waiting, tired soldiers | Whoever builds, hard to foresee | New rules to balance; skip |
| **d. Allotment on the keep, by role** | Attacker: which ways in. Defender: where to block the yard | Every siege has visible preparations | Attacker who sends nothing | Same 80, own catalogue each |

**Proposed build prices** (ram and tower are the owner's numbers):

| Attacker | Points | Defender (walls free) | Points |
| --- | --- | --- | --- |
| Ram | 40 | Stakes, ditch, barricade, wagons, caltrops | today's price: 1 point = 1 credit |
| Siege tower | 30 | Mantlet | 10 |
| Two ladders, or a mantlet | 10 | | |

**Why 80 and not 100:** at 100, ram and tower leave 30, so the attacker takes everything and decides nothing. At 80:

| Attacker takes | Ways in |
| --- | --- |
| Ram, tower, 1 mantlet | Gate and wall, little cover |
| Ram, 1 ladder pair, 3 mantlets | Gate and wall, well covered |
| Tower, 2 ladder pairs, 3 mantlets | Wall twice, gate stays shut |

The risk: engines stop costing gold, so the attacker gets up to 380 more credits of men than today. That is a buff to the side whose balance is already unsettled ([battles](BATTLES.md)). Stone wall, gate and tower stay gold only: nobody raises stone overnight.

## What else it touches

| Part | Change under the flag |
| --- | --- |
| AI generals | One number and a price list in the briefing; `submit_plan` replies with points unused |
| Hand placing | On the keep only: "3000 gold · 80 build"; engine buttons priced in build |
| Rules | `fightroom.py`, `room.gd` (phone), `prices.json`; the computer attacker's army must fit 80 |
| Ready army `siege_storm` | Has 100 points of works: drop two mantlets |
| Saved plans, old army files | Same format. Flag off, nothing changes. Flag on, an over-budget plan is refused with the amount |
| War campaign | Untouched (its 80 on home land already works this way) |
| Same-army keep | Attacker's 400 becomes 80 |
| Comparisons | Tag the battles with their own rules version so they never mix with one-purse sieges |

## Cheapest experiment, smallest first

| Step | Do | Keep if | Drop if |
| --- | --- | --- | --- |
| 0 | No code: one `towers --same` battle on the Keep (UNCHECKED that the menu offers it) | Free works feel good | They feel like a given |
| 1 | The rise animation | The owner watches it to the end by the third battle | It hides the reveal or drags |
| 2 | `--build-points`, keep only; three scripted sieges, one per row above, against `siege_hold`, plus one flag-off | The three picks play differently | One pick is plainly best, or the attacker now walks in |
| 3 | The owner plays one siege by hand and one against an AI general | He wants to choose again | The second number is clutter |

Three or four battles show whether it is felt, not whether it is balanced.

## Open for the owner

1. Keep only for now, or must open fields have build points too?
2. At 80 the attacker can still have both engines. Should that stay, or should choosing one mean losing the other?
