# Formation intelligence (`--keep-front`, `--arrive-together`) — gem-form

**Answer.** Keep `--keep-front`: it stops lines turning into crowds, creates zero stuck or circling men across 53 diagnostic battles, lets real breaches open and be entered, and leaves flanks and cavalry deadly — though it has a small dead-zone mismatch with `_nearer()`, pins men slightly backward (`deep > -0.6`), and seals gaps narrower than `2.5 m`. **Do not ship `--arrive-together` as written:** `_ahead()` hardcodes world `z` and `|dx| ∈ [5, 25] m`, so it breaks on reserves behind a front, turned oblique lines, cross-field fights, separate flank orders, and siege assaults. Replace its world-axis math with the company's own heading frame, frontage-scaled lateral bounds, same-order check (`u.heard`), and a `lead < lat` / `Siege.on` guard.

*94 headless Godot battles run via `.probe/battle` (max 2 concurrent, `--captains` on, worktree `df8ed8a` + optional prototype switches `--ahead-v2` / `--kf-tight`, both off by default). Diagnostic driver: `.probe/run/probe_form.gd`.*

---

## 1 · What we found

### A. `--arrive-together` (`_ahead`, `fight/fight_soldier.gd:72-93`) breaks in 5 cases (`RAN`, `READ`)
`_ahead()` checks `on := 1.0 if u.team == 0 else -1.0`, `absf(absf(o.mid.x - c.mid.x) - 15.0) > 10.0` (`|dx| ∈ [5, 25]`), and `lead := (c.mid.z - o.mid.z) * on` (`< 15.0`). Whenever it triggers (`early > 1.5`), line 665 also sets `rush = false`, **activating the world-`z` per-man rank pacing** at `fight/fight_soldier.gd:681` (`u.position.z - game.of[u].front`, where `c.front` is mean `z` at `fight/fight_nerve.gd:36`). File-keeping at lines 671–679 is likewise world-`x`/`z`.

| Scenario (seed 1, `.probe/run/results_b1.json`) | Old `--arrive-together` | Prototype `--ahead-v2` |
| --- | --- | --- |
| **Reserve behind front** (`s2_res_behind`, `dx=8, dz=-12`) | `front` crawled 97 samples (`t=1.6..20.8`, max lead `12.0 m`); contact delayed **16.0 → 22.6 s** (`front: 22.6, reserve: 23.6`) | **Fixed:** contact `16.0 s` (`front: 16.0, reserve: 22.6`) |
| **Level line turned 35°** (`s3_oblique`, `dz=13.8 m` between wings) | Fired 179× (`lead=13.8 m`); contact delayed **15.0 → 21.0 s**, `left: 22.6, mid: 21.0, right: 21.6` | **Fixed spread:** `left: 22.0, mid: 22.0, right: 21.6` (delay remained from target-vector convergence; see §3) |
| **Cross-field, reserve behind** (`s1_cross_res`, fighting `+X`, `medium`) | `c2` waited for `res` behind it (`lead=6.9 m`), `res` waited for `c1` (`6.8 m`); `c1: 26.0, c2: 31.6, res: 37.0` (**5.6 s gap**) | **Fixed:** `c1: 27.6, c2: 28.6, res: 32.6` (**1.0 s gap**) |
| **Cross-field, 2 abreast** (`s1_cross_line`, `|dx|=0`, stacked in `z`) | `ah=0`: ignored real neighbour; `top: 26.0, bot: 31.0` (**5.0 s gap**) | **Fixed:** `top: 30.6, bot: 31.0` (**0.4 s gap**) |
| **Different jobs** (`s4_diffjob`: `main` + `flank` 16 m aside, 10 m back) | `main` waited 80 samples (`lead=9.9 m`); contact delayed **14.0 → 18.0 s** (`flank: 22.0`) | **Fixed:** `main: 14.0, flank: 21.6` |
| **Flank march** (`s4b_flankmarch`: `move` → `charge`) | `hook` waited for `pin` (`lead=4.9 m`, 25 samples); `pin: 23.0, hook: 24.6` | **Fixed:** `pin: 23.0, hook: 23.0` |
| **Siege assault** (`s7_siege_chg`: ram/tower/ladder on `charge`) | Fired 234× (`lead=11.9 m`); `ladder` delayed **24.0 → 29.0 s** | **Fixed:** `tower: 20.0, ladder: 24.0, van: 39.6` |
| **Ford, 2 abreast** (`s8_ford`, `dx=16`) | `c_left: 22.6, c_right: 22.6` (0.0 s gap) | `c_left: 22.6, c_right: 22.0` (0.6 s gap) |
| **54-man line** (`d_p_charge` v `d_p_wait`, seed 1) | `left: 17.0, shields: 17.0, right: 17.6, spears: 18.0` (**0.6 s gap**, `up=[38,36]`) | **Regressed:** `right: 14.6, left: 16.0, shields: 17.6, spears: 17.6` (**3.0 s gap**, `up=[32,42]`) |

