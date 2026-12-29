# Godot decision · keep shipping, know when to look again

**Current disposition under [D4](DIRECTIONS.md#d4--keep-godot-as-the-working-choice-and-keep-evaluating-it): retain Godot 4 and the Python host.** Confidence is higher for continuing the present work than for any particular future army size. This is a source-based engineering recommendation at [99e7a869](https://github.com/flyboy-byte/towers/tree/99e7a869). No benchmarks or engine trials were run. A documented review trigger requires attention, never an automatic migration.

## What an engine would have to improve

Towers needs a readable 3D fight, responsive human command while it unfolds, a trustworthy shared simulation, cheap repeatable experiments, open development on Linux and attainable distribution to friends. The cost of iterating with several contributors counts too. Count how long it takes to change one order, inspect the result, package it and recover an old battle. A spectacular technology demo with no command, replay or hosting path is a weak comparison.

The present boundary has real strengths and real coupling.

- [fight.gd](../fight/fight.gd) owns simulation stepping alongside scene lifecycle, controls and rendering. At lines 2028–2042 it caps the real delta used for simulation at 0.05 seconds before applying speed. At normal speed a hypothetical constant 100 ms frame advances only 50 ms per frame through this path. A choppy battle can also feel slow. That arithmetic illustrates a policy, not a measured bottleneck. Removing the cap blindly risks a backlog of simulation work.
- [lod.gd](../fight/lod.gd) deliberately separates detailed nearby posing from crowd poses. [combat.gd](../fight/combat.gd) has its own combat rules. An unconvincing spear is not evidence that the general-purpose physics engine is saturated. Check the hit rule, animation and feedback separately.
- [project.godot](../fight/project.godot) selects forward_plus on desktop and mobile rendering on mobile, with different viewport defaults. The same screenshot dimensions do not establish equal layout or GPU cost. A phone bottleneck need not govern the desktop build.
- [arena/measure.py](../arena/measure.py) already distinguishes headless and rendered modes. [arena/record.py](../arena/record.py) checks record compatibility and invokes Godot for reproduction. Python hosting is useful separation. It does not make the simulation engine-independent. A port would carry orders, timing, presentation, saves, content and replay compatibility obligations.

## What would make us reopen D4?

| Signal tied to a player need | First investigation | Reopen engine scope when |
| --- | --- | --- |
| Commands arrive visibly late in the smallest intended fight | Separate selection and camera delays from input dispatch, host wait, simulation tick and runner travel | A minimal input path still misses the agreed response budget because of a demonstrated platform or engine limitation |
| Large encounters stall at contact | Compare simulation-only time with rendered frames, formations separated versus dense, full posing versus crowd | A required battle size on supported hardware remains out of reach after a bounded local remedy, with attribution to a specific subsystem |
| Hits look wrong or depend on viewpoint | Trace one recorded strike from intent through obstruction, guard, damage and pose | Required contact behavior cannot be made reliable within the agreed budget using the existing rules or an isolated replacement |
| Replay or multiplayer diverges | Locate the first differing tick and input order, check build, seeds, clocks and hidden state | A reproducible engine-dependent difference blocks the required fairness or portability after game-state causes are isolated |
| An essential device, Linux distribution route, contributor workflow or license becomes untenable | Identify the blocking dependency, supported configurations and maintenance burden | A hard requirement cannot be met, or a repeated workaround costs more than the credible alternative |
| Future ambitions change | Establish whether four powers, thousands of soldiers or another platform are actually required | A newly adopted requirement invalidates an assumption above. Speculative scale alone is not a requirement |

These are event-driven triggers. When a relevant task hits one, keep a one-paragraph finding with the work. Name the unmet requirement, evidence, unresolved cause, next discriminating comparison and who owns the decision. If evidence is missing, mark it unresolved and name what would resolve it. Do not let “we already chose Godot” close the question.

## How to distinguish a game problem from an engine problem

When performance work is requested, agree on a representative machine, resolution, quality, desired responsiveness and actual encounter first. Include a small readable clash, the owner's ordinary battle and a stretch case. Record current build and provider mode. Compare the same orders and seed. Check outcomes before interpreting speed differences. Treat a 60 FPS frame budget of about 16.7 ms or 30 FPS at 33.3 ms as examples, never universal release conditions.

Separate approach, first contact, sustained press and aftermath. Report median and slow frames, worst visible hitch, simulated seconds per real second, time to local acknowledgement and time to battlefield effect. Keep intended runner delay separate. Headless fixed-step throughput does not predict a rendered laptop frame rate. Compare equivalent runs and use timings to form a hypothesis rather than subtracting unrelated numbers.

- If the quiet field is slow while the simulation is cheap, examine lighting, shadows, draw calls, pose updates and resolution.
- If a dense clump is slow with drawing removed, inspect repeated neighborhood searches, collision candidates, targeting and allocation. Preserve the ordering needed for reproducible outcomes.
- If a model matchup is slow but scripted seats are fine, inspect inference, wake policy and transport before the renderer.
- If feedback arrives instantly but the player cannot locate the right wing, consult [the command brief](COMMAND_FLOW.md). An engine switch cannot choose a better input design.

## Compare alternatives proportionately

| Option | What it could buy | What it costs or risks |
| --- | --- | --- |
| Keep Godot and change content, rules or layout | Short feedback loop and existing exports | Insufficient if the demonstrated limit is lower in the stack |
| Keep Godot and optimize one hot subsystem | Targeted gains while retaining scenes, cameras and tooling | A native component, if justified, adds builds, packaging and debugging across targets |
| Separate more simulation from presentation | Easier headless comparison or a second renderer if needed | State synchronization, ownership and deterministic ordering can get harder. Extra serialization is not free. |
| Evaluate another open engine or framework | May address a proven platform, rendering or workflow blocker | Rebuild or adapt editor workflow, controls, animation, exports, modding, replay and contributor knowledge. A framework may require maintaining engine features ourselves. |

Only if separately authorized, compare a candidate against the best credible incumbent approach on a narrow representative slice. Include a controllable formation, contact, visible outcome and replay or record path. Compare responsiveness, fidelity, build time, licensing, distribution, support burden and time displaced from game design. State the result that would end the investigation before starting it. Close a trial that supplies no relevant advantage. A feasibility result is a recommendation for an owner decision, never permission to port the game.

## Cheap options to preserve today

When touching a boundary anyway, keep public scenarios and order records plain, versioned and explicit about coordinate systems, clocks and units. Keep provider credentials and private memory outside portable data. Keep asset originals and provenance. Keep simulation effects independent of camera, frame quality and audio. Keep old records honestly labeled by compatible build. Document a known coupling before hiding it behind an abstraction.

Do not create a speculative universal engine API, second project, native build chain, new physics stack or rewrite backlog to satisfy this document. The valuable option is being able to isolate a problem and compare solutions later.
