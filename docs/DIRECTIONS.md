# How a direction becomes a decision, and how it changes

This is the working agreement for owner-directed reviews. It connects [intent](INTENT.md), [vision](VISION.md), [development strategy](DEVELOPMENT_STRATEGY.md) and [the current queue](../PLAN.md). See [the component audit](COMPONENT_AUDIT.md) for the reasoning behind the opening decisions.

**An owner-endorsed outcome survives a plan rewrite. A particular implementation has to keep earning its place.** A reviewer can disagree and should say why. Neither the author's name, an emphatic heading, a merge, nor repetition in several files confers permanent authority.

## What did the owner ask for?

| Request | What to do | What remains open |
| --- | --- | --- |
| Review this plan | Read it in context, challenge it, name what to retain, change or reject and why. Return the review. | No implied edit, adoption, implementation or merge. |
| Preserve this as my direction | Identify the particular outcome endorsed and its scope. Link the source and put a concise entry below if it will govern future choices. | Examples, numbers, proposed schedules and alternative designs stay proposals unless explicitly adopted. |
| Fold this into the plan | Map material recommendations to existing work, new scoped work, evidence of completion or an explicit reason to defer or decline. Keep the link to the outcome in each relevant row. | Scheduling is separate from adopting a lasting constraint. |
| Implement this handoff | Follow the requested outcomes through the player path. Reuse what exists, do the authorized work and account for deviations. | A decision about one dependency need not stop unrelated work. |
| Revisit or replace a decision | Compare the original reason to new evidence. Edit its current entry and dependent guidance together. | If the new proposal changes an owner commitment, identify the choice for the owner. Continue other work. |

A request can combine these. Use the latest explicit owner instruction for the scope it actually covers. Respect task, privacy, licensing, safety and spending boundaries. A design decision grants no additional permissions.

## Where the decision lives

- [INTENT](INTENT.md) records the owner's enduring aims. [VISION](VISION.md) keeps the experience and imagination alive. Keep the full argument in the originating PR or audit.
- **This page** holds the few cross-cutting decisions that could otherwise vanish or become accidental rules. Point here from the working plan. A completed ticket may disappear from the queue while its reason stays here.
- [PLAN](../PLAN.md) is the one timeline: current work, coming work and far goals, ranked by intent. [BACKLOG](BACKLOG.md) keeps the detail of older audit findings; new ones go on the timeline. The agent instructions explain how to consult these sources. Avoid copying a rule into every file.
- Ordinary fixes need no new record. Use one when an owner endorses a direction, a decision affects several components, or reversing it later would be expensive. Keep the record in the same PR as the decision. No separate approval ceremony.

For each enduring choice, identify **source and scope, outcome, current approach, evidence or uncertainty, reconsideration trigger, and who can change it**. A link and a paragraph are enough. Label unadopted options as proposals. Mark temporary limits with the event that ends them. If an assumption becomes stale or its trigger arrives, bring the decision back into the relevant work, explain what changed and choose to retain, revise, replace or retire it. No automatic reversal, indefinite freeze or scheduled audit treadmill.

A contributor may replace a technique within the authorized scope while preserving the outcome and reporting the trade. Only the owner changes an owner commitment. When replacing a lasting decision, leave a short pointer to its successor and reasoning, and remove conflicting active instructions. Git keeps the history. If two documents conflict, surface the specific conflict instead of choosing whichever is convenient.

## Live decisions

### D1 · An argument worth replaying

