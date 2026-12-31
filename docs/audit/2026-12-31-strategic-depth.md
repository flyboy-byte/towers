# Does a better commander win? Strategic depth, 31 December 2026

**Status:** an assessment Logan asked for, read at `d2ddd5c`. Points 1, 2 and 5 were worked on the same day and the table below no longer holds: [what changed](../../PLAN.md) (row 3).

**Evidence and its limits.** The rules, orders, captains and computer general were read. Identical armies (54 men: shields, two sword companies, spears, archers, 6 riders) fought each other headless on the meadow with different written plans, both colours, captains on, 16 to 24 battles a pairing. The plans are mine and untuned, a plan is not a person who reacts, only one army and one field were tried, and no person played.

## Judgment

Today a better commander is mostly one who knows one thing: **do not attack, let them come, then charge.** Clever plans that split the army usually pay the cost of the split before they collect anything from it.

| Plan (same army both sides) | Against | Won |
| --- | --- | --- |
| Hold, charge when they are 8 m off | everyone charges | 24 of 24 |
| the same | everyone advances | 17 of 20 |
| Round both ends | the hold-then-charge plan | 0 of 16 |
| The computer general | the hold-then-charge plan | 1 of 16 |
| Feigned flight, wings held | everyone charges | 20 of 24 |
| Round both ends | everyone charges | 14 of 24 |
| Horse round to their archers | everyone charges | 12 of 24 |
| Reserve sent at 18 s / at 35 s | everyone charges | 7 / 3 of 24 |
| No orders at all | everyone charges | 5 of 24 |
| Press one wing, hold the other | everyone charges | 5 of 24 |
| Front holds in wall, both detachments go wide | everyone charges | 3 of 24 |
| Front holds in wall, reserve waits to 30 s | everyone charges | 1 of 24 |

Everyone charging against itself split 12 of 24, so neither colour is favoured here. With `--give-ground`, hold-then-charge still won 15 of 16.

| What should reward judgement | Does it today? |
| --- | --- |
| Positioning | Partly. Who receives the charge matters enormously, but it is one habit, not a reading of the ground |
| Reserves | No. A company held back is missing from a front that is gone about 15 s after contact |
| Deception | Possibly. The feign plan did well, but it also held three quarters of the army back, so the flight itself is not proven |
| Encirclement | Weakly. A coin flip against a charger, never against a waiting army |
| Terrain | Not tested. In the code: height changes blows by 0.8 to 1.25, woods hide beyond 12 m and slow men |
| Timing | Barely. In the reserve pair, later was simply worse |

**A beginner and an experienced player with the same army.** The beginner presses attack, or says nothing. The experienced player waits, then charges. After that lesson I found little left to learn: flanking, keeping a reserve and concentrating lost more than they won in these plans. A person who redirects in answer to what they see may do better than any written plan. That is the main thing left unmeasured.

## The five opportunities, by value

### 1. Make a detachment affordable
The root of the reserve, flank and timing results. Every manoeuvre takes men off the front at once and pays 10 to 20 s later, and the front does not last that long. **Give the front time**, by a cause in the bodies (D5): a man pushed back with his face to the enemy is busy defending, strikes less and is harder to kill, and his attacker has to step after him before the next blow. Ground alone does not do it (PLAN row 3). Done when relief sent on the warning wins clearly more often than no relief on the same seeds.

### 2. Give the attacker an answer to the waiting army
A single winning habit ends the thinking. Find why receiving wins so hard before changing anything. My guess from the code is that a charger arrives winded and strung out while the receiver is fresh and in ranks; it is a guess. Then let an attacker come up at a walk, in order, and charge together, have the computer general do so, and give waiting a price that already exists in the game: bows, and ground worth moving for (PLAN row 8). Done when neither "always wait" nor "always charge" beats most of the other plans.

### 3. Let a flank that arrives decide something
Surrounding should be the payoff for skill and today it trades evenly at best. A blow from behind hits harder, but a company only loses heart after several flanking blows or with many enemies behind it, and the marchers are absent meanwhile. Men attacked from two sides cannot turn, step back or make room, so that crush should show quickly. Check the march time too: a shorter or hidden way round may matter as much as the blow. Done when a well-timed flank wins clearly and a badly timed one loses.

### 4. Make hiding and pretending real choices
Each side sees every enemy within 50 m, so there is little to discover once the lines close up. The pieces exist: woods hide, plans are secret until locked, a feigning company looks like it is running, and the general has a suspicion for it. Put them where a player meets them: ground that screens a company on more than the wood maps, and a placing screen that says who will be seen. Then test feigned flight by itself, against a general who sometimes believes it. Done when two identical-looking openings can turn into different attacks.

### 5. Say whether the order was in time
Skill grows when the player can see the mistake. After the battle, one line for the decisive company: order given, runner arrived, men arrived, line broke. The chronicle already records who was free when a company turned, and "Back to before your last order" already offers the retry. Done when a player can say what they would do earlier next time. No new controls.

## What I would not add
New troops, morale meters, damage bonuses for flanking or for attacking, or more orders. The orders already there are enough to express every idea above.

## What would change my mind
A person with the same army beating hold-then-charge repeatedly by manoeuvre; or the same pairings coming out differently on ridge, wood or a second army. Either would mean the depth is there and only the written plans miss it.

It agrees with [the review of how a battle feels](2026-12-31-emotional-arc.md): the side that gets ahead stays ahead.

## Prompt for the session working on yielding ground

```text
Read docs/audit/2026-12-31-strategic-depth.md before going further with --give-ground.

The goal is not that a line moves back. It is that a commander who sends help in time
wins more often than one who does not. Today's cut buys place but hardly time, and
in my mirror battles "hold, then charge at 8 m" still beat "everyone charges" 15 of 16
with it on.

Next step (your option C, with ground kept on): make a man who is being driven back
fight as one, from physical cause and not a damage number. Shield up and facing: he
strikes less often and guards better. His attacker has to step after him before the
next blow. Behind him, attacked from two sides, he gets none of this.

Judge it on the same seeds, three ways: no relief, relief on the warning, relief at
contact. Success is a clear gap between the first two. Also report: an even fight,
32 against 16, front-and-back, how long battles run, and hold-then-charge against
everyone-charges. Stop and say so if battles only get longer and the three outcomes
stay together.

Keep it behind the switch and leave the reference battles unchanged until Logan has
played it. Do not add flanking or attack bonuses to make the numbers come out.
```
