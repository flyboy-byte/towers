# Ready to build

One brief for each coming step of [the plan](../PLAN.md#next-in-order), written so a person or an agent can start cold. The plan says the order and what is done; this says how. When a step is finished, delete its brief and change its line in the plan. Written 2026-12-27 from reading the code. **The designs are proposals by Claude**; the owner chose the manuscript look, the rest is theirs to change.

Every brief obeys [AGENTS.md](../AGENTS.md): looks never change who wins, the three reference battles stay the same, Look only (no colours of its own), pictures looked at before it goes in.

## A. Placing your army, and the by-hand start screen

**The player gets** one book from the first page to the last; today the two screens in the middle still have the old brown panels.

- **Start here:** the old look comes from one place. `Lobby.INK`, `GOLD`, `GOLD_BRIGHT`, `INK_MUTED` and `Camp.text`, `button`, `choice`, `dress` (`fight/camp.gd:1094` on) are used by `reins.gd`, `duel.gd`, `accord_panel.gd`, `warbar.gd`, `touch.gd` and `hud.gd` too. Make those helpers take their colours and boxes from `look.gd` first: most of the change is then done, everywhere at once.
- **Then the layout:** `camp.gd` `_build` (line 1133), `_fill_shop`, `_draw_over`; `lobby.gd` `_build_side_panel`, `_build_field_bar` and the `_style_*` functions, which should mostly disappear.
- **Placing:** the field stays the biggest thing. Shop as a narrow page on the left (picture, price, one line on what beats it), the picked company's card at the bottom, money left at the top. Put in the two things a by-hand plan lacks: **a prediction** picked from a short list (`fight/camp.gd` always says "We win."; the kinds are in `duel.gd` `_eval_prediction`) and which soldier beats which.
- **Careful:** `camp.gd` mixes look and rules in 1,700 lines. Change what is drawn, not `_hire`, `_fits`, `_take`, `_send`. Panels over the field must not swallow drags. The touch layout uses the same code.
- **Done when:** buy, place, set openings, undo, presets, READY and coming back with the last army all work by button in both layouts, and pictures at 1600x900 and 720x800 are not crowded.

## B. A lasting coat of arms

**The player gets** rivals they recognise: the same shield every time, with a short record beside it.

- **The catch:** `Look.Banner.arms(name)` makes the shield from the commander's name, and AI generals choose a new name nearly every battle (in the battles kept here: Sol 30 names, Sonnet 25). So the shield must come from **who is playing**: the room's `competitor_id` (`me`, `sol`, `sonnet`, `opus`). The computer's armies and guests keep the shield of their name.
- **Send it:** the room already knows the id; add `arms` and `record` per side to `setup()` in `arena/fightroom.py`, and let `Banner` take a key apart from the name. The same in `fight/room.gd` (name only, no record).
- **The record:** counted from the battle logs by a function beside `arena/fairness.py`: battles, won, lost, most bought soldier, words kept and broken (`result.accord`), and the last meeting of these two. Counted once at the start, not each poll. Old logs lack some fields: leave a line out rather than show a nought.
- **Where seen:** the match-up page (`front.gd`), the opening scrolls (`broadcast.gd`), the chronicle. Two lines at most: "Won 14 of 23. Loves halberds." and "You last met on the hillfort; Sol won."
- **Private:** the record stays on this computer. An AI is told only what it is told today.
- **Done when:** Sol has the same shield in three battles under three names, two Sonnets can be told apart by side colour, and a new player sees no empty boxes.

## C. Watch it again, and challenge a friend

**The player gets** a "Watch again" button, and a small file to send: "beat this".

- **Already there:** `replay.gd` feeds recorded orders at the exact step and does not care whether anything is drawn (`fight.gd:1996`), though it has only ever been used without a window. Logs carry `inputs` and `checkpoints`; `arena/record.py` turns a log into a record and checks build and rules; `arena/challenge.py` validates a challenge without running anything.
- **Watch again, first:** from the chronicle, the battle just fought: same two armies, seed, map and size, `replay` filled from `input_log` in memory, no war room orders accepted, no model called. Compare the checkpoints as it runs and say plainly if it goes another way. Then a page "Past battles" listing logs that can be replayed. **None of the 34 battles kept here can be:** they were fought before orders were recorded, or were cut short.
- **Untested risk:** talk, truces, prisoners and champions during a battle must also be in `inputs`. Only `order` and `parley` with an ending are replayed today. Find out first with one battle that has an exchange; if it differs, record what is missing before building any screen.
- **Challenge:** "Save as a challenge" on the chronicle writes the file (map, size, purse, seed, terms; no names, paths or plans); "Open a challenge" on the front page takes a file, runs it through `validate_challenge` in the room, shows what it asks, and sets up the match. A file from a friend is data from a stranger: size limit, no text shown as markup, never a path or address.
- **Done when:** a battle with orders from both sides replays to the same result on screen, and a challenge saved here opens in a fresh copy of the game.

## D. A local model as a general

**The player gets** a free rival that runs on their own machine, and small models against a big one.

- **Already there:** "An AI I connect" gives any MCP client a seat, and `arena/compat.py` checks a client offline. The grid prototype has an Ollama driver (`docs/GRID_ARENA.md`); the fight has none.
- **Build:** one small file, `arena/local_general.py`: talks to an OpenAI-style address on this machine only, sees nothing but the game's tools, and loops briefing, plan, wait, order. Small models fail on long text and strict JSON, so: a short briefing, one ready army to change instead of writing one from nothing, the room's own error sent back once, then a legal fallback.
- **Needs the owner:** no local model program is installed here, and one is a download of several GB. This laptop has 15 GB of memory and no graphics card of its own, so expect a small model and slow thinking. A second machine would be the better test.
- **Done when:** a local model finishes three battles against the computer without an illegal plan or a stall, and its orders can be followed on screen.

## E. One battle that looks and sounds great (the main work)

The order is now [the plan's five steps](../PLAN.md#next-in-order); the notes below say where and what is fragile.

**The player gets** a battle they would show a friend. The owner asked for gore and physics; only blood and death effects exist.

- **Order:** (1) the moment two lines meet: men brace, stagger, shields and spears hit, a sound that lands with it; (2) companies that move as one body, turning and closing gaps; (3) falling that depends on the blow; (4) the story camera close to the break the chronicle will name.
- **Where:** `fight/figure.gd`, `gear.gd`, `fx.gd`, `crowd.gd`, `lod.gd`, `broadcast.gd`, the camera in `camera.gd`.
- **Careful:** some of these files still throw the global dice in a fixed order ([why](ARCHITECTURE.md#things-that-break-easily)): new effects need dice of their own, or battles end differently. Measure frame time on low quality before and after, since that is what this laptop runs.
- **Done when:** the same battle filmed before and after is plainly better at a glance, the results are the same, and it is no slower.

## What only the owner can do

These decide more than any brief: one quick battle played to the end, one short war as a lord, the frame rate on their screen, and the app on a real phone.