**Owner direction.** [Original intent](INTENT.md) and [PR #10](https://github.com/flyboy-byte/towers/pull/10). Keep a quick, private-draft AI matchup that a human can understand, watch, command and revisit. Preserve local play and a deployment-only route without extra model calls after lock. Longer wars and swarms extend this promise. First Crossing is the present example. Its exact map, countdown, layout and army allowance can evolve. Revisit when changes to onboarding, pricing, seats or replay make a quick duel harder to reach or explain. The owner decides any reduction of the promise.

### D2 · Watching must leave room to command

**Owner-reported problem, 28 December 2026.** Watching costs the human attention. Finding the right troops during a collapse can consume the remaining chance to act. Preserve the ability to identify, select, direct and confirm without abandoning the field. A request for better menus does not imply more controls on screen. Stable company keys, optional focus and time controls are design candidates in [the command brief](COMMAND_FLOW.md). Revisit when input, HUD, camera, speed, multiplayer or AI timing changes. Contributors may change the interaction. The owner sets the desired balance of urgency and deliberation. **Current approach (2026-12-29, the newest parts unplayed):** permanent company numbers, one key to the company in trouble and one back, order receipts over the company, a camera that waits while you aim, and no sight of the rival's plan while you lead. Since the [research on similar games](research/README.md): every company in a column on the left with six buttons right under it (Attack, Hold, the company's best shape, Fall back, Join, All orders; 1 January 2027, because he picked at the left and pressed at the bottom), the rest on the right-click order wheel and in All orders; time runs slowly only while a line is being drawn, then goes back; no slowdown on alerts. **Owner direction, late the same day:** "if I give them a rough command they should know the best and most tactical way to get there", and none of the present movement or formation controls has to stay. So the player says roughly where, and the men supply the soldiering (`fight/march.gd`): the front, who stands before whom, a safe way round, keeping together, shields toward the arrows. Taking hold of men and dragging them is the main way to order a move; drawing an exact line stays for those who want it. **Owner direction, 2026-12-29 19:22:** the player decides what and where, the soldiers how; the mouse must be predictable and must not guess from stroke length, angle, numbers or nearby enemies. So there is a second way to command (`fight/order_hand.gd`, F2) beside the one stroke, to be compared in play. A move there says `keep: true`: nobody rearranges what the player arranged. **Owner direction, 2026-12-29 20:58:** "I should give some, but the men should fight. They are soldiers." The balance: an order comes first and is carried out; when it is done the company's captain acts by himself (`fight/captains.gd`), on both sides; Hold given in battle, or a line drawn for them to stand on, is kept; the one exception is riders shot at where they stand, who ride the bowmen down or draw off after 2 seconds unless told Hold. An order beats what the plan had for those companies, at the opening and later (his Hold at 3 s was undone at 20 by the plan's "attack at 12 m", 23:16 battle). In a plan, "wait here" leaves the rest to their captain and "hold this ground" is a promise (`stand`): only you or your own trigger ends it. He never decides the battle: no general advance, no horn. **Owner direction, 2026-12-28 23:16:** in a match between a person and an AI, the AI must not have controls the person cannot see. The same goes for knowledge (Logan, 2026-12-29 23:25: "I can't see all these tiny details but the computer can"): what an AI is told of the enemy stands over the field as small blue tags, by the same rule of sight (`order_field.gd` `_count_foes`). Each order in `arena/fightroom.py` is meant to have its button; [the audit of 29 December](audit/2026-12-29-order-parity.md) lists what still differs. With either mouse, middle-drag turns the view and Shift+middle moves it (Shift+left too with the one-stroke mouse); every other click and drag commands.

### D3 · Develop in meaningful batches

