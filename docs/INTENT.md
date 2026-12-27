# What we want to find out

## What the owner has said (2026-12-26)

Stated by the owner. It outranks the proposals further down.

- Wanted moments, all of them: watching the battle, an AI making a bold or bad call, beating friends, small models against one big one.
- **Gore and physics.** The look leans physics chaos or gritty war. Not cards or board pieces.
- **Long-running battles.**
- **An engine that works with any map.**
- The player's role can be any of: set up and watch, coach between rounds, command a side, spectate.
- The stage is early: shape the idea before more tests or prototype work.
- **Don't reinvent the wheel.** Find what already exists and build only what is missing.
- **FOSS, all Linux, no dependence on Steam games.** Things that are free to use are welcome too. Medieval pitched battles first.
- A good product: fast to set up and use, detailed, and fun to use with an agent.
- **Lots of strategy,** with soldiers driven by confidence, feelings and motivation. See [the proposal](FEELINGS.md).
- **In longer battles, bigger lead agents should learn and adapt.** See [the proposal](LEARNING.md).
- **Multi-agent play.** See [the proposal](MULTI_AGENT.md).
- **Believable minds.** No massive intelligence gaps between commanders or soldiers, and no unreasonably unmotivated or over-motivated soldiers.
- **Soldiers act on their own whenever it is sensible,** all through the battle, not only when losing: shields up under arrows, brace for a charge, close gaps, help the wounded, take cover, fall back and regroup. The owner called this perfect. Orders give intent; the men handle the how (ideas from Defilade, see [FEELINGS.md](FEELINGS.md)).
- Knowing when to quit is also a strategic choice: a losing general can withdraw, offer terms or surrender. The owner would love generals that are losing to negotiate with the other agent. Built in `fight/` on 2026-12-26: short on-screen messages that change nothing by themselves, plus fixed offer/accept/refuse actions that do; the fighting continues while they talk; enemy words reach an agent labelled as enemy talk, never as instructions.
- Judge by reasoning more than long test runs. No scripts written only to prove a point.

Still open: where the key decisions happen, and physics chaos versus gritty war.

