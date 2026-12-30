# Order & Control Parity Audit (AI vs Person, `fightroom.py` vs `room.gd`)

Read-only audit. Owner rule: in a person-vs-AI match, the AI must not have controls the person cannot find.

**Read this as it was that afternoon.** Since then the gap between orders is 0.5 s and the most is 120 (item 12), and line numbers have moved. What is still open stands in [the plan](../../PLAN.md).

## 1. Real differences (exact evidence)

1. **AI MCP `order` tool omits `turn`, `width`, `via`, `then` (and hides `join` from its description)** — `arena/fightroom.py:1006` accepts them in `_rule()`, and `POST /api/seat/order` forwards raw JSON (`arena/seat.py:34`), but the MCP `order` signature in `arena/warroom.py:801-805` drops them (`submit_plan` passes `plan: dict` so it keeps all 4):
   - AI (`arena/warroom.py:801-802`): `async def order(who: list[str] | str, do: str, say: str, target: str | None = None, side: float | None = None, ahead: float | None = None, form: str | None = None, why: str | None = None, wing: str | None = None, when: dict | None = None, thought: str | None = None) -> dict:`
   - Person (`fight/order_sight.gd:116`, `fight/order_sight.gd:97`, `fight/reins.gd:208`): `"do": "move", "turn": roundi(turn), "width": ...`; `rough.via = turns.map(...)`; `"then": "charge"`.
2. **Person can see unhidden enemies beyond 50 m in 3D and click them** — `fight/command.gd:533-534` limits AI reports (and `_refresh_targets` / `_tell_field`) to 50 m (12 m hidden), while `fight/reins.gd:786-790` only hides units with `u.hidden` true:
   - AI (`fight/command.gd:534`): `var far := 12.0 if foe.hidden else 50.0`
   - Person (`fight/reins.gd:790`): `u.visible = not on or not u.hidden or not u.alive() or game.command._seen(team, u)`
3. **Person has no wing selector for `who` (`left`/`centre`/`right`)** — `arena/fightroom.py:996` allows `"left"`, `"centre"`, `"right"` in `who`. Checked `fight/reins.gd`, `fight/order_panel.gd`, `fight/order_wheel.gd`, `fight/camp.gd`, `fight/plan_board.gd`: only company cards, `all` (`_pick_everyone`), and soldier-type chips (`order_panel.gd:34`, shown only when >1 company shares a type). `_wing_pick` (`order_panel.gd:254-263`) sets only the enemy target wing of `charge`.
4. **Person has fixed `when` presets and only 1 condition in battle** — AI passes arbitrary floats (0-3600) and combines multiple keys in one `when` dict (`arena/warroom.py:137-148`). Person in battle picks 1 preset from `WHEN_OPTS` (`fight/reins.gd:36-51`: `arrived`, `way_open`, `enemy_within` 12/20/35, `enemy_wavering`, `rel_time` 10/20/30/45, `losses` 0.2/0.35/0.5). Pre-battle `plan_board.gd:7-10,118` allows up to 3 presets (adds `time` 60/90), no custom numbers.
5. **Pre-battle `plan_board.gd` has no `via`, no custom `side`/`ahead` typing, and fixed `width` buckets** — `via` is absent in `fight/camp.gd`, `fight/camp_sight.gd`, `fight/plan_board.gd`; `width` is `[0, 6, 10, 15, 20, 30, 45, 60]` (`fight/plan_board.gd:174`); `turn` steps by 15° (`fight/plan_board.gd:169`).
6. **In battle, person cannot combine `via` with `turn`/`width`/`form` in one move** — `fight/order_sight.gd:88-105` returns early with `via` (no `turn`/`width`/`form`) when dragging from own men; `106-119` sets `turn`/`width`/`form` (no `via`) when dragging open ground. AI via `submit_plan` or `/api/seat/order` can combine all of them (`arena/fightroom.py:1003-1028`).
7. **Pre-battle AI-only plan fields: `predict`, `reserve`, `tent`, `goals`, custom `says`/`expects`** — checked `fight/camp.gd:677`:
   - `var plan := {"general": general, "says": "I placed every man myself.", "expects": "We win.", "army": plan_units, "works": works, "rules": good}`
   - Missing from `camp.gd`: `predict` (`arena/fightroom.py:1069`), `reserve` (`arena/fightroom.py:1088`), `tent` (`arena/fightroom.py:1069`; person places a tent via `fight/accord_panel.gd:118,159` directly on `game.accord.mine`, not in `plan`), `goals` (`arena/fightroom.py:1069,1107`).
