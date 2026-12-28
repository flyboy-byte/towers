> Independent direction audit brought in by the owner on 2026-12-27, kept word for word. Proposals for after the polish stages, plus one correction to stage 3. Checked against the code on the same day: learned history is stored by colour, and the lobby shows the other army's size, cost and words before the fight.

# Towers | How to grow without losing the original game

27 December 2026 · [GitHub snapshot d0ffd20](https://github.com/flyboy-byte/towers/tree/d0ffd20a8ff084253232e6b3a164a4e386a241e1) · Independent direction audit and future handoff

**Status:** proposals for after the current polish cycle. [PLAN.md](https://github.com/flyboy-byte/towers/blob/d0ffd20/PLAN.md) remains the active queue. Preserve its one-owner approach. Nothing below authorizes a rewrite, a second controls implementation or a paid match.

## The game I would build

Send a friend a battle challenge. They open a battlefield with the terrain, spending limit and victory condition already set. You bring a general from a subscription. They bring a model running on an old desktop. Both generals privately spend the same allowance and place their armies. The reveal takes ten seconds. One predicts a cavalry breakthrough. The other has spent a third of its money preparing the crossing.

From above you see the trap. At ground level you recognize the standard bearer who stayed behind when the line began to crumble. Your reserve opens a path to soldiers who have already yielded. They rally and two companies limp home. When the battle ends, either of you can see the decision that mattered, change one thing and call for another round.

The same crossing might later decide a four-kingdom war. A person who only wants to watch that one fight should have a complete evening in the first mode.

**My strongest recommendation is to expand the number of interesting matchups a person can create, share and revisit before expanding the number of systems they need to learn.** The next big release should make a three-battle rivalry irresistible.

## 1. Original intent audit

The opening reference was a watchable 3D competition. The screenshots showed 17 against 24, spending 2,930 and 3,000 gold. The useful distinction is equal opportunity and different ideas. Equal headcount would erase part of the contest. Preserve the drama of the reveal, readable opposing silhouettes, price choices, a clear objective and camera movement between the whole line and a handful of soldiers. Give Towers its own terrain, art, interface and rules.

| What the owner wanted at the beginning | Where the pinned build stands | Keep it honest as the game grows |
|---|---|---|
| Put models head to head for fun | Playable. The [earlier record](https://github.com/flyboy-byte/towers/blob/d0ffd20/docs/BATTLES.md) includes 15 Sol versus Sonnet games and eight human versus Sol games | Retain a direct AI match from the opening screen. No account, campaign or result database required for a local preset duel |
| A fair budget with different armies | Purchases, formations, works, multiple purses and equal-roster controls exist | Preserve both free drafting and identical-roster experiments. Test that neither planner sees the opposing deployment until lock |
| A visual battle worth showing someone | Godot, close combat, spectator camera, terrain and new artwork exist | Prove a viewer can see the two plans, first contact and the turning point without reading logs |
| Intelligence should affect the outcome | Agents give plans, rules, live orders and negotiation | Separate buying skill, command skill and campaign judgment. Explain timing, luck and side advantages |
| Any suitable agent, including inexpensive local models | MCP tools and provider launch paths exist | Publish a tiny compatibility exercise. Establish at least one real local-model match and one guest-machine match before claiming portability |
| Swarms and local computers | Captains and individual champions are meaningful foundations | Run a team with separate machines, independent seats and a fixed combined budget. A champion is a special character, not the default way to simulate every soldier |
| Protect subscription usage | Rules, scripted opponents and event-driven updates reduce dependence on calls | Offer a strict deployment-only mode. Show a session ceiling and what happens at the limit. Track unavailable usage as unknown |
| Play with a cousin and accept contributions | Phone seats, Linux host, standalone Godot path and early Android work | Measure time from invitation to first order on real hardware. Let a contributor add one challenge without editing combat code |
| Battles that matter across years | Realm already has councils, pacts, pledges, recruitment, mercy records, stories and saves | Make one consequence visible across battles before adding an economy. Preserve quick battles indefinitely |

The biggest drift risk is becoming a large medieval strategy game in which agents happen to be selectable. The other risk is a model evaluation tool that expects someone to enjoy watching a scoreboard. The shared asset is a legible contest where two ideas have physical consequences.

## 2. What actually changed and what I checked

Eleven commits landed between the [previous polish review and this snapshot](https://github.com/flyboy-byte/towers/compare/74e6a51f8b8cbd2ad0a5453f325baed8b8b23674...d0ffd20a8ff084253232e6b3a164a4e386a241e1). The [backlog](https://github.com/flyboy-byte/towers/blob/d0ffd20/docs/BACKLOG.md) now separates work implemented but awaiting play from open items.

- **RAN.** Eight tests from test_realmroom.py and test_warroom.py passed in a focused checkout. A Pydantic settings warning remains. This was not the whole suite.
- **RAN.** Repeated the prior continuity stress check with ten seeds for each of two, three and four bot lords. Across 30 simulated wars, 270 saved councils and 768 artificial battle outcomes, zero paired next-order dictionaries differed. Previously all 270 differed. I advanced the uninterrupted branch with alternating synthetic winners, granted quarter and unchanged troops. I compared the next bot orders immediately after each restore. This establishes the narrow fix, not graphical campaign reliability. Move that item from open to verified for this scope.
- **RAN.** In Godot 4.8 I extracted the current selection and queue methods from [reins.gd](https://github.com/flyboy-byte/towers/blob/d0ffd20/fight/reins.gd#L809-L878) and stubbed formatting and option expansion. Empty selection queued nothing. Reversing the selection replaced Hold with Charge. A delayed Hold remained alongside the immediate Charge. This passes the earlier logic failures. The mouse, touch gestures, actual option controls and rendered overlays still need human play.
- **READ.** [Journal](https://github.com/flyboy-byte/towers/blob/d0ffd20/arena/journal.py) now records build and engine when available, purse and memory mode. [Fairness](https://github.com/flyboy-byte/towers/blob/d0ffd20/arena/fairness.py) distinguishes seat appearances and separates siege results from general ranking. Preserve rules and content identities for custom challenges. A recorded match summary alone cannot reconstruct a fight.
- **READ.** The plan has incorporated the polish direction. Its stage-three success condition does not explicitly require recovery after surrender. The backlog mentions a rescue test. Restore the requirement below before closing that stage.
- **UNCHECKED.** No latest-build graphical fight, private logs, subscription calls, phone or Android tests, remote swarm, audio review or graphical performance measurement in this audit. Code on main cannot establish what is in another agent's worktree.

### One correction for the active plan

Suggested stage-three acceptance text:

> A company has already yielded. A reserve breaks the encirclement, opens a route and delivers Rally while the battle is still live. Its banner remains selectable. Reachable, fit soldiers visibly reform with their existing health and fatigue. Wounded soldiers receive care. Those still under guard remain held. The result counts each soldier once. An accepted army-wide capitulation still ends the game.

Keep this small. Test victory detection so a last active reserve can actually rescue people. Leave camp garrisons, disarmament, escape and organized revolt for separate experiments. A surrender warning alone misses the owner's late-rescue requirement.

## 3. Protect the original through a permanent acceptance match

Create a small, versioned scenario called **First Crossing** using an existing open field or ford, existing art and existing soldiers. Make it the first thing every major release must still do well. This is a proposed fixture, not an existing command.

- Two scripted opponents work offline after installation. An available MCP general can replace either one without changing battle rules.
- Each gets 3,000 credits for the reference exhibition. Also keep a smaller preset for modest machines. One plan spends on numbers, another on quality and position. No fixed winning side.
- Both players see the same public rules and terrain. Each submits privately. Show readiness without leaking troops, cost breakdown, private messages or tactics. Reveal only after both deployments lock. For a human who also hosts, hide the other plan until their own is final.
- The reveal compares names, costs, headcounts, formations and one falsifiable prediction per side. Example: “Their cavalry will reach the bridge before our archers run out of cover.” Let spectators skip the reveal.
- During combat show only what the viewer needs. A wide shot establishes the line. A short grounded shot shows an individual consequence. Return to context. A manual camera always wins over an automatic cut.
- Finish with objective, losses, one prediction checked against events and a clear action to rematch, swap sides or change one decision. Never invent certainty about causes.

**Release test.** A new viewer should be able to answer who spent on what, what changed and what they would try next. Run a scripted duel with external models disabled. Confirm no model calls after lock in deployment-only mode, including winner recaps and champions. Repeat with user camera control and at two frame cadences. A campaign feature fails this test if it delays or complicates the duel.

## 4. Stage 6 | Rivalries before a bigger world

This is my recommended first expansion once the owner passes stages 1–5. Use the same host and the same battle. Add only enough structure for three rounds to build on one another.

| Round | What changes | What players find out |
|---|---|---|
| 1. Blind draft | Equal purse, fresh opponents, no live orders | Which opening plan works? |
| 2. Mirror | Retain exact purchases and opening rules, swap starting sides with mirrored deployment on a symmetric map | Did terrain or side assignment help? This is a diagnostic rematch, not a new independent model decision |
| 3. Adapt | Both receive the same public recap, redraft privately, each declares one change | Did the losing general understand the problem? Did the winner anticipate the counter? |

Show a simple three-round story. Round 2 is diagnostic. Do not silently count it as a second independent strategic win. If competitive scoring is wanted, keep a separate format with complete mirrored pairs and predeclared scoring. A decider with live orders belongs in an exhibition, not a mixed-mode ranking.

**Credit arithmetic.** With two external generals, rounds 1 and 3 require four planned external draft decisions total. Round 2 reuses the locked plans. A decision may still invoke several tools, retries or billable model turns. Keep briefing compact, cap retries and use deterministic recaps. Offline runs need zero paid calls. If a general disappears, finish under its last accepted rules and disclose the fallback.

**Minimum implementation.** Save the two validated deployments, conditions and seed. Add a side-swap transform that preserves left and right from the commander's perspective. Offer a neutral result card and a fresh or study rematch toggle. Use a stable competitor ID, because a model changing colors should not inherit the previous occupant's private memory. Recheck [FightRoom's side-indexed history](https://github.com/flyboy-byte/towers/blob/d0ffd20/arena/fightroom.py#L442-L455) before using it for this feature.

**Stop condition.** If players skip the second round, offer the mirror as an optional diagnostic. If they ask to tweak a formation before leaving the result screen, invest next in that interaction. Never force a series to play a single battle.

## 5. Make the spectacle portable

I would build a shareable challenge before a public matchmaking service. A cousin can create a problem, send the file and receive a replay. Different schedules, slow networks and uneven machines become less of a barrier.

### Three different artifacts

1. **Challenge.** Public map and content IDs, rules version, objective, purse, legal units and works, seat roles, observation policy and seed policy. Includes a scripted baseline if desired. Never include access tokens, local paths, arbitrary scripts or provider credentials. An offline challenge is not proof against a player reading the opponent file.
2. **Match record.** Immutable locked deployments, actual seed, build and content IDs, accepted inputs with effective ticks, outcomes, fallback and team usage. Record original command intent separately from validated actions. Give each soldier, company, order and encounter a stable ID. Keep private logs separate from public exports.
3. **Replay.** Start with a same-build rerun from locked plans and recorded commands. Replay without providers. Compare checkpoint state and final outcome. If a build or content mismatch invalidates simulation, show the event timeline rather than silently simulating a different battle. Add seekable checkpoints later.

Use the current journal and results UI for the first increment. Test with a delayed charge, a canceled order, a surrender followed by rescue and a negotiated ending. Include command delivery time and effective tick. A series of intention strings or sparse position samples is insufficient.

### Spectator editing without artificial drama

Candidate moments include a line opening, exposed archers, a countercharge, a broken promise or the first successful rescue. Rank by observable state change and connection to an earlier prediction. Show a few seconds leading into each event so the viewer sees the cause. Avoid repeated cuts around the same casualty. Respect manual camera control and let the user pin a company or champion. Keep camera and sound isolated from combat randomness.

The first useful export can be as small as a result card with three timestamped moments. Then add replay seeks. Leave automatic video production until the match can be reproduced. No extra narrator model is required.

## 6. Expand in four directions without creating four games

### A. The local team against the flagship

The original experiment deserves a named, repeatable event. Start with a single external commander, then a cheap general and one scripted captain. Next replace the captain with a real local model on a separate computer. Only then try a general and three captains against one flagship.

- Keep the authoritative simulation and rule checks on one trusted host. Workers bring their own credentials and receive seat-filtered summaries through MCP. No graphics engine on a worker.
- Begin with briefing, legal deployment, wait for relevant news, one valid order, observation and disconnect recovery. Record model and adapter versions, response latency, rejected orders and fallback. A client being able to speak MCP does not guarantee good tool use.
- Give captains distinct responsibility. The general sets reserve policy and priorities. A wing captain can respond to local threats. Define what a later general override cancels and tell both commanders about it.
- Use the same combined observation and order budget for the whole team in a controlled comparison. Also run an unrestricted exhibition if desired. Record waiting time and actual usage where available. Never equate a wake, tool call, model turn and dollar amount.
- On timeout, retain standing orders and let soldiers use local judgment. Pause and slow-motion policies must be declared. For a benchmark, use common decision windows or freeze external decisions during a user pause. Avoid awarding a slow-motion host more real reasoning time.
- Keep champions rare and opt-in. Follow one ordinary soldier through a duel before increasing model count. Hundreds of soldiers should remain affordable even with no model connectivity.

The real question is whether delegation notices a threat earlier or preserves a wing that a lone general loses. Record one concrete example for or against that claim. A small model losing every match is still interesting if the game makes the skill difference understandable.

### B. Bigger battles and more tactical variety

Scale by giving the viewer more to decide. A bigger empty field can make the game less interesting. Reuse current maps to test a relief column, delaying action or defended crossing. Each needs one scoring rule that changes how a commander spends the same purse. Begin with one scenario, not three new systems.

My first choice is **Hold until relieved**. A smaller force must preserve a route until a reserve appears. Split the existing purse between initial troops and the delayed reserve. Publish the arrival zone and time. The defender chooses how much to hold back. The attacker decides whether to rush the position or intercept the relief. This exercises the rescue rule, runner delay, terrain and morale together. Score the objective explicitly. Keep this asymmetric mode out of ordinary duel rankings.

Measure 50, 100 and 200 soldiers per side with the actual graphics and a real spectator camera. Record frame-time spikes, simulated ticks per wall second, peak memory and time to issue an order at first contact. Compare headless and rendered runs. Scale formation summaries, distant poses and effects before sacrificing local reactions. If one fight cannot be read, adding a second front makes it worse. Consider a native subsystem only after an isolated profile and parity test justify the extra toolchain.

### C. The four-kingdom campaign

Keep the inspiration from [System Under Test](https://youtu.be/rbyul4Z02Cc). The original reference used a twelve-year contest. Towers already has a shorter seasonal campaign. Do not rebuild it to match a video.

The first worthwhile end-to-end demonstration is a public promise, a negotiated release, a saved council, and a later encounter involving the spared soldiers. Open the original letter from the later encounter. Identify the surviving group, state what happened and show which part is only a ruler's claim. If the group never appears again, report its actual fate. Test it with scripted fixtures before letting live models improvise.

Then try one scarce resource only if play shows a missing decision. For example, provisions could determine whether a relief army moves now or rests. If current recruitment and travel already force that choice, skip the resource. Avoid mandatory economic homework for a battle player.

The eventual hierarchy can include a ruler, field generals, wing captains and rare champions. Start with one commander holding multiple roles. Split a role only when someone can describe the distinctive decision it owns. A ruler should be able to delegate battles and return at the next council without an open model session.

### D. A game friends can build together

A contributor should be able to make a challenge using a map, a budget, a starting problem and a legal opening plan. A second player should validate and run it without editing code. Start with data-only packs and a schema version. Check geometry, cost, deployment zones, duplicate IDs, supported rules and asset attribution. Keep executable mods out of shared data packs.

Use a phone as a command seat first. Test joining, rotating the screen, reconnecting mid-battle and changing sides after a rematch. Test the standalone Android path separately. Maintain one shared suite of legal and illegal requests for Python and Godot. Keep ordinary LAN mode on trusted networks. For remote sessions use a private authenticated connection, seat revocation and filtered spectator views before opening access. No public server is required.

## 7. Make comparisons honest without making fun expensive

| Question | Controlled setup | What to report |
|---|---|---|
| Who drafts better? | Same purse and brief, independent private plans, no live calls | Paired outcomes and formation choices |
| Who commands better? | Identical initial rosters, equal information and order opportunities | Objective success, useful interventions and latency |
| Does learning help? | Same public history versus fresh, stable identities and separate opponent pools | Which adjustment was made and how it performed |
| Can a swarm compete? | Same total team allowance, same maps and side rotations | Results, usage, disagreements and fallback |
| Who rules better? | Rotate homes, known scoring, independent campaigns | Territory, survival, pledges, concessions and substitutions |

Keep an exhibition tab for wild combinations and a separate controlled report. Never pool different rulesets, builds, model revisions or siege roles by default. Start with three seeds on two existing symmetric maps, swapping sides for each. Twelve battles are a screening pass. Reusing a plan across all seeds measures that plan, not the full range of the model. Count independent drafts separately. Report interruptions and draws. Do not claim universal model superiority from the weekend record.

## 8. What I would put on the wall

Every feature proposal should answer four questions in plain language.

1. What decision does a player or commander gain?
2. What would a spectator actually see or hear as a consequence?
3. What does it cost in setup, credits, frame time and ongoing maintenance?
4. Can I still start a quick local duel and get a meaningful rematch without it?

For a technical fix, substitute the failure it prevents for the first question. An idea with no compelling answer belongs in the backlog. Keep a short original-intent section at the top of the plan, a stable scripted scenario and one actual captured match per milestone. Preserve a baseline a future contributor can run and compare.

### Suggested sequence after polish

| Order | Small deliverable | Evidence to continue |
|---|---|---|
| 1 | First Crossing and private plan lock | Offline duel, hidden plans, readable reveal and zero post-lock calls |
| 2 | Rematch with fixed plans and stable identities | A player voluntarily changes a tactic and tries again |
| 3 | Shareable challenge and same-build replay | Another computer reproduces the match without model access |
| 4 | One real remote captain against a scripted rival | Disconnect recovery and no role leakage |
| 5 | Local team versus flagship exhibition | One explainable benefit or cost of delegation |
| 6 | One relief scenario or one linked campaign story | Pick whichever the last playtest made people ask for |

If time is scarce, stop after step 2. It preserves the reason Towers began and produces something fun without asking the project to become a second job.

### Paste into a future agent session

> Read the current PLAN.md, docs/INTENT.md and docs/BACKLOG.md. Pin main and check for work in progress. Do not interrupt stages 1–5. When the owner opens expansion work, audit one existing AI-versus-AI path from lobby to rematch. Use scripted seats and no paid providers. Identify where a plan is accepted, when it becomes visible, what the opposing seat can observe, which calls continue after lock, and whether swapping colors changes identity or history. Show one failing or passing fixture and the smallest change needed for a private deployment-only duel. Keep the existing game playable. List what you ran, read and could not verify. Do not introduce a second engine, hosted service or new campaign system.
