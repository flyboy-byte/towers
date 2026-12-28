# Early engine and match questions

> Moved out of [INTENT](../INTENT.md) on 2026-12-27. Written before the Godot game; the engine choice is made.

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

Use the [foundation review](STACK.md) and [working plan](../../PLAN.md). The tabletop and campaign examples above are optional later strategy ideas.