8. **AI-only narrative fields: `say`, `why`, `thought`, `battle_summary`** — checked `fight/reins.gd`, `fight/order_panel.gd`, `fight/order_wheel.gd`, `fight/camp.gd`, `fight/plan_board.gd`: none exist for a person (`arena/fightroom.py:1029,1249-1251,1332,1356`).
9. **Person cannot write custom herald/accord offer messages or accept only a subset of accord `terms`** — AI passes `message` (1-160 chars) and optional `terms=[...]` on `accept_terms`/`break_terms` (`arena/accord.py:141-158`, `arena/fightroom.py:1249`). Person uses fixed messages (`fight/order_panel.gd:5-12`, `fight/accord_panel.gd:6`, `fight/accord.gd:449`) and `accept_terms` sends `[]` (`fight/accord_panel.gd:99`, accepts all). Only `talk` lets a person type text (`fight/reins.gd:364-371`).
10. **Person can stage up to 4 orders while paused or on cooldown; AI is refused** — `fight/reins.gd:774` queues up to 4 (`if kept.size() >= 4:`) and `838` holds until `not paused and bt >= _free_at`. `arena/warroom.py:645-646` refuses orders while paused (`if self.paused: raise ValueError(...)`).
11. **`guide.py` falsely claims humans can order one man instantly** — `arena/guide.py:152`: `"A human can order ONE man instantly (no 2 s company gap, 1.5 s per-man cooldown), while companies wait on the same 2 s runner gap as you."` Bio card in `fight/order_panel.gd:563` is explicitly read-only: `# Read-only soldier bio card (orders always go to his company via the AI road)`.
12. **Same-road timing/limits nuance**: Both sides go through `war.seat(team, "order", ...)` (`fight/reins.gd:841`), `ORDER_GAP = 2.0`, `ORDER_MAX = 60` (`arena/warroom.py:30`, `fight/room.gd:15-16`, `fight/reins.gd:52-53`), `PARLEY_GAP = 5.0`, `PARLEY_MAX = 15`, `OFFER_LIFE = 25.0` (`arena/fightroom.py:190`, `fight/room.gd:31-33`), host report every 15 ticks / 0.5 battle-s (`fight/fight.gd:63,761`), runner ride `clampf(0.7 + dist * 0.06, 0.7, 2.5)` s × `0.55` with drummer within 14 m (`fight/command.gd:73-90`). HTTP/MCP enforces `SEAT_RATE_LIMIT = 120`/min (`arena/warroom.py:34`); local `Room` has no rate limiter.

## 2. Order & field comparison table

