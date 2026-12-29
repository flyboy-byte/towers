# Deep Dive 1: Placement & Gestures

How strategy and battle games handle drawing lines (width, depth, facing, ghosts), moving multiple units at once, rotating, snapping, placing field works (stakes, walls, siege engines), undo, and gamepad/touch controls.

Source tags: `OFFICIAL` | `DEVELOPER` | `PLAYER REPORT` | `INFERRED`.

---

## 1. Gesture-by-gesture comparison

| Game | Move / Width / Depth | Facing Direction | Multi-unit move & rotate | Ghosts / Preview | Field works / Stakes | Undo | Pad / Touch |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Total War** (*Medieval II, Shogun 2, Three Kingdoms, Warhammer*) | Select → **RMB-drag** across terrain stretches width & adjusts ranks. `Ctrl+RMB-drag` = walk instead of run. | Drag direction sets line normal (L→R faces forward; R→L flips); **`J`** turns 180°. | **`Alt+LMB-drag`** moves whole locked layout intact; **`Alt+Ctrl+drag`** rotates around group center. **`Ctrl+G`** locks formation spacing & speed. | Ground dots/ghost rectangles for every soldier + arrow pointing front. | Stakes placed during deployment via unit ability card (moving the unit deletes them in *Medieval II*). | Reposition freely during deployment; no live undo stack. | PC mouse-heavy; Steam Deck relies on trackpad/virtual cursor. |
| **Manor Lords** | Select → **RMB-drag** stretches line width & sets rank depth. | Determined by drag stroke direction. | Select multiple cards, RMB-drag spreads them in order; no widespread locked-block `Alt+drag` reported. | Translucent ground footprint markers + facing arrow. | Palisades/walls snapped in town builder; battle deployment is mainly units. | Free repositioning before battle. | Controller support partial; mouse-first. |
| **Ultimate General: Civil War** | **LMB-drag** from unit draws curved flanking path (auto column if far). | **RMB-hold + drag** at destination or on unit rotates facing arrow. | Select multiple → **RMB-drag** draws synchronized battle line across terrain. | Translucent unit outline + pointy facing indicator. | Fixed breastworks/forts on map (not freely placed). | Double-LMB halts immediately. | Mouse-only design. |
| **Myth: The Fallen Lords** | Formation hotkeys (`2` long line, `3` loose line, etc.) + click-drag. | **Click-and-drag gesture** sets compass heading directly on release. | Group selection preserves chosen preset shape. | Translucent facing arrow / dots on terrain. | None (explosive satchels/traps thrown in combat). | New click cancels prior move immediately. | Classic mouse-and-keyboard. |
| **Line War** | **Visual vector drawing:** draw Point, Line (with depth 1–3 lines), or Path directly on map. | Stroke direction directly sets which side faces forward (prevents backwards trenches). | Units nearest the drawn line auto-assign to fill it — zero manual unit-picking needed. | Persistent drawn vectors on map (color-coded Move vs Engage). | Lines automatically dig in / entrench when stationary. | Erase/redraw vector replaces command. | Works naturally with mouse or stylus/touch. |
| **Stronghold** | Classic RTS LMB box-select, RMB move, control groups. | Facing auto-managed by units/walls. | Box-select + move. | Grid tile ghost preview for every wall segment, tower, and trap. | **Click-and-drag grid snapping** for stone walls, gatehouses, stairs, and wooden stakes/moats. | Delete/refund during peacetime. | Mouse + hotkeys. |
| **Bad North** | Click/tap squad → click/tap tile (no line-drawing; terrain tiles dictate formation). | Auto-faces nearest threat/beach. | One squad at a time; tactical slow-mo makes multi-squad trivial. | Clean highlighted tile + path line. | None. | Instant redirect while slowed. | Designed for mouse, gamepad, **and** touchscreen equally. |
| **Ancestors Legacy** | Squad selection → RMB move or radial menu. | Contextual auto-face + stance toggle. | Squad-based; radial menu binds to triggers. | Clear destination icon & cover markers. | Village towers/defenses built on fixed slots. | Redirect immediately. | **Gold standard gamepad RTS** via radial wheel + thumbstick. |
| **Praetorians** | Select squad → RMB move / drag rotate. | Rotate via drag/cursor orientation. | Group hotkeys + preset stances (*Testudo*, etc.). | Ground outline indicators. | Pre-existing map towers/bridges/ladders (no free walls). | Redirect. | Console port maps stick to cursor — widely criticized as stiff. |
| **Towers (current code)** | **Camp:** LMB-drag unit moves it; LMB-drag empty **box-selects**; RMB-drag draws line (`camp.gd:839`). **Battle (`reins.gd`):** LMB-drag **pans**; **`Shift+LMB-drag`** box-selects; RMB-drag draws line. | **Camp:** **NO `turn` field on companies!** Only `works` rotate with `Q`/`E`. **Battle:** `reins.gd:1475` **auto-flips** facing toward enemy midpoint (`front.dot(to_foe) < 0.0`). | **Battle:** `command.gd:270` ignores drawn `width` when >1 company selected (`o.width if told.size() == 1 else 0.0`). | **Battle:** gold soldier stick-ghosts + convex hull + arrow (`reins.gd:1735`). | Field works (`stakes`, `ditch`, `wall`, `wagons`, `caltrops`, `ram`, `belfry`, `ladder`) placed individually in Camp; `Q`/`E` turns ±15°. | **Camp:** full `Ctrl+Z` undo snapshot (`_do_undo()`). **Battle:** cancel queued order button. | `touch.gd` exists; hold-drag line supported in `reins.gd`. |

