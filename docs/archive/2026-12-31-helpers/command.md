# Command Intelligence Report (`gem-command`)

**Answer first.**
1. **`Captains._think` drops casualty history completely.** It overrides `General._think` without filling `counts`, so `Captains._left()` always returns `LASTS` (15.0 s). In 12 paired pure-captain battles, `main` sent 2 rescues (both with `left = 15.0`); filling `counts` (`--cap-counts`) rejected both and changed 2 of 12 outcomes (including flipping the winner of `hammer` vs `wall` seed 1).
2. **The new rescue gate (`bf78563`) mostly rejects rescues to horse, not viable foot rescues.** In 18 paired general battles (36 runs), `old` sent 15 rescues (8 fighting before break, 5 never broke, 10/18 won) and `new` sent 3 (2 before break, 1 never broke, 11/18 won). Nine of the 12 dropped rescues were for horse companies, 2 were a charging company 15–25 m away with <2 s left, and **only 1 was a real miss**: `screen` standing 6.3 m from flanked `bows` (`spare = -0.6` because `RUNNER = 2.0` overstated a 0.8 s runner).
3. **`relieve` (swap) is not a universal upgrade over `charge` (reinforce).** On equal-kind sword attrition (`16 swords + 10 reserve vs 22 swords`), `charge_warn` won **0/6** while `relieve_warn` won **3/6**. On mixed anvil (`14 shields + 10 sword reserve vs 22 swords`), `charge_warn` won **6/6** while `relieve_warn` won **3/6** (pulling the tanky shields out left 10 swords alone to yield).
4. **Idle-company behavior after a declined rescue is mostly "keep doing nothing."** For generals, 61 of 67 declined ticks returned `none` (`careful` `screen` even stayed on `hold` 6.3 m from dying `bows` because `met` ignores bows). For captains, `_join_in` ignores `_left()`/`_walk()` completely and sends idle foot within 24 m of any fighting foot ally anyway.

---

## 1. Does `Captains` keep `counts`? What changes?

- **READ (`fight/general.gd:52,133-134,205-209`, `fight/captains.gd:73-94`).** `General._think` appends `[now, c.men]` to `counts[c.name]` (10 s window). `Captains` extends `General`, overrides `_think`, never calls `super`, and never writes `counts`. `Captains._think` calls `_help` -> `_left(c, now)`, where `counts.get(c.name, [])` is always `[]`, so `_left()` **always returns `LASTS` (15.0 s)**. Because `Captains._within` (`fight/captains.gd:97-98`) passes foot within `NEAR + 10.0 = 34 m`, the gate collapses to a fixed speed-based distance cap (~18.6 m for pikes at 1.2 m/s, ~23.8 m for swords at 1.6 m/s) that cannot tell a company dying in 1 s from one holding steady.
- **RAN (24 battles, `python3 .probe/run_all.py cap` -> `python3 .probe/analyze.py cap`).** Pure `--captains --trace-help` on 6 matchups × 2 seeds, comparing `main` (`cap_nocnt`) vs `--cap-counts` (`cap_cnt`):
  - `cap_nocnt`: 2 rescues sent, **both had `cnt_n = 0, left = 15.0`**. 121 declined ticks (113 `horse`, 1 `helped_cd`, 7 non-skip). Fallbacks: 116 `none`, 4 `charge` (`_join_in`), 1 `guard`.
  - `cap_cnt`: **0 rescues sent** (both declined once `counts` was populated). 127 declined ticks (116 `horse`, 13 non-skip). Fallbacks: 121 `none`, 5 `charge`, 1 `guard`.
  - Changed outcomes: **2 of 12** battles:
    - `hammer` vs `wall` s1: `cap_nocnt` sent `1:wall` (`ord=guard`, 6.1 m) to `1:archers` (`3/10`, already broke at 113.0 s) at `t=113.4` (`left=15.0`). Lady Ysolde won (`left=2 dead=[33,42] t=220`). `cap_cnt` computed `left=0.0, spare=-4.6`, kept `wall` on `guard`, and **Lady Ysolde lost** (Baron Roderic won `left=6 dead=[28,44] t=258`).
    - `hidden_flank` vs `free_company` s1: `cap_nocnt` sent `0:front` (1.4 m) to `0:darts` (`3/7`, broke at 25.0 s) at `t=24.4` (`left=15.0`). Marshal Ines won (`left=25 dead=[13,24] t=111`). `cap_cnt` computed `left=1.1, spare=-0.9`, kept `front` on `hold` until 29.0 s, and Marshal Ines won with 6 fewer left (`left=19 dead=[18,24] t=162`).
  - **INFERRED.** Note the irony: fixing `counts` made captains *more accurate* about doomed targets, yet in both flipped battles sending the nearby idle guard/holder forward beat letting it sit passively — confirming the deeper problem is idle units staying stuck on `hold`/`guard` after contact.

## 2. Which rescues are turned down, and how good are `_left`/`_walk`/`RUNNER`?