**Owner direction.** [PR #11](https://github.com/flyboy-byte/towers/pull/11). Carry creative goals through a handoff and allow substantial uninterrupted work. Human feedback weighs heavily on feel. It is not a gate between tasks. Current polish priorities are a queue choice, not a perpetual ban on mechanics. Revisit priorities when feedback identifies another bottleneck or new work is explicitly requested. Do not infer enjoyment from scripts.

### D4 · Keep Godot as the working choice and keep evaluating it

**Current engineering default, not a permanent owner preference.** At [99e7a869](https://github.com/flyboy-byte/towers/tree/99e7a869) no reviewed evidence establishes that an engine replacement solves the reported workflow or contact problems. Keep shipping in the current stack. [Engine review](ENGINE_REVIEW.md) names the signals and alternatives. A relevant signal deserves a written assessment in that work even when a switch is unlikely. Record why the evidence favors staying or reopening. This audit authorizes no port, parallel engine, rewrite or dependency change. The owner chooses whether to fund a separate feasibility effort and any eventual migration.

### D5 · Bodies, not bonuses

**Owner direction, 28 December 2026:** "we add too many checks and balances instead of medieval how it was, we're adding an if-this-then-this simulator." What happens in a fight should come from what men, shafts, shields and ground can physically do: reach, room, turning, weight, fear. Before adding a multiplier or a special case, ask what the body would do and build that, and prefer a change that lets an old special case go. First example: a shield wall is weak from the side because packed men cannot spin round and can only strike what is before them, not because a rule says "side: ×1.25". Existing modifiers are not all wrong; remove them when a physical cause can take their place. Revisit if the owner finds fights unreadable or one-sided.

### D6 · A general who plans, watches and corrects

**Owner direction, 28 December 2026, 23:40:** "it's direction, and I trust it", about [the direction review](audit/2026-12-28-direction-review.md). The evening to build toward: you spend three minutes arranging an army and give your captains their opening instructions. The enemy shows something you had not expected. You send one desperate correction, your men nearly break, a company you forgot saves the battle, and you want the same opponent again at once. So Towers is about preparing, watching and a few corrections that matter, never about clicking faster than an AI.

- **Judge the whole screen, not each control.** No new visible control until the ones there have been looked at together. The answer to "the AI has more orders" (D2) stays: every order can be found, few are on show.
- **Captains say why** when they do something other than what was drawn: a short line, only when it differs.
- **It is plain who will move:** the main body, those picked, those sent off, or truly everyone.
- **Reasons to fight.** Waiting in a good place must not be the best plan every time. Prefer ground or people worth moving for over changed damage numbers.
- **Balance is a set of relations** (spears beat horse in front, lose from behind, and so on) that come from bodies (D5).
- **A model that picks from a list and one that writes its own plan are different contests** and are labelled so.
- **What brings someone back twenty times:** a rival who remembers how you beat them, wild experiments in seconds, soldiers you would hate to lose, and, much later, commanding beside a friend.
- **Polish first** (owner, 23:44 the same day): two players and local AI come way after moving, formations, placing and commanding are polished.
- **The order is a guide** (raised by Codex, taken up by the owner as very important, 23:48): a timeline that cannot bend would stop the project from learning. See [how it moves](../PLAN.md#how-it-moves).

The review's percentages and scores are its opinion. The order of work is in [the plan](../PLAN.md#the-timeline). Revisit when the owner's play shows a different weak point. The owner changes the direction; contributors choose the technique.

### D7 · Where alpha effort goes

**Owner, 29 December 2026.** Prioritize the experience of directing and watching a battle. Defer publishing, installer work and extensive setup guides. Give local AI much less attention. Keep the owner informed without requiring attendance. This refines D6 for this phase.

**Default when choosing work.** Take a live problem in [PLAN](../PLAN.md). For command work distinguish what was requested, what happened and what persisted. Alongside fixes, leave room for a reversible experiment that makes the same battle worth watching or changing. Keep a quick no-account duel, agent competition and fair comparison available.

**Exceptions and expiry.** Fix a broken development launch or a regression in an existing adapter when needed. Reconsider setup when someone actually invited to play cannot join. Reconsider local inference when a requested matchup depends on it. Owner requests take precedence. A trigger opens a decision, never permission to publish, spend credits or download a model.

**Trial review convention.** For work that changes direction or the player's options, update the affected plan row and replace the brief when its facts change. In the handoff give the displaced choice, evidence and a condition for revisiting it. A reviewer should flag silent changes of priority or unsupported claims of play. A reasoned exception belongs in that same handoff. Routine fixes need no ceremony.

Reassess this convention at the next broad owner review. If the brief duplicates the rows or goes stale, shorten or replace the format and retain the ability to catch up quickly. No CI gate, quota, waiting for play or new approval step.

## How to open the next substantial PR

Give it a player-facing title. Cite the owner request in your own words, the relevant decision and source revision. Separate what the PR changes now from what it recommends. Explain a serious alternative, what would change your mind and any idea left behind. Name the affected experience, not just the files. State what was read, observed, inferred and left unverified. Use the optional section of the PR template. No transcript, credentials or private match data.

For stacked work, name the parent PR and target its branch while it is open. Review the incremental diff. After its parent lands, verify the next base and diff, especially after squash merges. A downstream proposal does not silently amend the parent.

**Example of a useful closeout:** “D2. The player can recall the same reserve after the center routs. We kept the existing panel and changed the slot mapping. Touch still needs a way to recall an off-screen reserve. The proposed permanent roster would cover the crossing, so the next candidate is a temporary locator.” This example describes a possible future change, not current behavior.
