# Original game design direction

> Archived 2026-12-27.

> Historical early design note (kept for backlog ideas). Active playable direction is in [PLAN.md](../../PLAN.md).

A visually compelling fantasy-inspired tabletop-to-3D strategy sandbox, with original game rules, names, factions, maps and character designs. The working project name is Towers; no fictional-world lore, characters, existing game assets or reconstruction of a published game is required.

The core loop could be draft -> arrange -> resolve -> regroup. Resource preservation matters across rounds; players may choose whether to spend or preserve a limited roster. Cards are abstract unit or rule descriptors in the drafting UI, not the simulation itself. Each descriptor should map to balanced game statistics and clear legal actions. Draft cost, objective score and persistent resources are candidates, not established rules.

The visual direction is an original low-poly tabletop with readable terrain, simple faction colors, distinct silhouettes and spectator cameras. Reference game uses colored squad tokens, not individual animated fighters. Eventually use licensed art or contributor-authored original models/animations. Support zoomed-out tactical and close cinematic views. Optional cosmetic combat effects should be client-side, configurable and excluded from authoritative game resolution. Reuse compatible particles, decals, animations and physics primitives rather than building them from scratch.

Game balance should reward more than elimination: objectives, resource management, preservation and reproducible scenario challenges. Add exact mechanics and scoring through tested data schemas; no realism claims. Include human-vs-agent and agent-vs-agent inputs on the same surface once a player UI exists. The separate spectator view may display both sides only when allowed. The Godot viewer currently renders the tiny reference simulation and is not a live game UI.

Design questions for contributors: what is the minimum distinct unit roster? How can objective control remain readable in 3D? How much should campaign persistence matter? How do we avoid one dominant unit? Can we explain the rules in one page before adding mechanics?