| order / field | AI how (`file:line`) | person how (`file:line`) | verdict |
| --- | --- | --- | --- |
| `advance` | `arena/fightroom.py:173` | `fight/order_panel.gd:204`, `fight/order_wheel.gd` (`reins.gd:413,430,440`) | same |
| `hold` | `arena/fightroom.py:174` | `fight/order_panel.gd:193`, `reins.gd:429,441` | same |
| `charge` (+ `target`, `wing`) | `arena/fightroom.py:175,1038-1040` | `fight/order_panel.gd:192,245-263`, `reins.gd:410,479,1117` | same |
| `fall_back` | `arena/fightroom.py:176` | `fight/order_panel.gd:195`, `reins.gd:417,432,441` | same |
| `move` (`side`, `ahead`) | `arena/fightroom.py:177,1010-1015` | `fight/reins.gd:1120`, `fight/order_sight.gd:94,116` | same |
| `move` `turn` / `width` | `submit_plan` / `/api/seat/order` (`fightroom.py:1016-1019`); **omitted in MCP `order`** (`warroom.py:801-802`) | drag open ground (`order_sight.gd:116`); `plan_board.gd:169,174` (15° / fixed widths) | differs |
| `move` `via` (<=4 waypoints) | `submit_plan` / `/api/seat/order` (`fightroom.py:1020-1024`); **omitted in MCP `order`** (`warroom.py:801-802`) | drag from own men (`order_sight.gd:97`); **none in `plan_board.gd`** | differs |
| `move` `then: "charge"` | `submit_plan` / `/api/seat/order` (`fightroom.py:1025-1026`); **omitted in MCP `order`** (`warroom.py:801-802`) | `reins.gd:208,476,892`, `plan_board.gd:162` | differs |
| `guard` (`target`) | `arena/fightroom.py:178,1034-1036` | `fight/order_panel.gd:234`, `reins.gd:422,484` | same |
| `feign` | `arena/fightroom.py:179` | `fight/order_panel.gd:233`, `reins.gd:416,431` | same |
| `skirmish` | `arena/fightroom.py:180` | `fight/order_panel.gd:232`, `reins.gd:415,434` | same |
| `rally` | `arena/fightroom.py:181` | `fight/order_panel.gd:103`, `reins.gd:430` | same |
| `join` (`target`) | `arena/fightroom.py:182,1034-1036` (omitted in MCP doc `warroom.py:800`) | `fight/order_panel.gd:196`, `reins.gd:704-715`, `plan_board.gd:249` | same |
| `relieve` (`target`) | `arena/fightroom.py:183,1034-1036` | `fight/order_panel.gd:235`, `reins.gd:423,484` | same |
| `withdraw` (`who: ["all"]`) | `arena/fightroom.py:184,1032-1033` | `fight/order_panel.gd:236`, `reins.gd:431` | same |
| `form` (9 shapes) | `arena/fightroom.py:160-170,1027` | `fight/order_panel.gd:212-233`, `camp_screen.gd:21,440` | same |
| `who`: `all` / group / type | `arena/fightroom.py:996` | `fight/order_panel.gd:182,484`, `reins.gd:212-227,325` (type row hidden unless >1 group) | same |
| `who`: wing (`left`/`centre`/`right`) | `arena/fightroom.py:996` | not found in `reins.gd`, `order_panel.gd`, `order_wheel.gd`, `camp.gd`, `plan_board.gd` | AI only |
| `when` | arbitrary 0-3600, multi-key (`warroom.py:137-148`) | 1 preset in battle (`reins.gd:36-51`); <=3 presets in plan (`plan_board.gd:7-10,118`) | differs |
| `say` / `why` / `thought` | `arena/fightroom.py:1029,1249-1251,1332` | not found in `reins.gd`, `order_panel.gd`, `order_wheel.gd`, `camp.gd`, `plan_board.gd` | AI only |
| `parley`: `talk` | `arena/fightroom.py:188,1249` (1-160 chars) | `fight/reins.gd:361-371` (1-160 chars) | same |
| `parley`: 6 herald kinds | `arena/fightroom.py:188,1249` (custom msg) | `fight/order_panel.gd:5-12` (fixed msg) | differs |
| `accord`: `offer/accept/refuse/break_terms` | `arena/accord.py:141-158` (custom msg + `terms` subset) | `fight/accord_panel.gd:6,99-125` (fixed msg; `accept_terms` sends `[]`) | differs |
| `accord`: `accept/refuse_exchange` | `arena/accord.py:114-126` (custom msg) | `fight/accord.gd:436-451`, `hud.gd:374` (fixed msg) | differs |
| `submit_plan` `predict` / `reserve` / `goals` / `tent` | `arena/fightroom.py:1069,1088,1107` | not in `camp.gd:677`; tent placed via `accord_panel.gd:118,159` | AI only |
| `submit_plan` `army` (`turn`, `gap`, `count`, `x`, `z`) | `arena/fightroom.py:351-383` | `fight/camp.gd:271,677,763,1017`, `camp_sight.gd:176` | same |
| `submit_plan` `works` (`type`, `x`, `z`, `length`, `turn`) | `arena/fightroom.py:305-322` | `fight/camp.gd:284,488,1030-1048` | same |
| `battle_summary` | `arena/fightroom.py:1356` (winner) | not found in `fight/` UI files audited | AI only |

