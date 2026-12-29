# Deep Dive 3: Clash Animation, Spear Thrusts & Crowd Performance

Matched pairs vs free attacks, hit timing, blocks, spear thrusts, crowd pushing, deaths, variety, LOD, cheap tricks for 40–400 men, and what players praise vs mock.

Source tags: `OFFICIAL` | `DEVELOPER` | `PLAYER REPORT` | `INFERRED`.

---

## 1. Matched-pair duels vs free (asynchronous) attacks

| Game / Era | Approach | What players praise | What players mock / what breaks |
| --- | --- | --- | --- |
| **Total War: Shogun 2** | Heavy 1v1 **matched combat** (mocapped synced kill/duel animations). | Looks cinematic up close — like a samurai movie. | Soldiers slide into sync positions; neighbors stand politely waiting for a duel to finish; tight formations unravel. (`PLAYER REPORT` — [TWC thread](https://www.twcenter.net/threads/combat-synced-or-matched.741661/)) |
| **Total War: Rome II (launch → patched)** | Heavy matched combat at launch, later **patched down** to mix in faster asynchronous hits. | Big visual polish once stabilized. | At launch, long locked duels broke Roman lines and stalled combat responsiveness; Julian McKinlay's 10-year retrospective cites rushed feature scope over core polish. (`DEVELOPER` — [McKinlay retrospective](https://medium.com/@julianmckinlay/total-war-rome-ii-and-creative-assembly-my-statement-ten-years-on-d964f65b0a8f); `PLAYER REPORT` — [TWC](https://www.twcenter.net/threads/combat-synced-or-matched.741661/)) |
| **Total War: Warhammer I–III** | **Asynchronous free attacks** for regular infantry + rare matched kills reserved for Lords, Heroes & monsters. | Keeps unit lines cohesive, snappy orders, scales across mismatched skeletons (goblins vs giants). | Players sometimes mock infantry "air-poking" and generic "heart attack" deaths when zoomed way in. (`PLAYER REPORT` — search summaries) |
| **Total War: Three Kingdoms / Pharaoh** | Hybrid: fast free strikes with tighter reaction animations (parries, blocks, hit staggers, pushback) and selective kill finishers. | Feels weighty and gritty without breaking lines. (`PLAYER REPORT` — [3K wiki](https://totalwar.fandom.com/wiki/Total_War:_Three_Kingdoms) & search summaries) | Occasional sliding/sync hitching if tuned too high. |
| **Manor Lords** | Free attacks + simulated push/fatigue/ground-yielding stances (*Stand Ground*, *Push Forward*, *Give Ground*). | Line bending and realistic pushing feel grounded and tense. | Large melees can read as messy static clumps with unclear win/loss feedback. (`PLAYER REPORT` — search summaries) |
| **Totally Accurate Battle Simulator (TABS)** | **Active ragdolls** ("outside-in" physics: weapon force pulls the arm and torso along; upward head/torso stabilization raycast). | Hilarious, unpredictable physics contact — zero "air-poke" disconnect. | Unpredictable balance, high CPU cost per ragdoll at huge scale; unsuitable alone for disciplined rank-and-file blocks. (`DEVELOPER` — [Game Developer article](https://www.gamedeveloper.com/design/how-landfall-games-finds-the-fun-in-physics-engines)) |
| **Mount & Blade II: Bannerlord** | Mocap + hand-cleaned directional swings/thrusts; physics model scales damage by weapon length, mass, and impact speed. | Crisp readability of attack direction and blocks; visceral cavalry lances. | Players frequently complain spears bounce harmlessly or feel limp at close range because thrust animations require extension room. (`DEVELOPER` — [TaleWorlds Dev Blog 86](https://www.taleworlds.com/en/Games/Bannerlord/Blog/86); `PLAYER REPORT` — [spear bracing forum](https://forums.taleworlds.com/index.php?threads/spear-bracing.470145/)) |
| **Towers (current code)** | **Asynchronous free attacks** with aimed contact (`_seek()` + `_strike_home()`), active guard poses (`_guard_pose()`), damped spring physics (`_apply()` + `_ride_the_blow()`), and 5 varied death curves (`DEATHS` + sprawl + crawl/stumble). | Great architecture for 40–400 men! No locked-pair stalling, real contact seeking, real weapon reach & recoil, zero *Rome II* sliding. | **Main bug found tonight:** `spearman` looks like a club — see Section 2! |

---

## 2. Exactly why Towers' spears look like clubs (code audit)

Checking `fight/unit.gd`:
1. Line 25 defines: `"spearman": {"label": "Spearman", "like": "shield", "hp": 180.0, "dmg": [17, 28], "reach": 2.3, ...}`.
2. Line 101-102 puts `"spearman"` in `SPEARS` and sets `CHOKE := {"spearman": -0.62, ...}` — **pulling the spear shaft backwards** through his hand permanently!
3. Line 1230 (`_aim()`):
   ```gdscript
   var tip: float = {"pike": 2.8, "halberd": 1.7, "knight": 1.0, "horse": 1.0}.get(like, 0.75)
   ```
   Because `spearman.like == "shield"`, **`_aim()` thinks his spear tip is 0.75 m (a sword!) instead of 2.3 m!** He steps in way too close, so the spear looks short and stubby next to his enemy.
4. Line 1236 (`_aim()`):
   ```gdscript
   if like == "pike" or like == "halberd":
       p[EXT] += clampf(want, -1.4, 0.0) * w
   ```
   `spearman` is skipped — no shaft sliding at all during contact!
5. Line 60-63 (`MOVES.thrust`): Unlike `MOVES.pike` (line 69, which keys `EXT: -0.35` on windup), **`MOVES.thrust` never keys `EXT`**. His arm swings forward like a club/short jab instead of drawing the shaft back and punching the point forward.
6. Line 1938 (`_hold_shaft()`): Only runs for `pike` and `halberd` — fine for shield+1H spear, **except** in `hedge` or `wall` without a shield (or when braced), a two-handed choke/thrust or clear horizontal spear projection matters enormously for silhouette.

### Smallest fix in `fight/unit.gd`
- In `_aim()` (line 1230): check `kind` first — `{"spearman": 2.2, "heavy_spear": 2.0, "netman": 1.8}` (or use `k.reach`) before falling back to `like`.
- In `_aim()` (line 1236): include `kind in SPEARS` so long shafts slide smoothly instead of forcing him right into his enemy's nose.
- In `MOVES.thrust`: key `EXT: -0.25` on windup (`0.65`) and `EXT: +0.25` on impact (`1.0`) — wait: verify it doesn't push sword tips off-hand (`EXT` only applies to weapon position along `aim.z`; if `sword` shouldn't slide, make a `"spear_thrust"` move or gate `EXT` on `kind in SPEARS`).
- Reduce `CHOKE["spearman"]` slightly (e.g. `-0.62` → `-0.42`) or pitch spears slightly flatter (`WP: -0.04` to `0.06`) when enemies are within 12 m so the tips clearly jut past the front shield rim like *Shogun 2* and *Manor Lords*.

---

## 3. Crowd pushing, deaths, variety & cheap LOD tricks for 40–400 men

### What scales cleanly to hundreds of soldiers
- **NVIDIA GPU Gems 3, Chapter 2 — Animated Crowd Rendering** ([link](https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-2-animated-crowd-rendering), `DEVELOPER`):
  - **Hardware instancing + GPU animation palettes** (or **Vertex Animation Textures / VAT** baked to 2D texture, `X = vertex`, `Y = frame`, RGB = position/normal): collapses hundreds of soldiers into a handful of draw calls with near-zero CPU skinning cost. (`DEVELOPER` — confirmed pattern across industry write-ups; note one secondary blog redirect returned 404.)
  - **Animation LOD & update throttling:** Full skeletal evaluation/IK up close; skip frames / lower tick rate at medium distance; simplified rigs or impostors far away.
- **Towers check (`unit.gd:1367-1376`):** Already does smart distance throttling! Beyond `23 m` (`529.0` m²), poses update every 2nd frame; beyond `45 m` (`2025.0` m²), every 3rd frame (plus +1 for mounted), while `stand()` keeps motion smooth every frame. And `_near` (`< 30 m`) gates expensive `_footwork()`, `_seek()`, `_press_pose()`, and `_care_pose()`.
- **What keeps 40–400 men from looking robotic:**
  - *Towers already nails this!* `VARIANTS` (multiple attack arcs), `_quirk` phase offsets, 5 distinct `DEATHS` (`crumple`, `knees`, `back`, `spin`, `cleave`) plus `_sprawl` randomization, `crawl` / `stumble` wounded deaths, weapon disarming, shield-on-shield `_footwork()` leaning, and `_press_pose()` rear-rank heaving.
- **Best cheap upgrade for visual impact:**
  1. Hit-stop / brief knockback exaggeration on big charges and blocks (`fx.burst` sparks + `fx.sound("clang")` are already wired in `combat.gd:177-178`).
  2. Synchronized visual push wave when two shield walls collide (`_footwork()` already uses `sin(now * 1.3)`!).
  3. Keep CPU skeletal rigs for Towers' **40–400** scale (VAT would fight procedural damped-spring physics and modular `flesh`/`gear` swaps). Only consider GPU skinning/VAT if scale jumps well past 500–1,000 men. (`INFERRED`.)
