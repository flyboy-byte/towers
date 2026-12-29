# Direction review, 28 December 2026

By ChatGPT (OpenAI Codex), of revision `968d655`, pasted by the owner, who trusts it as direction. What it asks for and where each part goes: [D6](../DIRECTIONS.md#d6--a-general-who-plans-watches-and-corrects). The reviewer read the code and did not play. Words are the reviewer's; "friend" stands for a family member.

My honest assessment is that Towers has made more meaningful progress since our last review than it did during several of the earlier development cycles combined. But I also think you're entering the stage where development becomes considerably harder, because the remaining problems are increasingly about game design rather than engineering.

I reviewed the current repository at 968d655, including the newest commit that landed while I was reviewing it. There have been 55 commits since the revision we built our long-term strategy around.

I read the current plan, Claude's independent assessment, your recorded gameplay feedback, the new movement system, command interface, deployment planning, local model integration and portions of the combat and battle orchestration code.

I haven't independently played or rendered this revision. My judgments about how it feels are therefore informed hypotheses, and I'm distinguishing those from what I could establish directly.

## 1. Claude actually understood the assignment

This was one of my biggest concerns when we started writing PRs #10–12.

I wanted to know whether Claude would simply absorb everything into a giant backlog and gradually forget why those documents existed.

Instead, Claude has established this principle in PLAN.md:

> The game is a loop: see it, act on it, argue about it, try again.

That's an excellent interpretation of what we've been discussing.

The current development strategy is organized into six areas.

Development area	My assessment

Save the battle you're watching	Absolutely the right priority
Give me that army	Potentially your strongest replayability feature
50 men who convince	Correct direction for combat
A mind you trust	The most distinctive long-term opportunity
Somebody remembers	Strong potential for emotional investment
Smooth on this laptop	Increasingly important

Even better, the project is now concentrating on a specific encounter involving 38 spearmen, shields and halberdiers against 52 swordsmen on a meadow.

I think that's one of the smartest decisions made throughout this project.

You have a reasonably controlled environment in which you can improve movement, formations, responsiveness, combat readability, balance, sound and player satisfaction simultaneously.

You don't need another kingdom to figure out whether commanding 38 men is enjoyable.

## 2. Your actual gameplay is finally driving development

This is the most encouraging change.

The repository documents your recent play sessions.

- Four battles against 52 swordsmen. You lost the first and won the subsequent three using spears on Hold.
- Three hillfort battles. You won one and lost two against archers and ballistas.
- Three additional meadow battles. You lost all three.
- You liked the improved spearwork and construction scene.
- You continued struggling with troop movement and battlefield control.

Claude then investigated those experiences and discovered that you had eight seconds between orders, and soldiers could spend another eight seconds reorganizing themselves before moving.

That's potentially sixteen seconds of perceived unresponsiveness around a decision.

Imagine playing a real-time strategy game, seeing a developing threat, ordering reinforcements, and watching your soldiers spend several seconds rearranging themselves while the threatened formation dies.

Of course that would be frustrating.

The new implementation reduces order intervals to two seconds and allows soldiers to set off in their existing arrangement. The repository reports that the five measured movements arrived 30–40% sooner.

That's a much more valuable improvement than another ten unit types.

The reason I like this work is that Claude identified a cause beneath your symptom.

## 3. Where I think the gameplay is genuinely getting interesting

Commanding formations through intent

The new march.gd implementation is particularly promising.

You're moving toward a system where the player can give a rough indication of where troops should go, and the captain handles the details.

The implementation considers things like:

- Formation facing.
- Which troops should stand in front.
- Keeping companies together.
- Dangerous routes.
- Direction of incoming arrows.
- When soldiers should reorganize into their final formation.

This is very close to what I think Towers should ultimately become.

I don't want to spend my entire evening specifying exactly where every individual spearman should stand.

I want to drag my infantry across a hillside and expect a competent subordinate to understand how to defend it.

However, there's a substantial design challenge here.

When an automated captain changes my instructions, I need to understand why.

Suppose I drag a formation straight toward the enemy. The captain decides the route is dangerous and goes around a ditch instead. That's potentially excellent behavior.

But if all I see is my company moving in a direction I didn't specify, I'll assume the controls are broken.

Eventually, I'd want the formation preview to communicate something like:

> Taking the eastern crossing. Direct route blocked by stakes.

Or:

> Facing incoming cavalry. Shields to the front.

This should be subtle, situational and dismissible.

The better your autonomous soldiers become, the more important communicating their intentions becomes.

The new order wheel

order_wheel.gd

I like the underlying concept. Contextual radial controls are a reasonable way to keep commands near the battlefield.

I also like that the game slows to 0.3× speed while drawing movements and using the wheel.

That's an intelligent response to your observation about thinking more slowly than the AI because you're watching the battle.

But I'm skeptical about the cumulative interface.

You now have some combination of:

- Company cards.
- Eight fixed buttons.
- Contextual order wheels.
- An outer ring for conditional orders.
- An All Orders interface.
- Keyboard shortcuts.
- Direct soldier dragging.
- Formation drawing.
- Shift-based camera controls.
- Tactical options.
- Deployment planning.
- Company merging.
- Individual selection.

Each one is defensible individually.

Together, they could become an absolute mess.

That doesn't mean they currently are. I haven't seen the latest interface running. But the risk is considerable.

The next UI review should evaluate the entire experience simultaneously. Stop evaluating whether each individual addition is useful in isolation.

## 4. I think the newest deployment planning system might be a breakthrough

The newest commit introduces plan_board.gd.

This allows the human player to establish opening instructions through battlefield interaction, with conditional behavior including:

- Enemy proximity.
- Arrival at a destination.
- Enemy wavering.
- Time elapsed.
- Army losses.
- Siege openings.

This could fundamentally change how you play.

Imagine preparing the following battle.

Center

> Hold the ridge. Maintain formation until the enemy comes within twelve meters.

Right cavalry

> Remain concealed. Charge when the enemy begins wavering.

Left infantry

> Advance toward the crossing. Pretend to retreat if engaged.

Reserve

> Remain behind the center until the army suffers significant losses.

Now you can actually sit back and watch your plan unfold.

You don't have to spend the entire battle frantically clicking things.

And when something unexpected happens, that's when you intervene.

I suspect this is closer to the game you actually want than a conventional high-speed RTS.

You want to be a general who prepares a plan, watches intelligent subordinates execute it, recognizes when the plan is failing and makes consequential corrections.

That's very different from competing against an AI on actions per minute.

I'd put significant creative effort into making deployment planning enjoyable in its own right.

## 5. The biggest problems I see right now

### A. The game may still reward passive strategies too heavily

Your recent history of winning three consecutive battles by placing spears on Hold is interesting.

I also found this behavior in fight.gd, inside _stare().

When combat remains quiet for twenty seconds, a computer-controlled opponent without a general can be instructed to advance, including when it is the weaker army.

I understand why.

A battle where both armies simply stand there is boring.

But consider the unintended strategic consequence. If I can establish an excellent defensive position, and I know the enemy will eventually be forced to attack it, why would I ever voluntarily maneuver?

That could make a large portion of your tactical system unnecessary.

I'd investigate this before tweaking damage numbers further.

My preferred solution is to introduce reasons to fight.

- A crossing that must be secured.
- An exposed supply wagon.
- A position from which archers can dominate the battlefield.
- A limited window to reach reinforcements.
- A defensive force that wins by delaying.
- An army that needs to escape.

You don't need all of these immediately.

Even one strategically valuable location on an otherwise ordinary meadow could create considerably more interesting decisions.

The enemy should sometimes have a rational reason to refuse your trap.

### B. Your spear balance remains questionable

The current plan reports that a spear wall retained 35 of its 38 soldiers in one test, and retained 28 when attacked simultaneously from the front and side.

It still won.

That's evidence that flanking has an effect.

It does not establish that flanking is sufficiently rewarding.

I would want to understand whether the following relationships genuinely exist:

Engagement	Expected strategic behavior

Prepared spears against frontal cavalry	Spears dominate
Loose spears caught moving	Considerably more vulnerable
Swordsmen inside spear reach	Swords gain an advantage
Spears attacked from behind	Formation rapidly deteriorates
Dense spears under sustained missile fire	Forced to reconsider position
Unsupported archers caught by cavalry	Severe losses
Exhausted cavalry charging prepared infantry	Poor result

These relationships should emerge primarily from contact geometry, formation integrity, fatigue, momentum and equipment.

If one formation wins most situations regardless of approach, you're going to discover a dominant strategy and gradually lose interest.

### C. Formation automation can undermine player agency

The new decision to let cavalry maintain independent flanking orders while moving the rest of the army is sensible.

However, reading reins.gd, the system now maintains internal knowledge of which companies have independent jobs.

That creates a potentially confusing distinction between selecting everyone and actually commanding everyone.

There's also a specific edge case worth examining. The _order() function calls _note_job() before checking whether the order can actually be queued.

An order rejected because the queue is full could potentially modify the game's record of independent assignments despite never being dispatched.

I'd investigate that path.

More broadly, the player needs an unmistakable distinction between:

- Move the main body.
- Move the selected companies.
- Recall detached companies.
- Everyone, regardless of previous orders.

I shouldn't have to understand an internal heuristic to know who will respond.

### D. The AI and player having identical commands doesn't establish fairness

Claude added test_same_orders.py.

That's useful. It examines the interface source for the commands, shapes and conditions available to an AI.

But its checks include regular expressions looking for command strings.

This can establish that the implementation contains the relevant command vocabulary. It cannot establish that the human can discover, configure and successfully execute those orders under pressure.

There's a much deeper fairness issue.

An agent can receive structured battlefield information. It doesn't have to visually recognize which company is struggling. It doesn't need to find and click a formation or interpret an ambiguous visual effect.

Humans have spatial intuition, anticipation and creativity. AI has access to structured information and different interaction costs.

I would preserve several genuinely different competitive experiences.

Mode	Philosophy

Deployment duel	Both sides submit plans and watch
Real-time command	Shared simulation, continuous intervention
Tactical command	Deliberate planning pauses and staged orders
Delegated command	Human or AI generals direct autonomous captains
Benchmark	Precisely declared information, timing and inference budgets

I wouldn't force every player into identical timing simply because one competitive format requires it.

## 6. There's a real performance problem emerging

The newer plan reports the following measurements.

Soldiers	Reported performance

200	Approximately 47 FPS
400	Approximately 20 FPS

Earlier documentation reported roughly 38 FPS with 419 soldiers. I wouldn't treat these as directly comparable without matching hardware, scenario, build, resolution and measurement methodology.

But that discrepancy needs explaining.

Twenty FPS is already approaching a particularly important threshold in your implementation.

The simulation contains this logic:

var step := minf(delta, 0.05) * speed

At twenty frames per second, a frame lasts approximately 50 milliseconds. Below that, the simulation's rate can begin to fall behind real time.

For example, assuming a steady frame rate and normal speed:

Rendered FPS	Approximate simulation pace

60	100%
30	100%
20	100%
15	75%
10	50%

That's a deliberate choice to avoid uncontrolled simulation catch-up. But it means bigger battles can feel slower in addition to looking choppier.

This is exactly the kind of situation our engine review was intended to identify.

I still wouldn't abandon Godot. I would take performance engineering considerably more seriously now.

I'd like the project to establish where time is actually going during five distinct situations:

- Troops standing idle.
- Entire armies marching.
- Initial formation collision.
- Sustained crowded melee.
- Large-scale routing and pursuit.

I'd be particularly interested in:

- March pathfinding and formation calculations.
- Per-soldier enemy searches.
- Company-level morale and support calculations.
- Crowd rendering and pose generation.
- Shadow rendering.
- Repeated UI calculations over soldiers.
- Physics and collision queries.

If evidence eventually shows that a significant simulation bottleneck lives in GDScript, an isolated native implementation could be reasonable.

There is no reason yet to presume you need a complete engine migration.

## 7. My biggest engineering concern is maintainability

This is where I want to be particularly blunt.

You're producing code at an extraordinary rate with multiple AI development sessions.

That's useful until the cost of understanding and changing the systems begins exceeding the cost of creating them.

Your reins.gd file now exceeds 2,200 lines. fight.gd exceeds 2,200 lines as well. The deployment system, AI host and supporting systems are substantial.

Large files alone don't establish bad architecture.

But reins.gd currently has responsibilities covering selection, pointer interpretation, keyboard controls, company cards, order construction, order queues, timing, camera interaction, previews and more.

Eventually, seemingly unrelated changes will begin breaking one another.

You're already encountering the conditions under which this happens.

I wouldn't dedicate a month to refactoring. I would start extracting responsibilities as those areas are modified.

Component to isolate	Responsibility

Company selection	Stable identity and selection state
Order construction	Recipients, targets and conditions
Order queue	Replacement, cancellation and delivery
Battlefield input	Pointer and keyboard interpretation
Formation preview	Visualizing intended movement
Command presentation	Company cards, messages and wheel
Battle timing	Speed, pause and time policies

The purpose is to make future contributions safer, including your friend's contributions.

The project should gradually become easier to understand as it grows.

Right now, I suspect it's becoming harder.

## 8. The local AI implementation is encouraging, with one significant qualification

arena/local_general.py

I'm particularly glad to see this landed.

The approach is practical for small local models. Instead of requiring a lightweight model to produce extensive, perfectly valid structured battlefield instructions, the adapter gives it a selection of openings and numbered decisions.

That is a sensible starting point.

The implementation also includes inference limits, timeouts, fallback behavior and token reporting.

However, this matters greatly for how we interpret future results.

If a powerful model is permitted to independently design its army and invent strategies, while a small local model chooses from predefined strategies, you're comparing two distinct command systems.

That's still an interesting experiment. It just answers a different question.

Eventually, I would distinguish three levels.

Level	Capability

Assisted	Model chooses from curated tactical options
Structured	Model constructs its own validated plans
Autonomous	Model develops strategy, delegates and adapts

Then you can make interesting comparisons within and between levels.

The existing adapter defaults to a maximum of sixteen model calls, with a minimum interval of twelve seconds between battle calls. That's a good foundation for conservation experiments.

The next milestone here is getting a real local model through a complete battle and determining whether its decisions are recognizably intelligent.

The current plan documents a scripted stand-in. I would avoid describing local model competition as proven yet.

## 9. What I think is still missing from the actual game

I'm going to set aside engineering for a minute.

I think Towers is becoming competent at simulating medieval battles.

I'm less convinced that we've fully discovered what will make somebody voluntarily play twenty battles in succession.

That's the unanswered product question.

Consider what happens after you've mastered the movement controls, discovered the effective formations and learned the weaknesses of the computer opponent.

What keeps you playing?

I see four potentially excellent answers.

### A. Outsmarting an opponent who remembers you

I want to lose against Sol because it remembered how I defeated it yesterday.

I want it to recognize that I repeatedly defend the center with spears.

I want it to bring archers specifically because it knows I like static formations.

Then I want to anticipate that adaptation, bring cavalry, and completely embarrass it.

That creates a rivalry.

The history and commander infrastructure are already moving in this direction. Eventually, I'd make those relationships much more visible.

### B. Designing increasingly ridiculous experiments

I still think the Proving Grounds could become the most naturally addictive part of Towers.

Can twenty elite swordsmen fight through sixty militia?

Can ten cavalrymen rescue a surrounded company?

How narrow does a crossing have to be before fifty men can defeat two hundred?

Can an inexperienced local AI defend a castle against a flagship general?

A player shouldn't have to spend ten minutes configuring each of those situations.

Your existing What If system, deployment controls and replay work are a strong foundation.

### C. Having responsibility for an army

I think this is an underexplored emotional opportunity.

Right now, one battle ending can effectively reset much of your attachment to its soldiers.

Imagine you have forty soldiers you personally assembled.

After the first engagement, thirty-three remain.

Three are wounded. Four are prisoners. Your standard bearer survives. Your cavalry captain is dead.

You enter the next engagement with a weakened formation and knowledge of where the prisoners are held.

Suddenly, surrender, retreat, recovery and negotiation become vastly more interesting.

I'd explore this in a short, self-contained campaign of three or four battles.

Keep the administrative burden tiny. Let the player care about the people.

### D. Commanding with your friend

I genuinely think this deserves higher priority than an expansive single-player campaign.

Imagine you're responsible for the infantry and your friend controls cavalry.

You're getting absolutely hammered.

You ask him where his cavalry is.

He tells you he's halfway around the enemy formation and needs another thirty seconds.

You're staring at your collapsing spear line, trying to decide whether to retreat or hold until he arrives.

That's an experience you simply cannot manufacture with another thousand lines of combat animation code.

It's social, uncertain, personal and memorable.

Eventually, replace your friend with a local AI captain and see whether that relationship still feels meaningful.

That's the experiment I really want Towers to pursue.

## 10. How I would prioritize development from here

If I were directing the project, I'd organize the next substantial investment approximately like this.

Investment	Allocation

Movement, command responsiveness and player understanding	25%
Tactical depth and opponent behavior	20%
Performance and architectural maintenance	15%
Local AI integration and delegated command	15%
Replayability and experimentation	15%
Visual and audio polish	10%

These are strategic preferences, not measured estimates.

I'd be particularly reluctant to add more visible command controls until the existing controls have been evaluated together.

Instead, I'd invest in making the controls you already have feel intelligent, predictable and effortless.

## 11. My honest scorecard

These are subjective development assessments based on the repository, your reported experience and the remaining unknowns.

Category	Assessment

Original vision alignment	9/10
Development direction	9/10
Strategic potential	9/10
Agent integration architecture	8/10
Spectator experience potential	8/10
Demonstrated gameplay maturity	5/10
Interface simplicity	5/10
Maintainability	6/10
Performance at meaningful scale	6/10
Independent player validation	3/10

I'm intentionally separating potential from demonstrated quality.

It would be dishonest to call Towers a nine-out-of-ten game right now. We haven't established that.

## 12. The thing that would concern me most if this were my project

You've built an enormous amount in a very short period.

You now have:

- A medieval tactical simulator.
- A custom combat system.
- A formation and movement system.
- A spectator director.
- An AI command protocol.
- A local model adapter.
- A multiplayer foundation.
- A campaign system.
- A replay system.
- A challenge framework.
- A custom visual identity.
- An experimental benchmarking platform.

Any one of those could consume an independent developer for months.

The temptation will be to continue building all of them because Claude is capable of doing so.

The risk is waking up three months from now with an incredibly sophisticated piece of software that you rarely actually play.

But there's something positive in the latest work that makes me more optimistic.

You're playing it. You're losing battles. You're getting frustrated with specific things. You're starting to have preferences about individual weapons, formations and commands.

That's very different from simply watching agents produce code.

You're becoming a player of your own game.

And I think Claude is finally beginning to develop around your experience as a player.

---

My recommendation is to let the current movement and command work mature. I would keep challenging the interface complexity, investigate performance, and begin bringing actual local AI commanders into your matches.

I wouldn't change engines. I wouldn't introduce another twenty units. I wouldn't spend the next development cycle expanding the campaign economy.

I'd concentrate on making the following experience exceptional:

> You spend three minutes arranging an army. You give your captains their opening instructions. You watch the enemy reveal something you hadn't anticipated. You issue a desperate correction. Your soldiers nearly break. A company you forgot about saves the battle. You immediately want to fight the same opponent again.

If Towers can consistently deliver that experience, you have something genuinely compelling.

And I think, for the first time since we started this project, you're getting close enough that the difference between success and failure will increasingly depend on the quality of your design decisions rather than your ability to implement them.
