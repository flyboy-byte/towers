# Where the game stands against the vision

28 December 2026, evening. Written by Claude after merging [PR #10](https://github.com/flyboy-byte/towers/pull/10), [#11](https://github.com/flyboy-byte/towers/pull/11) and [#12](https://github.com/flyboy-byte/towers/pull/12), from reading the code, the owner's battle logs, stills from off-screen battles and timings on this laptop. Nobody has played what is described as built today. The order of work it leads to is in [the plan](../PLAN.md). Proposals here are Claude's, not owner decisions.

## The judgement

Towers is a loop: **see it, act on it, argue about it, try again.** The systems for all four exist. The joins between them were where an evening was lost.

- **See → act** was the weakest join, and worse than the reviews could tell from outside. A company that ran lost its button, number and banner, so it could not be picked for Rally, the one order that could save it. A press on a dead company's number left the old pick in place. The story camera could cut while a line was being drawn. A second finger on a phone sent the order it was meant to call off. `R`, beside the key that turns the camera, restarted the battle.
- **The rival had no secrets.** While a person led a side, the screen drew the enemy general's arrows, his orders and his reasons. That spoils exactly what the vision wants: guessing what he will do.
- **Argue → try again** stopped one step short: one side, two tries.
- **Trusting a mind of your own** had a door and nobody to come through it: any AI could connect, but no program played a small local model.
- **Godot is not the obstacle.** See the numbers below.

## What it costs to draw

RAN off-screen at 1600x900 on this laptop (integrated graphics, low quality, story camera, seed 7). Milliseconds a frame, median and slowest twentieth.

| Men | Approach | First clash | The press |
| --- | --- | --- | --- |
| 200 | 19 · 24 | 21 · 28 | 21 · 28 |
| 400 | 26 · 44 | 44 · 72 | 50 · 80 |

200 men are comfortable. At 400 the battle falls into slow motion (a frame over 50 ms slows time). The graphics chip is the limit at 200; at 400 the battle itself also costs 10 to 13 ms a step, 30 steps a second. The worst single lump was cut the same evening (flank checks, 9.7 to 5.7 ms). Next suspects, unproven: drawing the crowd (`lod.gd`, 5 to 10 ms a frame) and soldiers' own acts (4 to 5 ms a step). Under [D4](DIRECTIONS.md#d4--keep-godot-as-the-working-choice-and-keep-evaluating-it) this is a reason to improve one subsystem, not to move.

## Every recommendation from the component audit

[The audit](COMPONENT_AUDIT.md) keeps the full reasoning. Here is what became of each.

| Component | Now | Left, and why |
| --- | --- | --- |
| Home and matchup | Unchanged | Remember the last satisfying matchup; say possible cost before launch |
| Deployment | A second try begins from the last one | Undo and presets exist; repeat a formation, and [brief A](BRIEFS.md#a-placing-your-army-and-the-by-hand-start-screen) |
| Selection | **Done:** numbers for life, unavailable companies say why, reserves get a button when they arrive | Try it on a phone |
| Command delivery | **Done:** staged, leaves in, on the way, received, locked in the fight, lapsed or too late | A runner you can see on short rides |
| Camera and HUD | **Done:** marks at the screen's edge, look and return, camera still while aiming, panel a third shorter | Shot length, from watching |
| Phone and friend's seat | Second finger calls off; a view of who is off screen | Friend's page still has its own list of companies: check its numbering |
| Combat and weight | Unchanged today | Trace one ugly impact through rule, pose, camera and sound, on 25 against 25 |
| Morale, aid, prisoners | Running companies can be rallied by number; freeing prisoners says when it is possible | Say why a rally failed, man by man counts |
| Siege and objectives | Unchanged | Owner plays the siege; then delay or escape on known ground |
| Pacing and sound | Space keeps the speed you had | Listen to the mix; one clear alarm sound for your own trouble |
| AI claims and identity | Enemy plans are hidden from the person fighting them | The claim beside the turning point, once hidden plans are played |
| Rivalry and comparison | Unchanged | Label what changed each round |
| Chronicle and experiments | Names the reserve that stood near and unused; experiments on either side | Link a turning point straight to camp |
| Sharing | Command line only | A challenge file from the end screen ([brief C](BRIEFS.md#c-watch-it-again-and-challenge-a-friend)) |
| AI host | Quitting no longer hangs with an AI connected | Show who owns a wing and what a seat knows |
| Friends and delegation | A local model can take a side or, by a link from the host's own page, a wing | A button for the wing link, then a real model |
| Short wars | Unchanged | One remembered act (a spared man, a broken word) that changes a later choice |
| Platform | Drawn frame times measured | The owner's own screen; the phone build is behind `main` |

## Where I disagree, or chose differently

- **A key for "the group I had before"** is not built. Once numbers never move, pressing the number is that key, and one more key is one more thing to learn.
- **An automatic slowdown when trouble starts** stays out, as the brief says. Pause already holds AI generals' orders and thinking wakes. Slow motion still gives a called AI more real time to think, so it is a help that costs something; saying so before the match is still to do.
- **"Proving Grounds" needs no page of its own.** The end screen is where the question is asked, so that is where the experiment belongs. Revisit if people want to test formations without fighting first.
- **Swarm against one big model** waits for one local model that is fun to fight. Comparing teams before that would measure plumbing.

## What only play can say

1. When a company ran, did you find it and reach it in time?
2. With the enemy's plan hidden, is it more exciting or just more confusing?
3. After a loss, did you want their army, yours again, or a new battle?
4. Is the small order panel too small?
