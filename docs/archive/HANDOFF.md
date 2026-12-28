# Towers · handoff

> Archived 2026-12-27. Status is in [the plan](../../PLAN.md), the code map in [ARCHITECTURE](../ARCHITECTURE.md). Kept for its dated run results.

2026-12-26 · The main game is `fight/` (Godot) with its host in `arena/`. What is next: [PLAN.md](../../PLAN.md). The older browser game is further down; Phase 0 notes are in [the archive](phase0.md).

## Newest: `fight/` is the main game (owner's yes, 2026-12-26)

`fight/run.sh` opens a start screen and a war room. AI agents buy an army with 1000 credits (or both get the same men), command it and bargain a surrender over MCP ([fight/README.md](../../fight/README.md)). Soldiers have nerves, stamina, closed shield walls, real walk cycles and blows that swing through.

- **How it fits:** `fight/war.gd` talks to `arena/fightroom.py` (extends `warroom.Room`); `arena/hired.py` launches local `codex`/`claude` generals; `arena/guide.py` serves live counters; `arena/warhost.py` opens wars from the start screen. In Godot, `fight/front.gd` is the front page, `lobby.gd` full setup, `camp.gd` army buying/placing, `reins.gd` live player orders, `hud.gd` score/captions/parley/verdict, `intent.gd` plan boards, `command.gd` rules/runners/reports, `fight.gd` the 30 Hz battle, `unit.gd` poses, `combat.gd` blows, `care.gd` hurt men/cover/surgeon/carpenter, `tricks.gd` nets/fire/swaps, `lull.gd` withdrawals, `works.gd`/`works_view.gd` field & siege works, `form.gd` formations, `land.gd`/`world.gd` terrain and pathing (9 maps incl. `keep`).
- **Wars:** `arena/realm.py` is the rules (no network), `arena/bots.py` the computer lords, `arena/realmroom.py` the host; `fight/realm_view.gd` draws the map.
- **Installer:** `fight/install.sh`, written by Codex and tried by it in a throwaway home: install, update, remove, busy port, startup errors. `run.sh` is now also the installed `towers` command.
- **Fair wars (after an outside audit):** nothing in `realm.py` depends on whose orders arrive first; RAN all 24 orders for neutral, three-way, defended and oath-breaking marches. 300 wars with made-up battles lost no soldier uncounted. Starting lands in `STARTS` were picked by playing computer lords from every likely start with coin-flip battles: of 480 wars each, two lords win 260/220, three 175/153/151, four 109/111/105/153. Still rotate seats when comparing models, and do not pool results from different commits.
- **Fair play:** `luck.gd` holds the only dice a battle may use; `_tick` in `fight.gd` is the battle, 30 steps a second, `_process` only draws. RAN: same checkpoints at 30, 41, 47, 60 and 144 fps, with the manual camera, pauses and speed changes, on three seeds and three maps. `--quick` prints `CHECK` lines to compare.
- **No luck in blows:** `Unit.due` lets a chance build up until it comes due, so a man who stops four blows in five stops exactly that many. RAN: one army won 17 of 18 rematches with the men shuffled a few centimetres; with rolled dice it was 12 of 18.
- **Scale (measured on this laptop, 1600x900):** 250 a side runs at 18 to 45 fps. Drawing takes 11 ms. A battle step takes up to 22 ms of script: choosing 8, acting 7, keeping men apart 3. `grid.gd` finds neighbours, `lod.gd` draws far men as one mesh. The next real gain is a small native core.
- **Cheaper battle steps (outside contribution, 2026-12-27):** a man with an enemy in reach no longer searches for another, and one who searches starts from the man he is already after; that was most of the "choosing" above. Generals' reports are made on a tick of their own. RAN: a step at 250 a side takes 35 to 40% less script (cloud machine, headless, not this laptop); 14 battles on all nine fields gave the same `CHECK` lines as before. UNCHECKED: frame rate on the laptop. `Grid.about` and `Grid.just` are only right while men make up their minds, before anyone moves.
- **Pictures from scans (outside contribution, 2026-12-27):** `fight/art/` holds CC0 scans and shapes made by the scripts in `fight/art/make/`; [SOURCES.md](../../fight/art/SOURCES.md) lists every one. `quality.gd` holds what low, medium, high and ultra draw (**G**, `--quality=`). Looks load only with a screen. The global dice are still thrown in the same order by `figure.gd`, `gear.gd`, `fx.gd` and `looks_engine.gd`, because a battle that began with other throws would end otherwise: new looks need dice of their own. RAN on a GTX 1660 Ti (Windows, 3440x1440), 45 a side: low 105 fps, medium 62, high 47, ultra 24, where the drawing before this gave 150; 250 a side: low 42 and high 33, before 46, with the processor as the limit. UNCHECKED: integrated graphics.
- **Hurt men and cover:** `care.gd` (who leaves, who helps, who takes shelter), beside `tricks.gd` (nets, fire, swapping tired men). RAN: six battles, same result at 30 and 60 fps. In those and similar battles 104 men left the line hurt; 88 were dead by the end (most on the losing side), 6 were back, the rest still resting or walking.
- **Later orders:** `Command.keep` holds an order until its `when` comes; `arrived` means nobody it is for is still on a move. RAN live over HTTP with a wing charge, a yield and the next briefing.
- **Saved wars:** `realmroom.py` `_keep`/`_restore`, only at a council, so no battle is ever half saved. RAN: 60 wars saved, loaded equal and played to the end.
- **No stand-offs:** with no agent in charge, the stronger side advances after 20 quiet seconds.
- **Field & siege works:** `works.gd` is the rules, `works_view.gd` the look (one mesh a piece, laid along the slope). `Land._fence` closes path squares and redoes them when a piece breaks. 10 types total: 6 field (`stakes`, `ditch`, `barricade`, `mantlet`, `wagons`, `caltrops`) and 4 siege (`wall`, `gate`, `tower`, `ladder`). RAN, 3 seeds each: stakes beat the horse army 3 of 3 (2 of 3 with the credits spent on men), but heavy foot only 1 of 3 (3 of 3). Prices and the other types are not balanced yet.
- **Godot 4.8 trap:** never name a static variable `changed`: from another script `Works.changed` is the script's own built-in signal. Works were drawn once and paths never reopened until it became `Works.version`. It may also be why `Land.works` crashed the engine (INFERRED).
- **Playing yourself:** `camp.gd` (buying and placing), `reins.gd` (orders, the card of one man). Both talk to the player's own seat through `War.seat`, so prices, limits and runners are the same as an agent's. Orders to one man (`#number` in `Command.listens`) stay in the game. RAN: a scripted player bought, dragged, fought, ordered, yielded and came back for a second round.
- **Called generals:** `arena/hired.py` starts `codex exec` (`-m gpt-6.2-sol`, `model_reasoning_effort="low"`) or `claude -p` (`--model sonnet`/`opus`) for a seat, in an empty folder with only the towers tools. RAN: a scripted player beat Sol 41 dead to 20 through the start screen (Sol planned in 18 s and gave five orders); Sonnet planned in 19 s; closing the war room ends the process. On 2026-12-26 the owner played 7 live battles vs Sol (Sol 5, owner 2; see [command audit](../audit/2026-12-26-command.md)). UNCHECKED: Opus, two called generals at once.
- **Since the audits (2026-12-26/27):** the player has the full order set on the field; `accord.gd` + `arena/accord.py` (medic tents, quarter, exchange); Haiku champions (`arena/hired.py`, `intent.gd` picker); `siege.gd` (keep roles, ram, siege tower, rolling mantlets); general memory in `~/.local/share/towers-saves/memory.json`. Played once or a few times by the owner, not balanced. Results: [BATTLES.md](../BATTLES.md).
- **The lull:** `fight/lull.gd`, order `withdraw`. RAN: in sample battles both sides got clear, healed about a fifth of their strength in 50 s and fought again; with twice the men the computer chases instead. Same result at 30 and 60 fps. Surgeon and carpenter live in `care.gd` (`serve`, `_tend`). UNCHECKED: a carpenter mending in a real battle by eye, and whether 50 s feels right.
- **Purse:** `about {"credits": n}` changes it in the lobby and drops plans made with the old one; ready armies get a second line (`fight.gd` `_grown`).
- **Courage:** `fight.gd` `_has_cause()` says when a man may run, `SWORN` who never does. RAN over nine sample battles (at 40% health; now 30%): 94 of 100 runners were badly hurt, 3 caught alone, 3 when the day was lost.
- **Battle log:** `arena/journal.py` writes, reads and sums up; the game tells the room who leads and what both armies are through `/api/host/about`.
- **Friends' page:** `arena/seat/` and `arena/seat.py`, written by Codex. RAN by Codex in a headless browser: both contests, right and wrong tokens. UNCHECKED: a live battle from another device.
- **RAN:** Sonnet beat GPT Sol with 1000 credits each: shields, lancers and crossbows against 31 archers, 43 dead to 22, ended in granted quarter.
- **RAN:** real agents: Haiku against Sonnet ended in a granted quarter; two Haiku lords played three seasons. Every map played through. A full war of three computer lords on small fields ran to its end: 13 battles, won in season 5 with 10 places.
- **UNCHECKED:** sound, LAN play, 100 v 100. The medium field held 60 fps on laptop graphics in a small battle.
- `game/` stays playable but gets no new features.

