# Towers · Why we play

**The same battle should reward three kinds of curiosity.** As a general, can I save the flank? As a king, can I trust someone else to hold it? As an observer, what would another mind do with the same army? Keep their rules shared and the quick duel independent. These are ways to enjoy a battle, not three new menu entries. [How the idea grows](audit/2026-12-29-command-and-purpose.md) · [What comes first](../PLAN.md)

**Make playing Towers as creative and surprising as building it.**

Design direction, 28 December 2026. Read [the owner's intent](INTENT.md) for what matters and [the plan](../PLAN.md) for what to work on now. This document explains how to choose what comes next. The experiments below are proposals. Their order should change when someone plays.

## The evening we want

You invite a friend to watch two generals buy armies for the same money. One runs on a spare computer. The other is a model you have been wanting to beat all week. They lock their plans in secret. When the armies appear, your friend picks the cavalry. You pick the thin line of spears on the hill.

For a moment you're both certain you're right.

The cavalry refuses the hill. The spears turn too late. In the chaos you see a small company double back and free men who surrendered a minute ago. The rescue costs them the crossing. You lose the argument about the cavalry and start another one about the rescue.

The button you want now is **“Give me that army.”**

You keep the enemy's opening deployment, pull six spearmen back and try again. Your friend thinks six is too many. Twenty minutes later you're still passing the same battle back and forth. Nobody has opened an editor. Nobody has had to pay for another model decision.

On another evening you're commanding. A local captain has orders to hold the river. A message arrives.

> Their infantry is pulling back. We could take the bridge, but I would have to leave the prisoners. Do I pursue?

That question is worth building toward. You understand the choice, you care about somebody involved, and even a good decision could go wrong.

This is an imagined play session. It is also the test for the design.

## What started this

The first spark was watching two models spend a fixed allowance, reveal two very different armies and fight in a readable 3D arena. The watcher could form an opinion before the armies met. Keep that complete experience available directly from the front door, even if Towers eventually has kingdoms and diplomacy.

The deeper ambition is to find out what happens when people, local models, subscription agents and small teams of commanders meet under the same rules. A spectator should be able to recognize a brilliant decision, laugh at a terrible one and test their own idea afterward. A player can command a whole army, coach between rounds, trust a subordinate or simply watch.

Keep the quick offline duel, Linux and open-source foundations, modest hardware, provider choice through MCP and explicit control over inference costs. Let one machine host the truth of the battle. Let other machines contribute decisions. Friends and remote agents get limited seats with only the information and orders they are entitled to. A local battle should survive the disappearance of any provider.

## The problem worth solving

Building gives the creator a powerful cycle. Imagine something, change it, run it, discover a surprise and immediately want to change something else. The game has to offer that same pleasure without programming.

The most useful sentence after a defeat is **“Wait, let me try that again.”** Listen to what comes after it. “I should have kept a reserve” is evidence of tactical curiosity. “I need to figure out why the click didn't register” is evidence of friction. Both lead to another match. Only one means the design is succeeding.

There are three ways into the same battle.

| Person | Question they bring | What they should carry away |
| --- | --- | --- |
| Spectator | Which general understood this field? | A prediction, a surprise and a moment they want to show someone |
| Commander | Can I make my plan survive contact? | A decision they own, including a way to lose with dignity |
| Experimenter | Would six spears have changed it? | A cheap way to change one thing and evidence they can interpret |

One person can be all three in ten minutes. Make those transitions easy. Use one battle record, one set of rules and the same armies wherever possible.

## How we grow

### First, make a small fight convincing

Start with 25 against 25. Before contact, can a watcher point to the threat? At impact, can they see whether the front rank braced? Afterward, can they explain why the line held or broke? Try a second viewing without captions. The action should carry much of the story.

A commander needs to distinguish a queued order, a messenger riding, a company obeying and a company unable to comply. Soldiers should handle local survival on their own. A good general decides where to take a risk. They should rarely have to tell an individual to lift a shield.

A spectator needs a wide view before a close shot, enough time to see the consequence and a way to take the camera back. Use the same fight to judge movement, sound, camera and visibility. If a silent wide shot makes more sense than the directed cut, work on the cut.

**Move on when** someone can describe a consequential decision and wants to see the encounter again. If the clash feels wrong, isolate the smallest pair of formations that shows why.

### Bring the workshop into play

Try a Proving Grounds experience using existing deployment, reset, replay and What If. Begin with one encounter. Ten pikemen face a cavalry charge. Try two ranks, three ranks, staggered spacing or a gap. Make the time from a new idea to seeing it tested shorter than the time it takes to explain the idea to a friend.

Start from the last battle. Preserve the parts that were interesting. A new editor and a separate simulation would both be premature. If the current rematch flow already supports an evening of experiments, improve its discoverability and stop there.

Keep the promises distinct.

- **Watch again** reproduces recorded inputs. Call out divergence at the first failed checkpoint.
- **What If** changes a deployment against a preserved opening. State what stayed fixed, what changed and which live reactions are absent. A shared seed alone cannot prove causation. Compare an unchanged retry first.
- **Rematch** lets a rival reconsider. Show what can call a model before launch. Adaptation is part of the entertainment.

**Move on when** the player invents a second experiment without a prompt. If setup dominates, shorten reset and preserve selections. If every arrangement performs alike, investigate the underlying tactical choice.

### Make delegation worth the trouble

Run one real local general against a scripted opponent. Then give a human one local captain and one wing. Give the captain a bounded job, discretion over execution and a reason to ask for help. Use compact observations and wake on meaningful changes. Keep movement, targeting and routine self-preservation local to the simulation.

Try the same crossing twice. First command the wing directly. Then delegate it. Ask whether the captain freed attention for a better decision, created an interesting disagreement or merely added delay. If delegation feels like babysitting, simplify the brief, improve reports or narrow authority before adding another agent.

A captain who stops answering should leave a comprehensible standing order and a way to take back command. Show the last report and whether it is stale. Never silently replace a disconnected participant with paid inference.

**Move on when** the player voluntarily delegates again and can explain which decision they trusted the captain to make.

### Give friends an evening, then give rivals a history

Try two people and two captains on two sides before independent factions. Let a friend join privately, reconnect, watch or take an agreed seat. Test the evening on ordinary machines. Count setup time, interruptions and unexpected calls alongside frame time.

Turn a finished battle into a portable challenge when someone actually wants to send it. Export the minimum public scenario and permitted deployment data. Exclude credentials, hidden context, private conversations and unrelated logs. A friend should be able to attempt a recorded opponent offline.

Let a short war carry one meaningful consequence first. The standard bearer you rescued appears in the next battle. A general remembers whether you honored a prisoner exchange. Try recognition before bonuses. If nobody remembers the survivor, improve how the story is shown before designing experience trees.

**Move on when** somebody brings up the previous battle while deciding what to do now, or asks for the same rival next time.

### The far horizon

Four independent armies enter a field. Two weak lords agree to stop the strongest. One keeps a reserve out of sight. A third offers safe passage in return for prisoners. A friend has to decide whether a promise is worth more than the crossing.

Earn this through smaller experiments in cooperation, imperfect information and negotiation. Four commanders on two sides can teach us about communication. They cannot validate shifting alliances. Before taking on independent factions, test a short scenario with a neutral party and write down what changes for targeting, visibility, agreements, victory, recordings and seat ownership. If the extra factions mostly add waiting, stay smaller.

## Physics, pace and believable consequences

When a spear passes through a shield, ask what the player believed should happen.

| Observation | Cheapest useful investigation |
| --- | --- |
| The shield blocked damage but the spear visibly passed through | Align the contact frame, shorten the visible thrust, add deflection and synchronize the sound |
| The spear hit through a solid obstruction | Test a bounded line or swept segment against nearby blockers at the relevant moment |
| A pike stayed equally effective after an enemy got inside its point | Compare effective reach and crowding at three distances before changing the rule |
| A formation slid sideways or turned as one slab | Inspect foot placement, facing and acceleration during one turn |
| The first clash stutters | Separate simulation, drawing, effects and audio costs on that exact clash before cutting quality |

The camera may spend more on nearby joints, impact reactions, dust and falling bodies. It must never decide who gets hit. Do not let high graphics settings make a unit stronger. A physics change that alters a tactical decision belongs in shared rules and deserves a new comparison baseline.

Measure the quiet approach, the busiest collision and the aftermath separately. Start with 50, 100, 200 and 400 total soldiers on the target laptop. Record resolution, quality, typical and 95th-percentile frame time, worst visible hitch, simulation pace and input response. Try 60 FPS for smaller fights and 30 for a larger one as working targets. The player decides what feels acceptable. Never trade away control responsiveness for an army count on a menu.

“Fast” also means time to first decision, time until a command visibly takes effect and time from defeat to another attempt. A runner can take ten seconds if the player sees the risk unfolding. A two-second unexplained pause can feel broken.

## Depth without padding

A longer battle earns its minutes when it keeps asking different questions. Can I find their strength? Should I commit? Can I get the reserve there? Is the line recoverable? Who can I save? A general who has already committed everything and can only wait needs a reason to hold something back next time.

Try quick duels of roughly 3–6 minutes, tactical encounters of 8–15 and occasional major engagements of 15–30 as separate experiments. Keep the short war near its own twenty-minute ambition. These are starting guesses. Watch for the last meaningful decision and the time left after it. Avoid lengthening a fight by increasing health across the board.

Look for interactions first. Can a feigned retreat draw cavalry past their support? Can terrain conceal a reserve? Can a rescue weaken a guard elsewhere? Can a disciplined withdrawal preserve a future victory? Start with existing rules and find the missing link.

Try one objective at a time on familiar ground. Hold until relieved, extract a surrounded company, delay a larger force, break a blockade or escape with part of the army. A defeat can still contain a personal triumph. State the objective before the fight and distinguish the official result from the stories worth celebrating afterward.

If perfect information makes choices obvious, try stale scouting reports in an optional commander scenario. Label uncertainty. Give equivalent seats equivalent information and keep omniscient commentary in spectator mode. If uncertainty feels like a broken interface, restore visibility.

## The experiment that started it all

Can a few inexpensive local commanders coordinate well enough to beat one much stronger general?

Keep two records. A rivalry is a story and can include learning, friends and asymmetric ground. A comparison needs declared conditions. Publish the rules before interpreting the result.

- Compare a solo model, several seats using that same model and a stronger solo opponent. Include a scripted baseline. This helps separate coordination from model strength.
- Hold army allowance, objectives, information, command opportunities and game version constant. Use paired sides on suitable terrain, multiple seeds and fresh history unless adaptation is the question.
- Set a team-wide budget and report actual calls, tokens when available, latency, timeouts, fallbacks and human intervention. Equal calls do not imply equal compute or price. Mark unknown usage unknown.
- Keep deployment-only and live command results separate. Report draws, failures and objective outcomes as well as wins. A spectacular upset is a great story and weak evidence of general superiority.

The cheap version should remain fun forever. Two plans, a reveal and a complete battle without another model call after lock.

## How to decide what to build on Monday

Pick the earliest moment where the player stopped caring. Capture one short example, change one thing and replay the same situation. Let somebody play without explaining the intended solution. Ask afterward.

1. When did you lean forward?
2. When did you start waiting?
3. What felt unfair, confusing or physically wrong?
4. What do you want to try differently right now?

Keep the player's own words. Record the revision, setup, role, moment, next idea and whether they chose another round. One line in an existing play note is enough. Do not turn a hobby into a reporting obligation.

For the first evening, watch a small clash with sound, command one battle against a familiar opponent, then try changing a decision after a loss. If attention dies before the clash, fix setup or pacing. If the player loses the thread at contact, fix readability. If the verdict feels inevitable, look for an earlier choice that could have mattered. If the next idea is obvious but tedious to try, fix the rematch.

The most important unresolved question is whether the player loves commanding soldiers or commanding people who command soldiers. Keep both paths open until an evening of play tells us more.

When work resumes after months away, read the opening scene again. Ask which part of that evening the next change makes possible. If the answer is unclear, play a battle before commissioning another system.
