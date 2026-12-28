# Benchmarks, credit conservation and local-model competition

> About the grid prototype. For the Godot game use `python3 -m arena.compare`.

The first benchmark compares two deterministic/seeded scripted policies, swaps sides on each seed, and reports scores and aggregate results. This is a software baseline, not an LLM leaderboard.

## Experiment families

1. Same single-agent interface and equal decision budgets, no helpers: model-vs-model.
2. Same cheap-model squad count; compare commanders (when implemented).
3. Same commander; change subordinate models or architecture.
4. Same total inference budget; compare one large agent vs several small agents.
5. Unrestricted personal-resource league: enjoy heterogeneous hardware; report compute and usage, no fairness claims.
6. Code/policy league: agent synthesizes an offline bounded declarative policy, evaluated on held-out scenarios. Sandbox and policy language are still TODO.

A powerful model like Fable should on average reason better than many small models, but that is a hypothesis. Small models may outperform in a narrow game when supplied accurate state, tools, repeatable deterministic fallback, parallel division of labor, and sufficient compute. Don't claim that a weak model beats a frontier model generally from one map or one match. Don't use expensive frontier models as the sole referee.

## Two categories of benchmark

**Reasoning league:** identical observations/actions and simulated time, deadlines long enough for all models, strict invocation/decision/communication cap. Record exact model identifier, reasoning settings, prompt version, provider, runner, seed, side, game build commit and agent topology. Use paired mirrored seeds and holdout scenarios. Report win/draw/loss, absolute objective score, margin, timeouts, invalid commands, total calls and observable input/output token counts.

**Operational league:** equal wall-clock deadline and externally measured resources. A local network of small workers can be advantageous here: throughput and parallelism count. Track GPU/CPU, memory, model quantization, wall time, and energy if measured. Model-provider credits are not interchangeable across subscriptions; report raw observable counters separately. Do not imply equal nominal token counts mean equal monetary or reasoning cost.

Future per-match metrics and tournament ratings should report uncertainty, stratify by map and budget, use a baseline ladder, and compare against simpler scripted heuristics. A first meaningful model experiment: 10 paired seeds under tightly limited calls, then 30+ paired seeds if the cost is reasonable. Seed reproducibility of the engine does not guarantee reproducibility of a cloud model response.

## Conservation

Use small filtered structured observations instead of screenshots by default (reserve screenshots for explicit vision benchmarks). Avoid per-unit/per-tick inference. Run deterministic controllers between decision events. One batch per time window. Cache static rules locally; collect summaries/deltas. Run toy simulations and stress tests with zero model calls; test rule changes offline. Hold on timeout or invalid result. Direct subscription adapters should bound invocations; do not retry endlessly or silently switch model.

Current worker: one model call per observed epoch, max-calls option (24 default), one timeout per call; no retry for invalid orders. After exhaustion, the worker holds. The server caps HTTP requests and action batches but cannot cap a remote provider's inference. Token accounting is not implemented yet. The current offline benchmark costs zero subscription usage; its results do not establish model skill.

Suggested first network experiment: local 1B–8B models appropriate for machines' actual RAM and latency (not a guaranteed recommendation) versus one larger agent. Compare one small model, three independent small agents, and the frontier model using identical scenarios; add hierarchy only after these baselines work.
