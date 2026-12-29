# Towers Research Summary

> Written by a Gemini research agent, 2026-12-28, against commit feeda3b. Advice, not decisions. The claims about our code in 1 and 6 were checked and are fixed; the rest of the code claims and the web sources were not checked again. Numbered bonuses in 3 go against [bodies, not bonuses](../DIRECTIONS.md). In 4 we chose the other way: drag moves the view on both screens, because the owner lost the way to move around.

Top 10 findings most useful to Towers **tonight**, in plain words and ordered by value.
Tags: `OFFICIAL`, `DEVELOPER`, `PLAYER REPORT`, `INFERRED`.
Every Towers code claim was verified directly in `fight/`.

---

## 1. Fix why spears look like clubs (give `spearman` his real reach, shaft slide, and two-handed brace)
- **What the best game does:** *Total War: Shogun 2* and *Manor Lords* keep spears clearly projecting forward at chest/shoulder height, with a visible lunge and bracing stance so spearmen never read like short-arm clubs.
  - [Total War: Shogun 2 — Yari Ashigaru wiki](https://totalwar.fandom.com/wiki/Yari_Ashigaru_(Total_War:_Shogun_2)) (`PLAYER REPORT`)
  - [Manor Lords stances discussion (Steam)](https://steamcommunity.com/app/1363080/discussions/0/4337608646498221260/) (`PLAYER REPORT`)
- **What Towers does now:** `fight/unit.gd:25` sets `"spearman": {..., "like": "shield", "reach": 2.3}`. Because `like == "shield"`, `_aim()` (`unit.gd:1230`) uses a **0.75 m** sword tip instead of 2.3 m, `_aim()` (`unit.gd:1236`) skips shaft-slide `EXT`, and `_hold_shaft()` (`unit.gd:1938`) never runs. `MOVES.thrust` (`unit.gd:60-63`) never keys `EXT` either, while `CHOKE` (`unit.gd:102`) permanently pulls the spear back `-0.62`.
- **Smallest change:** In `fight/unit.gd`: look up `tip` by `kind` first (e.g. `"spearman": 2.2` or `k.reach`) in `_aim()`, key `EXT` in `MOVES.thrust` (windup `-0.35`, hit `+0.25`), and let `SPEARS` slide their shaft forward in `_aim()` when `tip > 1.3`.

## 2. Stop auto-flipping formations and save `turn` in Camp
- **What the best game does:** *Total War*, *Myth: The Fallen Lords*, *Ultimate General: Civil War*, and *Line War* let you drag a line at **any** angle — the drag direction itself picks which side faces forward (right-hand rule / left-to-right vs right-to-left), with a live arrow showing facing and no automatic flip toward the enemy.
  - [Ultimate General: Civil War Guide v1.25](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/502520/manuals/UGCW_Guide_v1.25.pdf?t=1714903654) (`OFFICIAL`)
  - [Myth: The Fallen Lords Controls](http://myth.bungie.org/misc/legacy/strategy/controls.shtml) (`OFFICIAL`)
  - [Line War official site](https://www.linewar.com/Home/Game) (`DEVELOPER`)
- **What Towers does now:** `fight/camp.gd:839-878` (`_line_preview()`) only stores `{idx, x, z, gap}` — it drops angle completely (only `works` have `turn` with `Q`/`E`, `camp.gd:1071`). In live play, `fight/reins.gd:1475-1476` forces facing toward the enemy midpoint (`if front.dot(to_foe) < 0.0: front = -front`), so you can never angle a line obliquely or guard a flank away from the main enemy.
- **Smallest change:** Add `turn` to Camp unit entries and compute it from the right-drag stroke in `_line_preview()`; in `reins.gd:_line_order_preview()`, remove the `to_foe` flip and pick facing by drag direction (`run.normalized().rotated(Vector3.UP, PI / 2)` — left-to-right faces away/forward, right-to-left flips).

## 3. Make spears strong in front and weak at the side (and auto-brace vs horses)
- **What the best game does:**
  - *Total War: Warhammer III* (Update 1.1.0) requires units to be **braced** for *Charge Reflection* (doubles mass/damage against charging cavalry) and applies roughly **-30%** Melee Defence on flank and **-60%** on rear (community-documented engine rule).
  - *Age of Empires IV* (Update 8324 & 17718) lets spearmen **auto-brace** on Attack-Move as well as stationary, interrupting and stunning charging cavalry.
  - *Field of Glory II: Medieval* gives a **+200 POA** net advantage and automatic cohesion drop on flank/rear charges against engaged units.
  - [Total War: Warhammer III Update 1.1.0](https://www.totalwar.com/node/1522) (`OFFICIAL`)
  - [AoE IV Winter 2021 Update 8324 mirror](https://www.aoe4.club/en/patchs/age-of-empires-iv-winter2021-update) (`OFFICIAL` patch text on mirror; official `ageofempires.com` redirect failed to resolve)
  - [Field of Glory II: Medieval Manual PDF](https://ftp.matrixgames.com/pub/FieldofGloryIIMedieval/FOG%20Medieval%20Manual%20Printer-Friendly.pdf) (`OFFICIAL`)
- **What Towers does now:** `fight/combat.gd:199-203` gives `spearman` the horse-stopping thrust (`200.0` dmg) **only** if `_in_wall(v)` or `tricks.hedge(v)` is true — and `_in_wall()` (`combat.gd:143`) rejects `spearman` outside `Form.TIGHT` (`wall`, `ring`, `roof`, `hedge`). Also only `pike` gets a close-range penalty (`combat.gd:132-133`: `< 1.5 m`, `×1.45` cooldown); `spearman` has none. Flanking already deals `×1.5` damage (`combat.gd:44`) and breaks steady bracing (`combat.gd:198`).
- **Smallest change:** Let stationary `spearman` facing a charging horse auto-brace (`steady and (v.like == "pike" or v.kind == "spearman")`), give `spearman` a mild close-range crush (`< 1.0 m`, `×1.25` cooldown), and show a small ground chevron or lowered-point highlight when braced.

## 4. Match mouse controls between Camp and Battle (and stop hiding box-select behind Shift)
- **What the best game does:** *Total War*, *Manor Lords*, and *Company of Heroes* keep one muscle memory: **Left-drag always box-selects**, **Middle-drag or `WASD` pans**, and **Right-drag always moves + sets width & facing**.
  - [Medieval II: Total War manual (Feral Interactive)](https://www.feralinteractive.com/en/manual/medieval2/latest/steam/) (`OFFICIAL`)
- **What Towers does now:** `camp.gd:945` makes **Left-drag box-select** (with `Alt+drag` to orbit), while `reins.gd:1595` makes **Left-drag pan the camera** and hides box-select behind **`Shift+Left-drag`**. Switching from setup to battle flips the meaning of the same gesture.
- **Smallest change:** In `reins.gd:1595`, make plain Left-drag box-select (or add one toggle), keep `Alt`/Middle-drag/`WASD` to pan/orbit, and allow Right-drag to stay a move/line tool.

## 5. Trim live commands to 3–4 visible verbs + clear Pause/Queued feedback
- **What the best game does:** *Bad North* and *Manor Lords* keep the main bar tiny (Move, Attack, Hold/Stand Ground, Rally/Push), while *Company of Heroes 3*'s Tactical Pause lets beginners freeze time, queue orders, and breathe without losing tactical depth.
  - [Bad North team page](https://www.badnorth.com/team) (`DEVELOPER`)
  - [CoH3 Tactical Pause guide (IGN)](https://www.ign.com/articles/company-of-heroes-3-how-to-master-tactical-pause-ign-first) (`PLAYER REPORT` / press guide)
  - [Manor Lords stances](https://steamcommunity.com/app/1363080/discussions/0/4337608646498221260/) (`PLAYER REPORT`)
- **What Towers does now:** `reins.gd` already hides advanced options behind `More` and has `Space` Pause (`SPEEDS`), a runner progress bar, and queued/riding lines — good! What overwhelms beginners is the row of **Shape** buttons + **Go round left/right** + **Hold** + **Fall back** + **Move** + **Attack** + **Rally** all visible at once while an 8-second `ORDER_GAP` ticks away.
- **Smallest change:** Keep 4 top-level verbs (`Move`, `Attack`, `Hold`, `Rally!`), put `Fall back` and `Go round` next to shapes inside a compact popover or `More`, and prompt players to hit `Space` on first battle if they hesitate.

## 6. Preserve drag-width when ordering multiple companies
- **What the best game does:** *Total War* and *Ultimate General: Civil War* let you drag one wide line across **multiple selected units** and distribute them evenly along that line with the exact facing you drew.
  - [Ultimate General: Civil War Guide v1.25](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/502520/manuals/UGCW_Guide_v1.25.pdf?t=1714903654) (`OFFICIAL`)
- **What Towers does now:** `fight/command.gd:270` passes `o.width if told.size() == 1 else 0.0` to `Form.assign()`, so dragging a line with 2+ companies selected ignores the drawn length and only rotates their old layout.
- **Smallest change:** When `told.size() > 1`, either share `o.width` proportionally across the companies along `along`, or explicitly draw the locked-group outline (like *Total War*'s `Alt+drag`) so the preview matches what happens.

## 7. Keep free attacks + short reactions — do NOT add pure matched-pair duels
- **What the best game does:** Creative Assembly moved from heavy matched combat (*Shogun 2*, *Rome II* launch) to mostly **asynchronous free attacks + rare hero/monster sync kills** (*Warhammer*) because locked pairs break line cohesion and stall flanking units.
  - [Total War Center matched combat analysis](https://www.twcenter.net/threads/combat-synced-or-matched.741661/) (`PLAYER REPORT`)
  - [Julian McKinlay Rome II retrospective](https://medium.com/@julianmckinlay/total-war-rome-ii-and-creative-assembly-my-statement-ten-years-on-d964f65b0a8f) (`DEVELOPER`)
- **What Towers does now:** `combat.gd` + `unit.gd` already use free, asynchronous blows with aimed contact (`_seek()` + `_strike_home()`), active shield guards (`_guard_pose()`), and spring-damped recoils — that is already the right architecture for 40–400 men!
- **Smallest change:** Keep free attacks. Spend animation time fixing spear silhouette/thrust (Finding #1), front-rank shield-push variety, and louder impact/deflection timing instead of building matched 1v1 duels.

## 8. Use inside-out slot assignment and wheeling instead of snapping across the line
- **What the best game does:** Dave Pottinger's classic Ensemble Studios design forms from the center outward, picks nearest slots to prevent path-crossing, and **wheels** a formation by pausing forward translation, rotating slots, and letting men pivot smoothly into place.
  - [Coordinated Unit Movement — Pottinger](https://www.gamedeveloper.com/programming/coordinated-unit-movement) (`DEVELOPER`)
  - [Implementing Coordinated Movement — Pottinger](https://www.gamedeveloper.com/programming/implementing-coordinated-movement) (`DEVELOPER`)
- **What Towers does now:** `fight/form.gd:76-94` already sorts by `FRONT` priority (shields/spears forward, archers back) and left-to-right along `way` — great! It lacks explicit wheeling (turning a deep line in place without every man crossing straight through the center) and has no "step up" reserve-rank rule when a front-ranker drops.
- **Smallest change:** When a formation changes `watch` direction by >25° with little center move, rotate slot positions smoothly over time (or assign by angle/nearest) so corners wheel instead of crossing; let rear-rank men fill empty front-rank gaps automatically on death.

## 9. Speed up the pre-battle works opening with one clean pan + instant skip
- **What the best game does:** Players love watching armies form and fortifications go up **once**, then immediately skip on battle #2. Good games keep the reveal to ~3–5 seconds, use one sweeping camera arc, show clear building stages (stakes tilting up, walls rising in courses, earth dug), and skip on **any** key/click.
  - [Total War: Medieval II manual (stakes placed in deployment)](https://www.feralinteractive.com/en/manual/medieval2/latest/steam/) (`OFFICIAL`)
- **What Towers does now:** `fight/raising.gd` is already remarkably close to ideal! It runs `FULL := 3.9 s` (`BUSY := 2.85 s`), builds walls in 13 stepped courses via shader discard, raises ditches from turf height (`CUSTOM0.x`), tilts stakes up and hammers them down, animates up to 8 workers, pans smoothly via `_frame_works()`, and skips immediately on any key/mouse/touch (`_input()`, line 417).
- **Smallest change:** Check that `Raising` always runs on normal field-works battles (not only siege), make the camera pan slightly lower/closer on the stakes and wall-building workers so the time-lapse reads clearly, and add a tiny subtle `"Click to skip"` corner whisper.

## 10. Package complex runner orders into one dispatch + make AI fill the 8 s gap
- **What the best game does:** *Scourge of War* (and *Grand Tactician*) treat courier delay as tension by **bundling** move + facing + formation into one rider and letting local captains handle routine survival between dispatches.
  - [Grand Tactician dev blog (chain of command & delays)](https://www.grandtactician.com/thecivilwar/blog/) (`DEVELOPER`)
  - [Line War official site (visual delay)](https://www.linewar.com/Home/Game) (`DEVELOPER`)
- **What Towers does now:** `reins.gd` sends `ORDER_GAP := 8.0` s per runner, and `_go_round()` (`reins.gd:412`) queues **two** separate orders (taking 2 runner slots). Right-drag already bundles `side + ahead + turn + width + form` into **one** order — awesome!
- **Smallest change:** Highlight the runner-on-the-field / receipt cleanly, keep AI soldiers handling self-preservation (shields up, bracing, closing gaps) during the 8 s wait, and avoid actions that secretly spend 2 runner slots without warning.

---

## 5 Traps to Avoid

1. **Pure matched-combat 1v1 duels** (*Rome II* launch) — locks units out of orders, makes flanks wait politely in line, and wrecks formation shape.
2. **Auto-snapping facing toward the enemy** — makes oblique lines, refused flanks, and ambush deployments impossible.
3. **Making spears unbreakable from every angle** (*Manor Lords* Early Access meta criticism) — kills cavalry and infantry flanking if spears don't have a clear side/rear and close-range weakness.
4. **Silent or ambiguous order delays** — an 8-second runner gap feels like broken clicks if the player cannot instantly distinguish *queued*, *riding*, *obeying*, and *locked in melee*.
5. **Long, unskippable pre-battle flyovers** — a 4-second sped-up build is exciting; a 20-second unskippable pan becomes instant resentment on the second battle.