See also [Claude's thoughts](THOUGHTS.md) (proposals).

## Why build Towers?

For the fun of watching two armies make surprising choices. A benchmark can tell us who won more often. A good battle lets two friends disagree about the turning point, rewind to it and set up a rematch to test their theories.

The original spark was watching models draft and position armies for a physics sandbox. We want to see what happens when those minds stay in the game. Can a commander trust a subordinate with a valuable squad? Can three local models work together against one frontier model? Would a player spend a scarce decision to change orders now, or save it for the next round?

## What should survive changes of engine or rules?

**Spectacle and clarity.** Let people see large formations move, pick out a favorite squad and follow it through the confusion. A close camera should reveal a moment worth replaying. A wide camera should explain why it mattered.

**Strategy across rounds.** Explore positional advantages, hidden commitments, withdrawal and scarce reserves. A card might stand for a whole formation that comes alive on the 3D board. Try that idea on paper before committing to a deck system.

**Skill, not luck.** Who wins comes from the army, the plan and the men, never from a die. Physical causes first: angle, reach, weight, tiredness, being outnumbered.

**Many kinds of soldiers.** TABS for variety and silliness of weapons, our own designs and a little more real. Medieval only, so no Romans (decided 2026-12-26); good ideas from other times come in as medieval soldiers. Each kind needs a trick of its own and formations that suit it. People and horses only: no other animals.

**Shape the ground.** Not only lines meeting lines: generals buy and place medieval field works (stakes, ditches, barricades, plank shields, wagon forts, caltrops) from the same credits as their men. Built 2026-12-26 with plain looks; not yet part of a whole war.

**Two contests.** Credits: buy any army, then lead it. Same army: only command differs.

**Scale.** 500 soldiers on a normal laptop, then an engine that can besiege a castle.

**Room to experiment.** Give friends the freedom to run ridiculous mismatches as well as carefully controlled tournaments. Support independent squads, delegated command and mixed-model teams as experiments. Keep a lightweight host, private remote play and a way to conserve credits central to the design.

**Reuse first.** Start each feature by checking what compatible engines, mods, animation libraries and licensed effects already provide. For example, optional blood effects could come from an existing particle pack. Check the license, measure the cost on modest hardware and keep cosmetics out of scoring. Spend original development time on the decisions, agent interactions and moments that make Towers distinctive.

These are design priorities. The examples below are open for playtesting.

Towers should make a match interesting to watch even when nobody cares about model rankings. A spectator should be able to point to a decision on a replay, see what that player knew, and understand the tradeoff. The first audience is a couple of people playing over a private connection with computers they already own.

Imagine a three-round contest. You can commit an expensive squad to take the opening objective, save it for a later round, or send a cheaper group and accept a lower chance of winning now. If a squad withdraws, what carries forward? If an agent spends its last decision early, what behavior continues? Those are examples to playtest. The rules are open.

## The interesting matchup

One strong subscription agent directs a whole side. Across the table three smaller local models each own one squad and run on separate machines. The host supplies game observations and collects orders. Each participant controls their own model access. A friend should eventually be able to take a seat manually, watch a replay or bring a compatible client without installing a 3D engine on every worker.

The current split mode gives all teammates the same filtered view. They act independently. The next useful comparison is whether a limited shared message or a single opening instruction improves their performance. A more expensive option is a commander that can reassign objectives during play. Measure how often a message changed a decision before paying for continuous conversation.

A squad is a unit of control. A future renderer might show 50 figures per squad without increasing inference calls. Use existing movement, animation, terrain and cosmetic effects where possible. Keep presentation choices independent of scoring.

## Decisions still open

| Question | Candidates | Evidence worth collecting |
| --- | --- | --- |
| Which existing simulation fits? | [Compare complete stacks](STACK.md) | Check Linux independence, physical contact, reuse, control and scale before building. |
| What should a player decide? | Draft and deploy once, synchronized turns, or event-triggered orders | Play the same encounter each way. Record waiting time and decisions that mattered. |
| What persists? | Nothing, a limited roster, or a campaign resource pool | Paper-test whether conceding a round can ever be rational and whether early losses snowball. |
| How do teams communicate? | Independent seats, bounded messages, or hierarchy | Compare outcomes, late orders and calls against the same seats without messages. |
| What counts as fair? | Equal team decision budget or equal elapsed time | Report both separately, with model IDs, hardware, retries, failures and actual observable usage. |
| How should guests join? | Restricted SSH forwarding over LAN or private VPN, later managed identity | Test joining and removing a guest without exposing the engine or sharing host credentials. |
| What does the spectator see? | Native engine camera or Godot replay | Try one saved encounter on modest hardware. Compare readability, frame time and duplicate implementation work. |

## Working choices

Keep Python for orchestration, the official MCP SDK for client access, JSONL for replay and a small CPU reference game for repeatable tests. Keep model runtimes on their workers. Try the native renderer before paying the maintenance cost of synchronizing two engines. Leave persistent databases, a cluster scheduler and automatic provider launching open until a concrete need appears.

For a first comparison, replay identical scripted policies with both side assignments. Then substitute one local model while the other seats stay scripted. Track how often the model produces legal, timely orders. Introduce a strong remote model only after that works. Three workers with 24 calls each have three times the call allowance of a single worker with 24. For an equal-call trial, try eight each versus 24 total and report whether different decision timing biased the result. Calls alone do not establish equal compute cost.

Grid-v1 has only two objective layouts and a symmetric scripted matchup often ends in mutual elimination. It can reveal broken scheduling or permissions. A claim about strategic skill needs richer decisions, diverse held-out maps and measured model runs.

## When to commit to an engine

Use the [foundation review](STACK.md) and [working plan](../PLAN.md). The tabletop and campaign examples above are optional later strategy ideas.

## 2026-12-26, late

- Mainly **AI against AI, that I can also play**. My own controls still have to get much better.
- **Rules of war agreed between the two sides.** Example: a medic tent hurt soldiers can flee to, which both agree not to attack; soldiers who surrender to a side that agreed get aid, and can later be exchanged.

## 2026-12-27

- Likes the new graphics. Mechanics still rough; playing by hand is a mess: controls must be much simpler, smaller and more intuitive, and selecting and clicking better.
- Surrender (when and how) and prisoner exchange should be better. The goal is polished and lots of fun.