Exact command pattern: `.probe/battle godot --headless --path $PWD/fight --fixed-fps 30 --script $PWD/.probe/run/probe_form.gd -- --quick --map=<map> --seed=1 --captains <red.json> <blue.json> [flags]`. Reverse-`z` test (`s_rev`) made contact before `time=26` fired `charge`, so it stayed `UNCHECKED` at runtime (`READ` bug stands: `on := 1.0 if team == 0 else -1.0` reverses sign if team 0 charges toward `-z`).

### B. `--keep-front` (`_nearer`, `_keeps_front`, `_front`, `fight/fight_soldier.gd:170-224`) works well, with 3 real edge cases (`RAN`, `READ`)
- **Stuck / idle / circling:** **0 stuck men** (streak ≥ 6 samples, ~1.2 s) and **0 circling men** across all 53 diagnostic runs, including siege gate, ford, oblique lines, breaches, and narrow gaps (`RAN`).
- **Dead-zone & rear-pin mismatch (`READ`, `RAN`):**
  - `_nearer()` (lines 190–210) searches along `dir = (e - u)` and only switches target for `deep > 0.2` and `lateral < ARM * 0.8` (`1.0 m`).
  - `_keeps_front()` (lines 212–224) projects onto `face = _front(u)` (`c.face` lags via `slerp(..., 0.08)` every 0.5 s at `fight/fight_nerve.gd:213`, accepted up to 89.9° off target!) and strips forward velocity for any enemy within `ARM = 1.25 m` with `deep ∈ (-0.6, 0.4)`.
  - An enemy in `deep ∈ (-0.6, 0.2]` or `lateral ∈ [1.0, 1.25)` is **neither targeted by `_nearer()` nor passable under `_keeps_front()`**. In `s7_siege_adv[both]` this hit `dz=10 (2 men)` and `rp=11 (5 men)`; in `s7_siege_chg[both]` `dz=3 (2)`; in `arch_g3[kf]` `dz=7 (2), rp=6 (2)`; in `s4b_flankmarch[both]` `rp=19 (3)`. Note: dead-zone counts are **still much lower than `off`** (e.g., `s9_breach` `dz=50 → 0`), because without `--keep-front` men wade past enemies and end up pinned from behind (`rp=100..440`).
  - `_keeps_front` also omits `state == "form"` (`fight/fight_soldier.gd:815`), so men on an active `move` order can walk past enemies within arm's reach (`READ`).
- **Real breaches open and get used; narrow gaps seal (`RAN`):**
  - `s9_breach` (4-levy center between two 8-shield wings, traced via `diag_gap.gd`): center dies by `t=15`, opening an **8.6–9.3 m hole**. With `--keep-front`, Red pushes through (`max_rz: 14.5 → 17.4`, `r_past: 0 → 3`, shifting into `right_w`), though slower and cleaner than `off` (`mix=4` v `18`, `up=[20,15]` v `[16,10]`). **Front recovery:** neither `off` nor `kf` closes the hole while engaged, because `_dress()` (`fight/fight_nerve.gd:92-119`) waits until no enemy is within 12 m for 3 s.
  - `arch_g3` / `arch_g2` (10 swords charging `target: "archer"` through true `3.0 m` and `2.0 m` gaps between two `wall` flanks):
    - `3.0 m` gap: `off` `pass=36, br=[9,16]`; `kf` `pass=2, br=[1,3], sur=14` (still lets men pass, rarely reaches archers).
    - `2.0 m` gap (`2 × ARM = 2.50 m`): `off` `pass=36, br=[9,16], up=[2,20]`; **`kf` seals it shut (`pass=0, mix=0, br=[0,0], up=[1,22]`)**.
  - Prototype `--kf-tight` (`ARM=1.0`, `back_lim=0.0`): opens `arch_g2` slightly (`pass=0→2, br=[0,0]→[0,2]`, archers still unreached), **but hurts line cohesion** in `s9_breach` (`mix=4→10`, `pass=1→3`, `sur=10→18`). Do **not** shrink `ARM` blindly.
