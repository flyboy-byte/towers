# Contributing to Towers

Start with the [foundation review](docs/STACK.md). Current contributions should document an upstream candidate, license, compatibility constraint or existing demo. Use the [decision template](docs/DECISION.md). Gameplay, asset integration and new prototypes wait for the stack decision in [Phase 0](PLAN.md). The ideas below are for later phases.

## Agent handoff

Use [the handoff](docs/HANDOFF.md) to choose **one** assignment. Check current reports first. These prompts describe work against the pinned stock upstream, before gameplay implementation.

### Graphical session · F-02

```text
Work on flyboy-byte/towers, F-02 only. Read AGENTS.md, the foundation queue
and Next session A in docs/HANDOFF.md. Reuse the F-01 stock setup.
Watch the medieval field on real hardware. Record placement limits, living
contact, camera readability, measured performance if available, and one
moment worth replaying. Write docs/evidence/F-02.md. If you cannot see
the game, say so and stop. Do not infer visual quality from source.
No gameplay changes, engine selection or subscription calls. Follow the
repository publication workflow and report the revision.
```

### Source-only session · F-04 follow-up

```text
Work on flyboy-byte/towers. Read AGENTS.md and Next session B in
docs/HANDOFF.md. Trace only the unresolved order-ownership and visibility
questions from F-04 at the pinned upstream commit. Write the narrow
boundary recommendation in docs/evidence/F-04-control.md. Cite source
symbols and what would change your answer. No implementation, duplicate
benchmark runs, provider calls or engine decision. Follow the repository
publication workflow and report the revision.
```

## Evidence workflow

Maintainers commit straight to main. Outside contributors use a short branch and a PR. Check the relevant report and open PRs first. If somebody already has the task, coordinate before duplicating it. If the report is partial, address only the missing evidence. If it is complete, return its link and the next open ID.

Create the path specified by the queue using [the evidence template](docs/evidence/TEMPLATE.md). Keep upstream installations outside Towers. Include short sanitized results, not dependency trees or private logs. Review local links and run `git diff --check`. Documentation-only research does not require the entire Python suite. Start the commit or PR title with the task ID. Leave the box open until the maintainer accepts the report. If you can't push, return the diff and the blocker.

**Checking someone else's work** (a person's or an agent's): open the lines it cites, or repeat the one command behind a claim that would change the engine choice. If it's wrong, fix the report in place and say what you saw. There is no required checker, score or sign-off.

## What would make you want a rematch?

You can start with a sketch. Draw a battlefield, mark where each side starts and circle the spot you expect everyone to watch. Tell us what two different commanders might do there. Or take a replay and point out the first moment you lost track of a squad. Both are useful contributions.

If you enjoy finding existing projects, bring a reusable animation, camera system, terrain tool or effect. Show where it came from, what the license allows and what it would take to use it. A short comparison can save weeks of custom work.

[Read the vision](docs/INTENT.md) or [start a design note](docs/DESIGN_NOTE.md).

The game is still being designed. Start with [the intent and open questions](docs/INTENT.md). You can help without running an AI model, owning a GPU or knowing Python.

## Choose a small contribution

**Game design.** Copy [the design note](docs/DESIGN_NOTE.md) into a new file under docs/proposals/. Sketch one choice a player has to make. Give two plausible options, walk through a turn and describe a way the rule could be abused. A photo of your own paper prototype is welcome.

**Art and replay.** Run the offline demo in the README. Open its replay in Godot and try one readability improvement, such as distinguishing squads sharing a cell. Include a before and after view of the same frame. For external assets include origin URL, author, version, license, attribution and modifications. Check [reuse notes](docs/REUSE.md) first.

**Models and machines.** Try the [private network setup](docs/NETWORK.md) with scripted workers first. Report machine specs, model and quantization if used, deadline, observed latency and missed epochs. Remove hostnames, addresses, tokens, private prompts and account details.

**Engine and code.** The [work ideas](docs/ROADMAP.md) give each experiment an ID and a way to check its result. A report showing an engine fails an important requirement can save as much work as code. Keep engine debug interfaces private.

## Open a change

Use a branch in your fork or a contributor branch if you have write access. For example, from an updated main branch run `git switch -c design/roster-tradeoff`. Commit only the files for that change and open a pull request against main. An issue with a design sketch is fine for early feedback. Discuss new runtime dependencies, changes to permissions or asset licensing before merging.

For code, from the repository root with Python 3.11 or newer run

```sh
python -m venv .venv
source .venv/bin/activate
python -m pip install -e '.[network]'
python -m unittest discover -s tests -v
python scripts/try_swarm.py
```

The last command starts a temporary loopback server and four scripted workers. It checks all seats contributed on time and verifies replay state. No provider credentials are needed. If modifying the viewer, also open a generated replay visually. Headless loading alone cannot establish that controls work or the scene looks good.

In the PR describe what changed, what ran, what you inferred and what remains untested. Design notes can use a paper playtest instead of the Python suite. Use generated credentials only and keep match directories out of Git. Read [security assumptions](SECURITY.md) before changing network behavior. Report security problems privately.