- **RAN (36 paired battles, `python3 .probe/run_all.py gen` -> `python3 .probe/analyze.py gen`).** 9 ready-army matchups × 2 seeds (rotating `--general=red|blue`, opponent on `--captains`), `new` (`main`) vs `--old-help` (pre-`bf78563`), both with `--trace-help`:
  - `old`: 15 sent, 8 engaged before break (5 never broke), **10/18 general wins**.
  - `new`: 3 sent, 2 engaged before break (1 never broke), **11/18 general wins** (paired diff: `new` won/old lost 1, `old` won/new lost 0).
  - Breakdown of the 12 rescues `old` sent that `new` rejected:
    - **9 of 12** were for horse companies (`riders`, `hook`, `hounds`, `lance`): 1 already broke 6 s earlier (`big_hammer` vs `big_wall` s1), 4 repeated calls in `hammer` vs `wall` s2 to `riders` that never broke, 2 javelins (`darts->hook`), 2 late/missed.
    - **2 of 12** were `hammer` vs `wall` s1: only idle foot was `left foot` (already on `charge`, 15.3–25.3 m away) for `knights` (`left=0.8 s`, broke 1.1 s later) — good decline.
    - **1 of 12** was the only near-miss foot rescue: `feigned_lances` vs `arrows` s2 at `t=25.4`, `screen` (on `hold`, **6.3 m** from flanked `bows`, `left=4.1 s`, `walk=4.8 s`, `spare=-0.6 s`). `screen` actually had `engaged > 1` at 25.4 s before `bows` broke at 27.5 s.
- **Accuracy of the three guesses (RAN + READ):**
  - **`RUNNER = 2.0` (`fight/general.gd:41`) is too high.** Across 17 clean sent orders (excluding 1 overlapping prior order), actual arrival was **1.1–2.1 s** (mean **1.28 s**). Mean absolute error vs constant `2.0 s` was **0.80 s**; mean absolute error vs calling `command._ride(team, [o.name])` (`fight/command.gd:74-88`, which handles distance and drummers) was **0.27 s**.
  - **`_walk` walking pace (`fight/general.gd:212-216`) ignores two things (READ):** `o.kinds` includes dead kinds with count `0` (`fight/command.gd:682`), and non-shield/non-pike foot rush the last 14 m at `1.7× speed * fresh` (`fight/fight_soldier.gd:662-668`). On 12 traced trips, mean estimated total was 11.16 s vs mean actual `eng - t` of 6.28 s (median error `-5.75 s`), largely skewed because `Command._company` marks `fighting = busy > up * 0.3` (`fight/command.gd:705`), letting companies with 1–2 men already in melee pass `not o.fighting` and log `0.0 s` travel.
  - **`LASTS = 15.0` (`fight/general.gd:40`) vs loss-rate extrapolation:** Only 1 sent rescue in `gen` had `has_loss = false` (`mongol` vs `stakes` s2 `east`, `t=39.4`): actual break was **24.1 s** later (`63.5`). Conversely, `mongol` vs `stakes` s2 `gate->west` (`t=28.4`, `has_loss = true`) extrapolated **`left = 33.6 s`** from slow early losses, was sent with `spare = +23.1`, and `west` broke **5.6 s** later (`34.0`) with `gate` never engaging.

## 3. Swap (`relieve`) vs reinforce (`charge`), and what idle companies do

- **RAN (36 battles, `python3 .probe/run_all.py swap` -> `python3 .probe/analyze.py swap`, plus 2 `snap_relieve.gd` traces):**
  - `red_sword` (16 swords + 10 sword reserve vs 22 swords, 6 seeds): `none` **0/6**, `charge_warn` **0/6** (reserve arrives at 27–29 s, line breaks at 30.7 s), `relieve_warn` **3/6** (reserve arrives slower at 31–34 s, but pulling `line` out saved 12 swords from breaking so both `12 + 10` fought together at `t=34`).
  - `red_shield` (14 shields + 10 sword reserve vs 22 swords, 6 seeds): `none` **0/6**, `charge_warn` **6/6** (line broke in only 1/6), `relieve_warn` **3/6**. Trace of `s6` (`dead=[1, 0]`, Foe won `left=20 t=60`) showed `Command._relieve` (`fight/command.gd:145-177`) pulled the tanky `14 shields` off the front (`eng=0` at `t=24`), leaving `10 swords` alone vs `22 swords` — **5 of 10 swords yielded by `t=34`**, then the shields lost alone.
  - **Why `General._change` (`fight/general.gd:328-336`) almost never fires (READ + RAN):** It waits for `breath == "spent"` (`stamina < 0.35`, `fight/command.gd:704`). Mean stamina at break in `swap` was **0.63–0.65** (`red_sword`) and **0.38–0.43** (`red_shield`); warning stamina was **0.80** and **0.95**.
