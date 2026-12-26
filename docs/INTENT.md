# What we want to find out

Towers should make a match interesting to watch even when nobody cares about model rankings. A spectator should be able to point to a decision on a replay, see what that player knew, and understand the tradeoff. The first audience is a couple of people playing over a private connection with computers they already own.

Imagine a three-round contest. You can commit an expensive squad to take the opening objective, save it for a later round, or send a cheaper group and accept a lower chance of winning now. If a squad withdraws, what carries forward? If an agent spends its last decision early, what behavior continues? Those are examples to playtest. The rules are open.

## The interesting matchup

One strong subscription agent directs a whole side. Across the table three smaller local models each own one squad and run on separate machines. The host supplies game observations and collects orders. Each participant controls their own model access. A friend should eventually be able to take a seat manually, watch a replay or bring a compatible client without installing a 3D engine on every worker.

The current split mode gives all teammates the same filtered view. They act independently. The next useful comparison is whether a limited shared message or a single opening instruction improves their performance. A more expensive option is a commander that can reassign objectives during play. Measure how often a message changed a decision before paying for continuous conversation.

A squad is a unit of control. A future renderer might show 50 figures per squad without increasing inference calls. Use existing movement, animation, terrain and cosmetic effects where possible. Keep presentation choices independent of scoring.

## Decisions still open

| Question | Candidates | Evidence worth collecting |
| --- | --- | --- |
| Which existing simulation fits? | Pyrogenesis first probe, Recoil for scale, Godot starter if both constrain design | Drive one small scene from a script. Record reset time, peak RAM, headless stepping, permitted observations, replay fidelity and licensing work. |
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

## When to turn this into a plan

Bring back one small playable rules proposal, one reproducible 3D engine experiment and a measured private two-machine match. Record what each ruled out and what is still unknown. Those results should determine the first milestone. The [work ideas](ROADMAP.md) can be picked up in parallel as interest allows.