## 3. `fightroom.py` vs `room.gd` disagreements

1. **Paused orders**: `arena/warroom.py:645-646` (inherited by `FightRoom`) refuses orders when `self.paused` (`"battle is paused; orders wait until play resumes"`). `fight/room.gd:536-560` has no `paused` field or check and `room.gd:219-233` ignores `speed`.
2. **`reserve` in army entries**: `arena/fightroom.py:1088` sets `allow_reserve=(self.relief_role(side) == "defend")`. `fight/room.gd:404` rejects `"reserve"` (no `relief_role()` / `RELIEF_RULES`).
3. **`same` army & `SAME_WORKS`**: `arena/fightroom.py:159,954,1125,1146` supports `same=True` and `SAME_WORKS = 80`. `fight/room.gd:10` omits both.
4. **`goals` in `submit_plan`**: `arena/fightroom.py:1069,1107` allows `"goals"` when `captains_on()`. `fight/room.gd:300` rejects `"goals"`.
5. **`thought` handling**: `arena/fightroom.py:1249-1251,1332` stores `thought` (220 chars) on `order`/`parley`. `fight/room.gd:549` erases `thought` on `order` and `room.gd:590` lacks `thought` on `parley`.
6. **Whole-number floats**: `fight/room.gd:432` accepts `10.0` for `army.count` and `room.gd:677` for `predict.at_least`. `arena/fightroom.py:383` and `235` require Python `int` (reject `10.0`).
7. **Keep `credits_left` & `build_credits_left`**: `arena/fightroom.py:1119-1120` excludes keep work cost from `credits_left` and returns `build_credits_left`. `fight/room.gd:361` returns `"credits_left": purse(side) - spent - cost` (subtracts `spent` despite line `320` not charging it) and omits `build_credits_left`.
8. **`briefing` / `observe` fields**: `fight/room.gd:236-243` omits `how`, `siege`, `relief`, `example_shape_only`, `captain_rules`, `timeout_policy`, `flow`, `guide`, `past_battles`, `your_enemy_before`, `series`, `public_recap` and leaves `do` unsorted (`ORDERS.keys()` vs `sorted(ORDERS)` at `fightroom.py:1179`). `room.gd:563-579` omits `seq`, `paused`, `speed`, `pacing_policy`, `on_timeout`, `result`, `you_won`, `write_summary`.
9. **Silent truncation in `command.gd` / `fight.gd`**: Both rooms accept `say` <=240 and `why`/`expects` <=280 (`fightroom.py:198`, `room.gd:35-36,479`), but `fight/command.gd:59` trims `say`/`why` to `.left(160)` and `fight/fight.gd:554` trims `expects` to `.left(160)`.
10. **Minor validation text**: `fight/room.gd:526` omits `join` in its error string (though `522` allows it); `fightroom.py:1038` does the same. Both rooms allow `when.losses` up to `3600` (`warroom.py:147`, `room.gd:490`) though `HOW` says `0 to 1` (`fightroom.py:268`).

## 4. Unsure / not verified

- Did not inspect `arena/seat/seat.js` (browser seat UI for remote human players) or `arena/captains.py` (wing captains); scope was the Godot files named in the brief.
- Did not check whether `fight/camp.gd` `send()` runs through `room.gd` on desktop or only on phone; `LocalWar` (`fight/local_war.gd`) is described as phone-only.
- Did not check if a remote human can use `accord` `offer_terms` or `tent` inside `arena/seat/`.
- Did not run the game, any AI model, or any test.