- **Surrounding & pursuit (`RAN`):**
  - Surrounded men (enemies within 3 m both front and back along `c.face`) stay possible: `s9_breach[kf]=10`, `s11_flank[kf]=6`, `s3b_angle[kf]=6`, `s7_siege_chg[both]=29`.
  - `purb` (6 swords charging archers past 1 lone knight 0.9 m off-center): `off` ran past the knight (`prey` engaged at `27.0 s`, `up=[1,5]`); `kf` stopped them on the knight (`prey` never engaged, `up=[1,6]`) — physically believable for a guard in front of archers.

### C. Full-battle outcomes (36 battles, seeds 1–3, `--captains`, `.probe/run/results_full.json`, `RAN`)
- `d_p_charge` v `d_p_wait` (both colours, 6 each): `p_wait` won **5/6** `off` (avg `78 s`), **5/6** `kf` (`87 s`), **5/6** `at` (`100 s`), **4/6** `both` (`107 s`, one `210 s` surrender). `both` makes fights closer and longer, but waiting still wins (`19/24`).
- `d_horse_flank` v `d_hold_sword` (2 seeds): horse won **2/2** `off`, **2/2** `kf`, **2/2** `both` (`32–38 s`).
- `d_p_flank` v `d_p_wait` (2 seeds): `p_flank` won **2/2** `off` (`77, 132 s`; margins `34, 22`), **1/2** `kf` (`158, 187 s`), **2/2** `both` (`173, 200 s`; margins `6, 2`).

---

## 2 · What I disagree with

- **Do not treat `_ahead()`'s world-`z` check as a harmless first cut.** It actively sabotages reserves, turned lines, cross-field fights, siege storms, and separate flank orders — the exact manoeuvres the game wants to reward.
- **Do not conclude `d_p_flank` always fails against `p_wait`:** with the kit's `d_p_flank.json` (`--captains`), `p_flank` won `2/2` `off` and `2/2` `both` (small sample `n=2`, different plan from the strategic-depth audit's `0/16`).
- **My own first guess that `_keeps_front()` would cause deadlocks/circling was wrong** (`RAN`: 0 stuck, 0 circling in 53 battles). Its dead-zone exists, and shows up in siege gates/gaps, but `--keep-front` produces far fewer rear-pins than `off`.

---

## 3 · Smallest things worth building

1. **Fix `_ahead()` to use the company's own heading frame, not world `z` or `|dx| ∈ [5,25]`** (and skip `Siege.on`, check `o.heard == u.heard`, `lat` scaled by both frontages, and `lead < lat * 0.8` to exclude reserves).
   - **Critical lesson from `d_p_chg_w[v2]`:** using `e.position - c.mid` as `fwd` caused our prototype to break alignment on `d_p_charge` (`3.0 s` gap v `0.6 s` old) and delay `s3_oblique` (`21.6 s` v `15.0 s`), because companies on a line point at different targets. Use the **company's shared facing (`c.face` / initial march normal of the order)** instead of per-target `e - c.mid`, and match `lead` along that shared normal.
   - *Player change:* turning a line, fighting sideways, holding a reserve, or sending a flank march works with `--arrive-together` instead of stalling the wrong company.
   - *Would prove it wrong:* `s2_res_behind`, `s3_oblique`, `s1_cross_res`, or `s4_diffjob` delaying contact > 1 s, OR `d_p_charge` arrival spread growing past ~1.5 s.
2. **Align `_keeps_front()`'s trailing edge with `_nearer()` (`back_lim` from `-0.6` to `0.0` or `-0.15`, keeping `ARM = 1.25`)** — *without* shrinking `ARM` to `1.0`.
   - *Player change:* fewer men momentarily stripped of forward motion by an enemy behind their hip in siege gates and flank clashes, while keeping clean shield walls (`mix` stayed 4 in `s9_breach`).
   - *Would prove it wrong:* `pass_count` or `mixed_max` climbing back near `off` in `s9_breach` or `s8_ford`.

Also worth noting for later (not blocking): lines 671–681 of `fight/fight_soldier.gd` still use world `z` for internal rank pacing; when a breach opens (`s9_breach`), defending wings wait until combat ends to close the gap (`_dress()`).

---

## 4 · What stays unknown

- **Human play feel** (`--keep-front` and `--arrive-together` remain unplayed).
- **Reverse-`z` runtime confirmation** (`s_rev` engaged before its `time=26` trigger).
- **Larger win-rate samples** (`p_charge` v `p_wait` with `both` was `2/6` v `1/6` `off`, `p_flank` was `n=2` — too small to claim balance shifts).
- **Testing `back_lim = 0.0` separately from `ARM = 1.0`** (`--kf-tight` changed both together).
- **Closing a breach mid-fight:** whether wings *should* slide inward during melee or leave that to a player order.
