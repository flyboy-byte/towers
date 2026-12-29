# Towers · Development strategy

**Owner direction, 28 December 2026.** The owner created the project and endorsed the vision developed in conversation with ChatGPT (OpenAI Codex). Codex wrote this synthesis and the [longer design essay in PR #10](https://github.com/flyboy-byte/towers/pull/10). Credit identifies the source of the design work. The owner's endorsement gives the direction its weight. Claude, Codex and human contributors have the same responsibility to carry it forward and challenge specific assumptions with evidence.

## What to preserve across sessions

The original pleasure was looking at two armies before they collided and arguing about which AI had understood the ground. Keep that first evening possible. Two people can watch two models spend the same allowance, commit privately, reveal distinct plans, and fight a readable 3D medieval battle. A person can take a side, direct a subordinate, coach between encounters or just watch. An ordinary offline match stays complete and a deployment-only duel costs no further model calls after lock.

The deeper ambition is to make playing as creative as building. A player sees an opportunity the general missed, tries it, gets surprised and has another idea. A friend can disagree and prove a point on the same ground. A small model can hold a wing well enough that a human trusts it again. The distant possibility is a field of independent powers with interests of their own.

**Protect the decision, the visible consequence and the freedom to try another idea.** A feature can exist in code while the experience is still missing. A replay button that produces an unexplained different battle breaks trust. A captain who needs approval for every movement creates more work. A beautiful charge that conceals the reason the spears held leaves the spectator guessing.

## How to interpret an assignment

Read the current owner request, [intent](INTENT.md), [active plan](../PLAN.md) and the material the owner points to. Current explicit instructions settle changes in direction. The plan coordinates work. It cannot quietly veto a newly requested direction. The design essay supplies context. Its example scenes, suggested numbers and experiments do not set mandatory scope or timing.

When the owner hands over a review for implementation, carry its material goals into the work. Do not reduce it to the easiest bug fixes, quietly drop the creative part or mark a substitute complete because a related feature already exists. Conversely, a request to assess an idea authorizes an assessment. Respect the scope actually requested.

- **Trace the request.** For a broad handoff, distinguish requested outcomes, proposed ways to reach them and future possibilities. Check the current revision for work already done. Preserve the reason behind each requested outcome in the existing plan or brief when it goes beyond this session.
- **Use judgment about implementation.** Reuse a suitable system or improve the approach when it preserves the intended experience. If a premise is wrong, show the code, measurement or play observation that changes the decision. A proposed alternative should say what the player gains and loses.
- **Account for unfinished work.** In the handoff, cover each material requested outcome with what changed, what demonstrated it or what remains and why. If an idea must wait, name the dependency and the next useful action. Keep a consequential disagreement visible. A generic “later” is easy to lose.
- **Keep going where authorized.** A question about one feature need not stop independent work. Ask the owner when alternatives change the promised experience, costs or scope and the answer cannot be inferred. Preserve existing permission, privacy, licensing and compute limits. This strategy does not authorize spending or live provider calls.

For example, “make a local captain worth trusting” requires a real delegation path, discretion over a bounded job, a report the player can act on and a way to take back control. A connection picker alone only establishes that the player can choose a seat. A scripted captain can exercise the interface while a real local run remains explicitly unverified.

## Work in coherent batches

There is no required alternation between building and playing. A long autonomous run can include several related changes, several small commits and multiple automated checks. The owner can play a complete evening's worth of changes together. A focused experiment is useful when a particular uncertainty is expensive. It is optional, not a universal development rhythm.

Choose the size of a batch by how safely the work can be integrated and how much it depends on an unanswered question. For instance, deploy a formation, see the rider depart, recognize the troops' response and find the order in the chronicle. Those changes can travel together. Rewriting collision rules and retuning every weapon at once would make a balance regression much harder to explain.

For multiple contributors, agree on the shared event or data shape first. Give each shared file one editor at a time. Others can work on independent consumers, fixtures, presentation and verification. Integrate through the real player path. Keep reversible changes separable. Use the existing plan and backlog rather than another competing task list.

Run relevant checks as work proceeds. Separate code read, automated results, observed footage, actual play and inference. Owner impressions matter for judgment of feel. Their absence does not stop engineering, documentation, measurement or other authorized work. Collect open questions for a useful play session. Never claim enjoyment from a green test.

## Strategic bets that can proceed together

These are directions to draw from when choosing work. They are neither a fixed sequence nor a request to implement every example.

### Make the encounter worth watching

The viewer sees cavalry commit, the spear line set and the opening that decides the charge. A controller can interrupt the camera and never loses a selection to a shot change. Coordinate posing, impact sound, camera position and event captions around the same simulation event. Keep the wide tactical context long enough to understand the close-up.

For a spear passing through a shield, ask which promise failed. A resolved block with a bad pose calls for contact timing and deflection. Damage through an obstruction calls for a shared rules investigation. A crowded pike performing too well calls for a controlled spacing comparison. Choose the cheapest technique that preserves the consequence. Extra nearby animation may depend on the camera. Damage and command timing must not.

Use identical recorded inputs for presentation comparisons. Check the initial clash, the worst hitch, responsiveness and simulation pace as well as average frame time on ordinary hardware. Scale from a readable small fight. A target army size remains open until measured. Also count time to first decision and time to retry. An intentional messenger delay can create suspense. An unexplained stall cannot.

### Let players experiment as freely as developers

The Proving Grounds idea starts with the existing battle. Preserve terrain, budgets and the opposing opening so the player can stagger a pike line, hold six men back or try a rescue. Keep the distinction between replaying recorded events, changing a deployment and inviting an opponent to adapt. Verify the unmodified baseline and disclose divergence or missing live reactions. Make model cost evident before launch.

Follow the idea through to a friend opening a portable challenge with public scenario data and an eligible opponent. Keep credentials, private memory and hidden context out. If players already experiment happily from the chronicle, improve that path before committing to a separate editor.

### Make the intelligence visible

A model's identity should emerge from decisions and consequences. Show the claim, the public evidence and the outcome. Keep a colorful explanation separate from a verified prediction. Preserve an honest inconclusive result. Prefer sparse observations derived from the battle over recurring paid narration. Spectator knowledge must stay out of restricted player and agent observations.

Try a real local general and a single delegated wing. Keep the private explicitly scoped seat, bounded decision budget, clear standing orders and recovery after disconnect. A captain should give the general time to think and occasionally present a genuine dilemma. If delegation amounts to clicking through requests, reconsider its authority before adding more agents.

The original swarm question deserves both entertainment and disciplined comparisons. A rivalry can carry grudges and learning. For comparisons record the map, paired sides, seeds, history, controls, team budget, actual usage where available, latency, interventions and failures. Compare a solo baseline, a team using the same model and a stronger solo opponent. A surprising win is a story worth telling even when it proves little statistically.

### Make defeat create another evening

An army can lose the field and still bring its prisoners home. Let a friend remember who came back, which promise was kept and which captain abandoned a flank. Try rescue, delay, escape or holding until relief on familiar ground. A long engagement earns its time through changing decisions. Look for the moment both generals run out of meaningful options.

Explore limited reports, local initiative and persistent survivors before adding management overhead. Two friends and two AI captains on two sides can teach us what shared command feels like. Independent kingdoms then pose different questions about alliances, neutral parties, victory, betrayal and observation rights. Preserve that ambition without forcing a faction rewrite into unrelated work.

## What to carry into the next session

A good handoff can be short. State the player experience being pursued, what now happens on the real path, what evidence exists and which decision remains interesting. Keep one concrete moment when available. “I saw the horse turn, but I couldn't tell whether my reserve got the order” gives the next contributor more direction than “improve combat.”

During a play session, listen for where someone leaned forward, when they started waiting, what felt physically wrong or unfair and what they voluntarily tried next. The most revealing long-term question is still whether they want to command soldiers directly or command people who command soldiers. Leave room for both answers.
