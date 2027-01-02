# Architecture

## The game (`fight/` + `arena/fightroom.py`)

```text
Player at this computer ─┐
Friend's browser (/seat/) ┼─► arena/fightroom.py (MCP + HTTP) ◄── AI agents (/mcp)
Called codex / claude ───┘        │
                                  ▼
                     fight/ (Godot 4, 30 steps a second)
```

| Part | Files |
| --- | --- |
| Trees, and seeing into a wood | `fight/tree.gdshaderinc` (`opened`: from above; `aside`: in the line of sight), `trees.gd`; who lies hidden: `reins.gd` `_veil` |
| Start screens, lobby, army camp | `fight/front.gd`, `lobby.gd`, `camp.gd` (the army and the mouse; `camp_screen.gd` the panels, `page.gd` their paper and small buttons, `camp_marks.gd` what is drawn on the field, `camp_sight.gd` where things lie, `camp_ready_made.gd` whole armies at a press), `plan_board.gd` (a company's opening plan), `connect.gd` (what to paste into an AI of your own; after the match is made, because a new match clears plans); `look.gd` holds the palettes, shields and page parts, `broadcast.gd` the two battle scrolls |
| Player's orders, on screen | `reins.gd` (what is picked, the mouse, giving the order; `order_panel.gd` the panel, `order_field.gd` what is drawn on the field, `captains.gd` what a company does once its order is done, `order_hand.gd` the strategy-game mouse, `order_sight.gd` what lies under the pointer, `order_words.gd` the wording), `key_list.gd`, `company_card.gd`, `order_wheel.gd`, `order_sign.gd` (the pictures), `hud.gd`, `intent.gd`, `warbar.gd`, `camera.gd`, `touch.gd`; `chronicle.gd` (the end screen: notes facts as they happen, only reads the battle, absent in `--quick`) |
| Battle | `fight.gd` (class `Fight`: setup, the step and the tables everyone reads; `fight_soldier.gd` how one man thinks, `fight_nerve.gd` companies and courage, `fight_verdict.gd` how it ends, `fight_evening.gd` the menus around a battle, `fight_campaign.gd` wars), `unit.gd` (a soldier; it stands on `unit_poses.gd`, how he holds himself), `combat.gd`, `command.gd` (orders, runners, reports), `march.gd` (how men walk where they are sent), `care.gd`, `tricks.gd`, `form.gd`, `lull.gd`, `accord.gd` |
| Ground, works, sieges, scenarios | `land.gd`, `world.gd`, `works.gd`, `works_view.gd`, `raising.gd` (works going up in the opening, looks only), `siege.gd` (also rolls mantlets on open fields), `relief.gd`, `duel.gd`, `replay.gd`, `herald.gd` (lines for a watcher; only reads the battle), `tide.gd` (the few turning points everybody is told), `aftermath.gd` (the field before the book), `meetings.gd` (what you and a rival did last time; `user://meetings.json`) |
| Host link / no-host play | `war.gd` / `local_war.gd`, `room.gd` |
| War room | `arena/fightroom.py` (extends `warroom.py`), `hired.py` (starts `codex`/`claude`), `guide.py`, `warhost.py`, `accord.py`, `series.py`, `captains.py` (hired wing captains), `seat/` |
| Wars | `arena/realm.py` (rules, no network), `bots.py`, `realmroom.py`, `fight/realm_view.gd` |
| Records | `arena/journal.py`, `records.py` (each lasting competitor's record and shield), `record.py`, `challenge.py`, `compare.py`, `fairness.py`, `measure.py`, `compat.py` |

`fight/run.sh` starts both; `fight/install.sh` installs it as `towers`. The rules of the seats exist twice, in `arena/fightroom.py` and `fight/room.gd`: change both.

## Parts of a big file

`Fight`, `Reins` and `Camp` keep the shared state. Each part is a small object holding a reference back to its owner (`game`, `reins`, `camp`), so a function is reached through the part it lives in: `game.nerve.shake(c, why)`, `reins.field`, `camp.sight`. `game` has no type in most files, so a wrong name there shows only when that line runs.

## Where to work, by topic

| Working on | Start in | Also touches |
| --- | --- | --- |
| Formations: shapes and what each does | `form.gd` | `tricks.gd` (the hedge's points), `unit_poses.gd` (how it looks), `room.gd` and `arena/fightroom.py` (names a general may use) |
| Moving: ways, pace, keeping together | `march.gd` | `fight_soldier.gd` (when a man leaves a fight), `command.gd` (`places`) |
| The computer's general: whom it helps, whom its horse goes for, when it stands | `general.gd` | `command.gd` (`report`, all it may know) |
| Orders: runners, what an order does | `command.gd` | seat rules in `room.gd` and `arena/fightroom.py` |
| Blows, guards, arrows | `combat.gd` (rules), `combat_show.gd` (their blood, sparks and sounds) | kinds of men in `unit.gd` |
| Courage, re-forming | `fight_nerve.gd` | |
| Placing | `camp.gd`, `camp_*.gd` | |
| The command screen | `reins.gd`, `order_*.gd` | |

**Ready to move, without preparing a move** (owner, 2026-12-29): keep rules apart from what draws them, so another engine would mean rewriting the drawing and translating the rules. No engine layer, no second project ([why](ENGINE_REVIEW.md#cheap-options-to-preserve-today)). When you are in a rules file anyway, prefer that it says what happened and lets the screen, sound and effects react. `form.gd`, `march.gd`, `grid.gd` and `land.gd` make no calls to screen, sound or effects; `combat.gd` announces blows by signals and only still carries the arrows as scene objects; `fight.gd` and `accord.gd` are the most mixed, and a soldier (`Unit`) is still a Godot scene object.

## Things that break easily

- **Where a man belongs in his line.** `Unit.lane` is a point, and a company's `drawn` is the heading its line was laid out on. Files, ranks and pace are measured along it, never along x and z. Whatever lays men out anew must write both. `c.face` is something else: it turns toward the fight.
- **"He now holds" is `Unit.hold_here()`,** nothing else. Written by hand it forgot the walk still running or the ground to keep, three times. A Fall back is ended by the company (`FightNerve._fall`), never by a man; anything a man asks about his whole company is asked once per look, not per man and tick (that froze the game at 60 men).
- **One fact on the screen.** Alert, card, tag and the line under the cards all go through `order_words.gd` (`_marked`, `_urgent`, `_odds`). Odds are ours first.
- **Determinism.** `luck.gd` holds the only dice a battle may use; `_tick` in `fight.gd` is the battle and `_process` only draws. New looks need dice of their own: `fx.gd` has them (five times the blood gives the same battle), `figure.gd`, `gear.gd` and `looks_engine.gd` still throw global dice in a fixed order, and a battle with other throws ends differently. `--quick` prints `CHECK` lines to compare.
- **What outlives a battle.** Every battle reloads the scene, but `static var`s stay (`Duel`, `Lobby`, `Front`, `Rivalry`, `field`). A mode that sets them must put them back at the menu: First Crossing once left its no-orders rule and its purse on the next battle (`Duel.before`).
- **What a commander may see.** `Intent._secret` hides the rival's plan, arrows and labels whenever `reins` exists. Anything new that shows a general's mind must ask it first.
- **Company numbers** are places in `Reins._group_order`, which only ever grows. Never renumber or remove from it.
- **The opening shot.** While works go up, `raising.gd` moves only the drawn picture, not `cam`: anything placed with `cam.unproject_position` must hide until it ends.
- **Drawing without a screen.** Under `xvfb-run` Godot fails here and opens on the real desktop instead. Use a headless Wayland compositor (`WLR_BACKENDS=headless sway`) with its own `XDG_RUNTIME_DIR`, one at a time: each drawn game takes nearly 1 GB.
- **No luck in blows.** `Unit.due` lets a chance build up until it comes due.
- **`Grid.about` and `Grid.just`** are only right while men make up their minds, before anyone moves.
- **Godot 4.8:** never name a static variable `changed` (from another script `Works.changed` is the script's own signal).
- **Wars** are saved only at a council, so no battle is half saved. Nothing in `realm.py` depends on whose orders arrive first. `STARTS` were chosen by playing computer lords with coin-flip battles; still rotate seats when comparing.
- **Scale.** `grid.gd` finds neighbours, `lod.gd` draws far men as one mesh. On the owner's laptop 400 men kept full pace at the automatic picture quality and not at high (2026-12-29, measured before ranks).
- **Going back to a moment** (`WhatIf.back`, `replay.up_to`) replays only what players ordered; captains and the computer's general must think live from tick 0, or they arrive without their memory (`busy`, `bound`, `ride`) and choose differently later. Do not replay their recorded orders there. *Watch again* does the opposite: everything from the record, nobody thinks.

## Older browser game (`game/` + `arena/warroom.py`)

```text
Browser / MCP clients (2 generals + up to 6 wing captains)
    -> arena/warroom.py (auth, Bearer tokens, rate limits, wing filtering, order queue)
        -> host browser running game/ (Legiomachia fork, MIT)
            -> sim/ (formations, combat, morale, ragdolls, data-driven maps)
            -> render/ (bodies, fx, gore pool) · camera/ · audio/
```

- **Host server (`arena/warroom.py`):** binds `127.0.0.1` by default (`--lan` plain HTTP on trusted networks). Serves `game/dist/`, host-only `/api/host/*`, seat-authenticated `/api/seat/*`, and Streamable HTTP `/mcp` with `briefing`, `submit_plan`, `observe`, `wait_for_news`, and `order`.
- **Generals and captains:** generals submit a JSON plan (`game/public/plans/`); captains command one wing with filtered sight (`130 m`) and lower order budgets; general orders override captains.
- **Known boundary gap:** the host browser currently steps simulation by frame time and holds full world truth. The Go core meant to fix that is parked ([GO.md](GO.md)); the Godot fight steps at a fixed rate.
- **Maps:** data-driven battlefield compiler documented in [docs/MAPS.md](MAPS.md).

## Grid-v1 reference backend (`arena/`)

```text
MCP clients -> authenticated seat gateway -> Arena state/clock -> Engine adapter
                 |                             |              |
        player capabilities               replay events    grid-v1
        bounded observations                /      \       benchmarks / Godot viewer
        order validation
```

The offline grid-v1 reference engine (`arena/engine.py`) remains maintained with deterministic JSONL replay verification, unit tests, and an optional headless Godot replay viewer. See [docs/GRID_ARENA.md](GRID_ARENA.md).

## Design constraints

- Identity comes strictly from verified request auth, never model-supplied seat/team fields.
- Never expose raw engine debug/eval interfaces, shell, or arbitrary file tools to contestants.
- Keep inference on each participant's machine or chosen provider.
- Keep 3D cosmetic effects (gore, camera cuts, sound) independent of authoritative win/loss state.
- Historical candidate comparisons from Phase 0 live in [docs/archive/STACK.md](archive/STACK.md) and [docs/archive/phase0.md](archive/phase0.md).