---

## 2. Key findings & primary sources

### A. Right-drag width + facing is the universal genre standard
- *Total War* (`Medieval II` through `Warhammer III`), *Manor Lords*, and *Ultimate General: Civil War* all converge on **RMB-drag** to draw width/depth and facing simultaneously.
  - [Medieval II: Total War manual (Feral Interactive)](https://www.feralinteractive.com/en/manual/medieval2/latest/steam/) (`OFFICIAL` — covers deployment, stakes, and battle controls)
  - [Ultimate General: Civil War Guide v1.25 PDF](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/502520/manuals/UGCW_Guide_v1.25.pdf?t=1714903654) (`OFFICIAL` — LMB-drag flanking path, RMB-drag frontline & facing)
  - [Myth: The Fallen Lords Controls](http://myth.bungie.org/misc/legacy/strategy/controls.shtml) (`OFFICIAL` — gesture-drag heading + formation hotkeys)
  - [Line War Game Overview](https://www.linewar.com/Home/Game) (`DEVELOPER` — stroke direction determines line facing; 1–3 line depth)
- **Why drag direction > auto-facing enemy:** When a player wants to refuse a flank, angle a pike hedge across a ford, or cover two directions, auto-flipping toward the enemy midpoint breaks intent. Both *Myth* and *Line War* let the stroke itself decide facing unambiguously. (`INFERRED` synthesis from primary manuals.)

### B. Locked-block move (`Alt+drag`) solves multi-unit placement frustration
- In *Total War*, players love `Ctrl+G` (locked group) and `Alt+LMB-drag` (pick up the whole formation without distorting spacing) + `Alt+Ctrl+drag` (rotate it in place). (`PLAYER REPORT` across multiple Steam/Reddit guides in search results; note `feralinteractive.com` manual is for *Medieval II*, predating modern `Alt+drag`.)
- **Supreme Commander** adds an interesting alternative: holding **RMB** while clicking **LMB** cycles formation templates before release. (`PLAYER REPORT` from search results; direct manual URL not opened.)

### C. Placing stakes, walls, and engines in 3D
- **Medieval II: Total War** lets longbowmen drop sharpened stakes in front of their formation **during deployment only**; moving the unit afterward deletes the stakes so players don't leave invisible traps everywhere. (`OFFICIAL` — [Feral Interactive manual](https://www.feralinteractive.com/en/manual/medieval2/latest/steam/) + search summary.)
- **Stronghold** (grid snapping) vs **Manor Lords** (freeform spline/snap): Freeform dragging feels natural in open fields like Towers, **provided** neighboring wall/stake pieces snap cleanly at endpoints when brought within ~1 m. (`PLAYER REPORT` / `INFERRED`; note Stronghold PDF URL failed redirect resolution.)
- **Towers check:** `camp.gd:906-912` snaps works to `0.25 m` grid and `Q`/`E` turns ±15°, which works well for individual pieces. Adding endpoint snapping between adjacent walls/stakes and a ground facing chevron for companies would make setup much faster.

### D. Mouse & gesture consistency inside a single game
- **Biggest bug in Towers tonight:** In `camp.gd:945`, plain **LMB-drag** box-selects and `Alt+LMB-drag` orbits. In `reins.gd:1595`, plain **LMB-drag** pans the camera and **Shift+LMB-drag** box-selects. Even an experienced RTS player feels clumsy when the exact same mouse drag flips meaning between Camp and Battle. (`INFERRED` from direct code reading.)
- **Best pad/touch pattern:** *Ancestors Legacy* (radial menus + thumbstick) and *Bad North* (minimal tap-to-place + automatic slow-mo) succeed without shrinking PC cursors onto sticks. *Praetorians*' stick-as-mouse approach is widely disliked. (`PLAYER REPORT` from search summaries; [Bad North team page](https://www.badnorth.com/team) `DEVELOPER`.)

---

## 3. Concrete checklist for Towers

1. **Unify `camp.gd` and `reins.gd`:** Plain LMB-drag = box-select in both; MMB / `Alt+LMB` / `WASD` = pan/orbit; RMB-drag = draw line & facing.
2. **Add `turn` to Camp companies:** Save facing angle in `_line_preview()` and allow `Q`/`E` rotation on selected companies (not only `works`).
3. **Stop auto-flipping in `reins.gd:1475`:** Use the right-hand rule from the drag vector so left-to-right faces forward and right-to-left faces back. Show a bold arrowhead on the dragged side immediately.
4. **Distribute `o.width` for multi-company drags** in `command.gd:270` (or visually show a locked-block preview with `Alt+drag` vs spread-line preview with plain RMB-drag).
5. **Keep Camp undo (`Ctrl+Z`)** — it already beats *Total War* and *Manor Lords* deployment phases.