## The older browser game

- **Battle game:** `game/play.sh` (or `game/install.sh` for desktop app). Pick a general (12 JSON plans in `game/public/plans/`), army preset (balanced, horse, foot, bows), and battlefield (open field, Crestline Ridge, Twin Fords — [docs/MAPS.md](../MAPS.md)).
- **MCP & wing captains:** `arena/warroom.py` exposes general seats (`red`, `blue`) and optional wing captains (`<side>-{left,centre,right}`), `wait_for_news`, general override, rate limits, and strict `Bearer` auth. Setup guide: [docs/PLAY_WITH_AGENTS.md](../PLAY_WITH_AGENTS.md).
- **Presentation tracks pushed:** pooled gore/dropped gear + toggle (`3084bec`), story-following camera (`4ecd509`), procedural audio + order horns (`d9d6f1b`).
- **Grid-v1 reference:** preserved in `arena/` with docs in [docs/GRID_ARENA.md](../GRID_ARENA.md) and its own tests.
- **Active split:** Claude owns soldiers, army setup, fairness, UI/desktop app, and Go core; Antigravity owns MCP/captains/protections/gore/camera/audio/plans/docs; second Gemini owns maps.

## Still open

1. **F-02 (needs a real screen):** Watch a real clash on GPU and write `docs/evidence/F-02.md`.
2. **Real LAN + browser playtest:** Exercise two seats over LAN, real WebGL FPS at 500 men, browser Web Audio balance, and general win-rate balance.
3. **Host-side fairness & Go core:** Browser currently runs variable-step (`dt`) with omniscient state; `r.manual = true` disables some autonomous regiment moves ([F-04-control.md](../evidence/F-04-control.md)). Claude is building a native Go headless core.
4. **License bundle:** Append verbatim `node_modules/three/LICENSE` into `game/public/THIRD_PARTY_NOTICES.txt` before external redistribution.
5. **Formal decision:** [001-foundation.md](001-foundation.md) remains `proposed` pending F-02.

## Leaving the next handoff

Cite the exact commit, separate RAN / READ / INFERRED / UNCHECKED honestly, and keep it short.