- **What idle companies do after `_help` declines (READ + RAN):**
  - In `General._think` (`fight/general.gd:143-157`), `_help` returns `{}` and falls through to `_cover`, `_ride`, `_pounce`, `_strike`, `_draw_off`, `_call_back`, `_change`, `_line`. Across 67 declined ticks in `gen`, **61 returned `none`**, 3 `charge`, 2 `withdraw`, 1 `guard`. On the 6 non-skip declines: 4 were `left foot` already on `charge`, and 2 were `screen` stuck on `hold` (`Lord Fenwick` kept `told_foot = "stand"` because `met` only flips when `foot` fights, ignoring flanked `bows` at `fight/general.gd:141-142`!).
  - In `Captains._think` (`fight/captains.gd:84-94`), declining `_help` falls straight into `_join_in` (`fight/captains.gd:102-112`), which sends any free foot within 24 m of a fighting foot ally **with no `_left()`/`_walk()` check at all**. (In `cap_counts`, 4–5 declined ticks hit `_join_in`.)

## 4. What I disagree with

- **`PLAN.md` row 3 ("new rule sent 5 where old sent 18... wiser, not stronger")** understates how much of that gap is **excluding horse** (9 of 12 rejections in my run) and treats `old`'s `engaged` count cleanly, when `Command._company`'s `fighting` threshold (`>0.3 * up`) lets already-engaged companies pass as "idle" (`0.0 s` trip times).
- **The brief / `codex-assessment.md` framing of `counts`:** Fixing `counts` in `Captains` makes `_left()` mathematically honest, **not** necessarily better-winning — without a better fallback for passive `hold`/`guard` companies, refusing a doomed rescue can leave a healthy guard idle (as in `hammer` vs `wall` s1).
- **Swapping on a hard-pressed warning (`relieve_warn`)** is NOT generally superior to reinforcing: it helps same-role sword attrition (3/6 vs 0/6) and **actively hurts** mixed shield-wall + sword-reserve (3/6 vs 6/6).

## 5. How much should a captain do? & Two smallest changes worth building

**Captain scope (READ `fight/captains.gd:20-60`, `fight/order_hand.gd:173-188`, `fight/order_sight.gd:152`).** Explicit `Hold`, `guard`, `fall_back`, `skirmish`, and drawn lines (`width > 0` or `stand: true`, `then == ""`) are already kept (`bound = "hold"|"line"`). One ambiguity to resolve in play: F2 right-click ground (`order_hand.gd:176`) sets `keep: true` with no `width`/`stand`, so the captain takes over upon arrival (`bound = "move"`). Keep that boundary clear: a captain should act only after arrival or on `place`, never break an explicit `Hold`/drawn line, and never swap a player's companies on his own.

**Smallest changes worth building:**
1. **Sync `General` and `Captains` rescue math (fix 3 bugs, ~10 lines):**
   - Update `counts` inside `Captains._think` (or share a small helper with `General._think`).
   - Replace `RUNNER = 2.0` with `game.command._ride(team, [o.name])` (drops runner error from 0.80 s to 0.27 s) and skip dead kinds (`o.kinds[k] == 0`) in `_walk()`.
   - Flip `met` when `bows` are in melee too (`(foot + bows)` or `any(c.fighting)` excluding shooting-only), so a `careful` general's `screen` doesn't stand 6.3 m from dying archers.
   - *Changes for player:* Smarter, consistent computer rescues and captain help that doesn't freeze archers' guards. *Proved wrong if:* paired tests show more wasted marches (`a_t >= brk`) or worse win rates across ≥40 battles.
2. **Make `relieve` decision role-aware, not stamina-gated (later, behind a switch for `General` only):**
   - Test swapping only when `tired` and `fresh` are **comparable melee roles** (`fresh` block/hp >= `tired` or same class, and `fresh.men >= tired.men * 0.6`), triggered by losing (`mood in TROUBLE` or `men < 0.75 * of`) rather than `breath == "spent"` (`< 0.35`). Never auto-relieve a player's companies.
   - *Changes for player:* Computer armies visibly cycle damaged sword lines instead of feeding companies piecemeal, without pulling shield walls off the front. *Proved wrong if:* `General` loses more battles or triggers `dead=[1,0]`-style routs in mixed shield/sword matchups.

## 6. What stays unknown

- Only 99 headless battles ran (36 `gen`, 24 `cap`, 36 `swap`, 2 `snap`, 1 smoke); no human played any change, and no `--keep-front`/`--arrive-together`/`--give-ground` interactions with `_help` or `relieve` were tested.
- `gen` had 18 paired runs (not 36 like `PLAN.md`), so `new` vs `old` win rates (11/18 vs 10/18) do not establish a strength difference.
- `Command._relieve` with `red_sword` won 3/6 at `warn_t`, but whether it still wins when the reserve is slightly further back or arrives 2–3 s later was not tested.
- Why `screen` stayed at `engaged > 1` while `Command._company` reported `fighting = false` for `o` was verified in code (`busy > up * 0.3`), but how often that misclassifies engaged companies across all battles was not measured separately.
- Local CLI switches (`--old-help`, `--trace-help`, `--cap-counts`) remain in this worktree's `fight/general.gd` and `fight/captains.gd` (all off by default, uncommitted).
