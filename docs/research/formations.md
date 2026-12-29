# Deep Dive 2: Formations, Movement & Spear Tactics

How games place men in formation, keep them aligned while moving/wheeling, fill gaps after casualties, navigate corners and obstacles, and balance spears so they are strong in front and vulnerable on the flank — with published numbers where available.

Source tags: `OFFICIAL` | `DEVELOPER` | `PLAYER REPORT` | `INFERRED`.

---

## 1. Slot assignment, wheeling & keeping ranks

### Classic coordinated movement (Ensemble Studios / Dave Pottinger)
- **Source:** [Coordinated Unit Movement](https://www.gamedeveloper.com/programming/coordinated-unit-movement) and [Implementing Coordinated Movement](https://www.gamedeveloper.com/programming/implementing-coordinated-movement) (`DEVELOPER`, 1999).
- **Inside-out slot assignment:** Instead of randomly assigning men to slots (which causes massive path-crossing jams), fill the slots **closest to the center first**, scoring available units to minimize travel distance. Projecting positions along the formation's lateral axis ensures left-side men stay on the left and right-side men stay on the right.
- **Wheeling state machine:** When a wide line or column turns, pause forward translation (`cStateForming`), rotate the formation orientation vector, recalculate slot targets around the pivot, and let men move smoothly into the new slots before resuming march (`cStateFormed`).
- **Hard vs soft collision radii + priorities:** Give higher-priority movers (or formed blocks) precedence so neighbors yield instead of entering infinite "merry-go-round" avoidance loops.

### Reserve ranks stepping up & obstacle handling
- **Towers check (`fight/form.gd`):** Already very clean!
  - `FRONT` priority dictionary (`form.gd:7-8`) puts shields/heavy spears/sergeants in front, pikes behind, archers/crossbows in rear.
  - Within each rank, men sort along `way` (`form.gd:88`) to avoid unnecessary crossovers.
  - `ring` (`form.gd:96-119`) assigns men by angle around the hub (`atan2`), keeping shields/points outside.
  - **What is missing in Towers:**
    1. **Wheeling:** When a wide line turns ~45°–90°, men currently re-slot directly instead of pivoting smoothly around the line's center/anchor.
    2. **Casualty gap-filling:** When a front-ranker dies, no explicit rule promotes the rear-rank man directly behind him into the hole immediately.
    3. **Line-shape limits:** `form.gd:64` caps line width at `36 m`, and `form.gd:21` clamps depth to at most 8 ranks — good sensible bounds.

---

## 2. How games make spears strong in front and weak on the flank

Published numbers and mechanics across major titles:

| Game | Front / Braced Spear Mechanic | Flank / Rear Penalty | Close-Range / Counter | Readability / UI Signal |
| --- | --- | --- | --- | --- |
| **Total War: Warhammer III** (`Update 1.1.0`) | **Bracing** scales mass by rank depth (up to **4×** for deep formations, community-measured). **Charge Defense** negates charge bonus + extra **2×** mass. **Charge Reflection** (since Update 1.1.0, *requires braced state*) reflects heavy burst damage (reported ~2× weapon strength) against charging attackers. | Flank hits cut Melee Defence by **~-30%**, rear hits by **~-60%** (`PLAYER REPORT` / engine-derived stats). Bracing and Charge Reflection **do not trigger** on flank/rear. | Moving, turning, or being already engaged cancels bracing. | Braced tooltip/icon on unit card + lowered spear animation. |
| **Total War: Shogun 2** (*Yari Wall*) | Frontal cavalry charges are largely negated/skewered; multiple ranks thrust simultaneously in locked formation; large effective melee defense boost vs infantry too. | Extremely slow movement and cannot run while in *Yari Wall*; vulnerable to flanking & arrows. | Arrows + flank melee shred it. | Clear visual wall of horizontal leveled spears. |
| **Age of Empires IV** (`Update 8324` & `17718`) | Spearmen **auto-brace** on Attack-Move as well as Hold/Stand Ground, playing *Spearwall* to **stun/root** charging cavalry and cancel charge bonus. Update 17718 tightened trigger distance & sped up the animation so they don't brace uselessly behind allies. | Unbraced or mid-turn spears miss the stun window. | Archers and armored men-at-arms counter spears cleanly. | Obvious kneeling-spear-forward *Spearwall* stance + stun icon on horse. |
| **Field of Glory II: Medieval** | **Defensive Spearmen** gain **+100 POA** defending impact vs cavalry/charges (and charging other defensive spearmen), unlike offensive spears which get bonus on charge. | Flank/rear charge against engaged/evading unit gives **guaranteed +200 net POA** + **automatic cohesion drop (-1 level)**, overriding weapon matchups. | Disorder in rough ground/woods removes spear advantage. | Exact POA breakdown tooltip before clicking charge. |
| **Manor Lords** | **Stand Your Ground** stance: **2× defense**, **0.5× attack speed**; stationary spear militia impale/repel charges with tower shields. | **Missile Alert** cuts melee defense in half (50%); flanking/fatigue breaks morale fast. | **Community critique:** shielded spears are *too* dominant in Early Access because casualties permanently cost town workers — making players rarely pick footmen/polearms. | Clear stance icon on bottom card + leaning wall push animation. |
| **Mount & Blade II: Bannerlord** | Dedicated two-handed/braceable polearms auto-brace when stationary and facing cavalry (must hold fire if carrying throwables). | Side/rear hits bypass spear point completely; mixed shield+1H spear troops **do not brace** by default in TaleWorlds' rules (community/forum reports). | **Severe minimum-range penalty**: enemies closing inside spear tip cause low-damage "bounces", forcing sidearm switch. | Distinct couched/braced stance animation. |
| **Towers (current code)** | `combat.gd:199-203`: `spearman` stops a horse charge (**200.0 dmg**; `pike` deals **270.0 dmg**) **only** when `steady` AND (`_in_wall(v)` OR `tricks.hedge(v)`). `_in_wall()` (`combat.gd:143`) excludes `spearman` unless in `Form.TIGHT` (`wall`, `ring`, `roof`, `hedge`). `spearman` always gets `×1.4` dmg vs mounted (`combat.gd:51`). | `combat.gd:44`: non-front attacks deal **`×1.5` damage** + `-0.08` morale hit (`combat.gd:183`). Horse flank charge deals **`×1.6`**, shakes the company, and drops morale `-0.12` (`combat.gd:206-214`). `steady` bracing requires `not side and front`. | `combat.gd:132-133`: **`pike` only** gets `×1.45` cooldown when enemy is `< 1.5 m`. `spearman` has **no** close-range penalty! Rough ground disables `hedge` (`tricks.gd:25-33`). | `unit.gd:670-689` lowers spears when `far < 9 m` or mounted charging `< 14 m`, **but** no UI badge or ground arc shows "braced". |

### Sources
- [Total War: Warhammer III Update 1.1.0](https://www.totalwar.com/node/1522) (`OFFICIAL` — Charge Reflection requires braced state)
- [AoE IV Winter 2021 Update 8324 mirror](https://www.aoe4.club/en/patchs/age-of-empires-iv-winter2021-update) (`OFFICIAL` text via mirror)
- [Field of Glory II: Medieval Manual PDF](https://ftp.matrixgames.com/pub/FieldofGloryIIMedieval/FOG%20Medieval%20Manual%20Printer-Friendly.pdf) (`OFFICIAL` — +200 POA flank/rear rule; note: some *FoG II* base stats cited from search summary)
- [Total War: Shogun 2 — Yari Ashigaru wiki](https://totalwar.fandom.com/wiki/Yari_Ashigaru_(Total_War:_Shogun_2)) (`PLAYER REPORT`)
- [Manor Lords stances thread (Steam)](https://steamcommunity.com/app/1363080/discussions/0/4337608646498221260/) (`PLAYER REPORT`)
- [Bannerlord spear bracing thread (TaleWorlds Forum)](https://forums.taleworlds.com/index.php?threads/spear-bracing.470145/) (`PLAYER REPORT`)

---

## 3. How to show formation strength & weakness to the player

1. **Make bracing obvious on the bodies:** Lower the spears horizontally when braced (front rank crouched, second rank leveled over shoulder — Towers *already* does this in `_formation_pose` for `hedge` at `unit.gd:784-840`!). Just make it trigger for **stationary** `spearman` in `line` too when facing cavalry.
2. **One minimal ground cue:** A subtle bright gold/steel frontal arc/chevron under a braced spear/pike company says *"do not charge here."* No arc on the flanks/rear silently teaches *"hit the sides."*
3. **Don't hide rock-paper-scissors inside secret flags:** Requiring `Form.TIGHT` (`wall`/`hedge`) just for a `spearman` to stop a horse surprises beginners who leave spears standing still in default `line`. Follow *AoE IV* Update 8324: **standing still facing the horse should auto-brace** (with `hedge`/`wall` giving an *extra* bonus, not being an all-or-nothing gate).
4. **Preserve the counterplay:** Give `spearman` a mild close-range crush (`< 1.0 m`, e.g. `×1.25` cooldown) so fast swordsmen/axemen who get inside the point feel rewarded — matching the owner's goal: *"spears should be tactical and good when used right."*
5. **Respect rough ground:** Towers already disables `hedge` on slopes/woods/water (`tricks.gd:25-33`), just like *Field of Glory II* disorders spears in woods — keep that! It rewards terrain play.
