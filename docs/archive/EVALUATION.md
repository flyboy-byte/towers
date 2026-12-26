# Phase 0 evaluation sheet

> Archived Phase 0 evaluation sheet. The owner lifted the no-gameplay gate on 2026-12-26 and a playable build lives in `game/`.

Copy this page for each candidate. Use stock demos only during foundation selection. Mark each item RAN, READ, INFERRED or UNCHECKED. A missing observation stays unknown.

## First pass · finish within one session

Use the [battle experience checks](../BATTLE_EXPERIENCE.md) to record placement granularity and standing reactions separately from knockdowns.

1. Record upstream URL, revision, operating system, CPU, RAM, GPU, driver, resolution, renderer, runtime and dependency versions. Check that demo assets and mandatory dependencies have a usable license. Record network, Steam and account requirements separately for install and play.
2. Open the stock demo on Linux. Time launch to first visible battle and count manual steps. Repeat with the network disconnected after installation. Record external requests or missing content. Skip a candidate if a mandatory Steam or proprietary core dependency is confirmed.
3. Watch a standard field battle close up. Capture three timestamps or screenshots showing motion before contact, visible reaction and recovery or rest. Does momentum matter while someone is standing? Is a fall an animation, a simulated body, or both? Does an ordinary clash still look good at half speed?
4. Watch the same encounter from above. Can a spectator distinguish teams, formations and a change of orders without debugging overlays? Can they follow an individual? Would they watch another round?
5. Record the first blocking problem and the smallest comparison that could resolve it. Do not start a port to solve an uncertain problem.

## First candidate · Legiomachia

After reviewing dependencies in an isolated checkout of the [pinned source](FOUNDATIONS.md), use its stock tooling. The following are planned Linux commands derived from the manifest and bench source. [F-01](../evidence/F-01.md) ran them on 2026-12-26; add `LEGIO_LANG=en` to read unit names in English, and don't expose the dev server to a network.

```sh
git clone https://github.com/reki2000/legiomachia.git
cd legiomachia
git checkout --detach e3ee9c5ee6f77668c8d168b5ed173b78efbd0406
git rev-parse HEAD
node --version
npm --version
npm ci
npm test
ERA=europe-mid SEED=7 node tools/bench.mjs field S 60
ERA=europe-mid SEED=7 node tools/bench.mjs field S 60
npm run build
npm run dev -- --host 127.0.0.1
```

The two benchmark runs should use separate processes. Compare game results and counts, excluding wall-clock measurements. A passing snapshot is limited evidence because the upstream test allows tolerance. Confirm the selected era actually appears. A size preset is a multiplier, not an army count. Record the actual number of agents.

## Second pass · finalists only

| Question | Measurement | Failure or follow-up |
| --- | --- | --- |
| Can the host keep up? | Record ms per simulation step, simulated seconds per wall second, process peak RSS and actual population. Repeat three times after warm-up. | At 60 fixed ticks/s the complete tick budget is 16.67 ms. Sustained misses require profiling. A mean alone hides spikes. |
| What does presentation cost? | Compare the same scene overhead and close up. Record p50/p95 frame time at fixed resolution and quality, with and without cosmetic effects if available. | Separate GPU and simulation cost. Avoid extrapolating from a different scene. |
| Can a match last? | Try a sustained 15-minute stock session if supported. Record memory at start, midpoint and end, slowdown and why it stopped. | A naturally short encounter is inconclusive. Record a separate repeated-match test. |
| Is the game fair? | Swap sides with the same scenario, inputs and seed where supported. Check automation, delay, objective rules and unavailable commands. | Record intentional asymmetry separately. A symmetric final score alone is insufficient. |
| Can control be isolated? | Identify native, documented ways to accept bounded commands and produce per-side observations. Inspect whether opponents or spectators need the whole live world. | Unfiltered state cannot go to a contestant. Record the adapter cost. |
| Does reuse actually save work? | For every stack layer record stock, configuration, adapter, replacement or unknown. List critical replacements first. | Prefer a stack preserving hard-to-replace behavior over one winning by feature count. |

## Decision output

Write one page using [the decision template](../DECISION.md). Include the best evidence against the recommended stack, which pieces will remain upstream, what would be maintained locally, and what additional result would change the choice. Make a separate call on controller quality and battle scale. No soldier build until the foundation decision is reviewed.
