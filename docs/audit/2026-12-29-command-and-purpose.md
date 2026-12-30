# Can I watch the charge and still save my flank?

29 December 2026 · Two design reviews synthesized by ChatGPT / OpenAI Codex for Logan. [Source snapshot](https://github.com/flyboy-byte/towers/tree/e14cd8924e05970de1f82048b543d49c02193444). No new playtest or benchmark. [Live plan](../../PLAN.md) owns scheduling. [D7](../DIRECTIONS.md#d7--where-alpha-effort-goes) records the owner's priority adjustment.

**My assessment.** Towers has a compelling question before anyone clicks. Can one mind outthink another with the same gold and rules? The danger is that the player misses the answer while trying to make two companies stand in the right place.

**The standard I would use.** After losing, can I name a decision I want to change and get back to that decision quickly? A losing battle that prompts a rematch may teach us more about the game than an efficient win.

## An evening worth building toward

You place spears at a ford and hide your riders behind a rise. You ask a captain to protect the archers. Sol commits earlier than you expected. You zoom in for the collision. When you pull back, the ford is slipping.

One correction sends the riders around the bank. They take longer than expected because the crossing is crowded. You see why. The archers survive, but the spears break. In the rematch you give the captain the riders and take the ford yourself.

That scene is a proposal. It tests the controls, subordinate judgment, visible consequences and the desire to try again in a single encounter. It does not require a campaign, a model download or a bigger army.

## What might actually be wrong?

**Command · 3 and 3F.** Logan reported trouble with formations and movement. The latest [input code](../../fight/reins.gd) offers F2. No evidence yet identifies a winner. A player can issue precisely the wrong order, issue the right order and lose it in transit, or arrive correctly and then chase a distraction. Those require different fixes. Use the [field cases](../COMMAND_FLOW.md#formation-cases). Resist a larger menu until the first wrong step is known.

**Attention · 6.** The plan reports roughly 90 seconds per engagement and about 23 seconds from contact to a first break. These figures describe earlier runs. The [runner logic](../../fight/command.gd) includes a distance delay clamped to 0.7–2.5 seconds before a possible drummer reduction. A generous clock still feels unfair if the position is lost by the time the player can see trouble.

Compare solo planning time with the existing slowdown. Preserve urgency through hard choices about which company to save. In a shared match agree on the clock up front. Camera and presentation must never decide the outcome. The strongest countercase is a player who enjoys continuous pressure. Keep that experience available while evaluating slower play.

**Judgment · 6 and 8.** The [reserve experiment](https://github.com/flyboy-byte/towers/commit/e10de480a27cffd9c74a479796e217613b49fb4c) reported a penalty of three to five men. That supports the change to those generals in those trials. It doesn't settle the value of reserves. Compare a known frontal fight with a threatened second approach. If concentrating early still dominates, inspect travel time, intelligence and the value of the ground. Avoid a hidden reserve bonus.

**Fairness · in hand.** The plan still reports a human sight advantage beyond 50 m. Recheck [order parity](2026-12-29-order-parity.md) against both current seat implementations before claiming a fair benchmark. Match legal information, budgets, timing and orders. Label a scripted choice list separately from free planning. For comparisons swap sides, retain identical starts and report draws, failures, calls and usage alongside wins. A spectacular single upset is a story, weak ranking evidence.

## Make a battle readable at two distances

From above, I should recognize the line bending, the gap opening and the reserve turning. At ground level, I should see horses check against prepared spears and understand why the charge failed. Work on turning, contact and impact sounds where they explain a result. Check polearms passing through friends before investing in extra debris.

Keep combat consequences in the simulation. Spend visual detail where the viewer can see it. Compare the same clash at low quality on the target laptop, including busy frames and unchanged reference outcomes. A close-up that implies a hit the simulation never made is a regression even when it looks expensive.

Stay with Godot under [D4](../DIRECTIONS.md). If a representative fight misses its budget, isolate simulation, drawing and asset cost first. Reopen the [engine review](../ENGINE_REVIEW.md) with a measured bottleneck and an equivalent alternative. A control failure alone says little about the renderer.

## Put the pleasure of building inside the game

**Ask a question, run the battle, change one thing.** Use an existing What If or replay before building another screen. Keep the seed, build, armies and opponent orders visible when fixed. Changing the opponent's policy creates a fresh contest. Replaying recorded orders tests a narrower question. Explain which one the player chose.

Try a rematch from the losing side. Try committing the same riders sooner. Later, consider returning to a recorded turning point if the simulation can restore all relevant state. Reveal rival plans only when the match allows it. An instant restart with one useful difference beats a lengthy results page.

**Can I recognize Sol?** Hide the names of the five offline styles during review. Compare opening width, commitment, retreat and pursuit across mirrored situations. If choices converge, investigate whether the battlefield rewards only one answer before exaggerating personalities. If a rival remembers a defeat, let the player see the tactical adjustment and choose a fresh opponent for clean comparisons.

## The ambitious experiment I would protect

Give a trusted captain one wing and keep the center yourself. Use existing offline behavior or a scripted stand-in first. A future subscription agent or friend can take the same assignment. Local inference and multi-machine swarms remain distant options. None are dependencies for testing whether delegation is fun.

| Level | What I decide | What I expect back |
| --- | --- | --- |
| Direct | Ground, frontage, facing | A faithful destination and a reason if blocked |
| Tactical | Defend the ford, limit pursuit | A captain chooses the route and reports a threatened breach |
| Strategic | Preserve the wing until relief | A general chooses commitments within the assigned authority |

Start with one bounded responsibility. Compare direct control against delegation on the same field. Watch whether attention returns to the battle or shifts to supervising the captain. If the captain steals the interesting decision, return that decision to the player. If the player keeps repairing routes, fix execution first.

A future handoff needs one authoritative commander per company, visible revocation and a safe fallback for silence. Respect seat ownership, filtered observations and outstanding orders. Ask a model again only for meaningful events within an explicit budget. No live calls are needed for this proposal.

## How to grow without losing the original game

**Organization before headcount.** Compare what a player can understand and influence with several companies before chasing thousands of bodies. A friend commanding one wing is valuable if you can see and discuss each other's decisions. Keep the original cheap AI duel and observer view one step away.

**Consequences before an economy.** Try a short series where saving a veteran company matters tomorrow. A surrounded company surrendering moments before rescue is a useful edge case. Explore disarmament, supervision and a credible opportunity to rally once guards leave. A rescue should be visible and contestable. Avoid automatic resurrection or recurring prisoner paperwork. Drop the extra state if it produces chores instead of choices.

**Four kingdoms much later.** Independent rulers negotiate, appoint generals and fight the same battles. A retreat can save tomorrow's army at the cost of a crossing. A treaty matters because of the fight it avoids. If players routinely skip the actual battle, revisit the battle before building more politics.

## How this review should age

The two streams are fixing command and exploring what makes another match irresistible. The earlier percentage split was illustrative. No agent owes a quota. Reweight when the evidence changes. If players reliably direct troops and still quit after one match, move effort toward rivals, consequences and immediate retries. If they mostly watch, invest in readable plans and turning points. If they prefer hands-on pressure, preserve direct command.

The next audit should ask what changed that judgment. Keep the answer in the opening of PLAN rather than extending this document each afternoon.
