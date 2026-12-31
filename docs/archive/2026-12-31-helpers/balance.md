# Strategic balance: why waiting still beats attacking (gem-balance)

**Answer:** `--keep-front --arrive-together` already cut **44%** of the casualty gap (`+27.8` to `+15.7` dead, attacker `1/12 → 2/12`). The remaining gap is **not** foot fatigue (`0.4–2%` difference, zero effect when disabled) and **not** the meadow height bowl (`0.8` men). It is **four separate physical causes** that stack, plus a **real attacker win** we already have: concentrating mass on the weak flank (`atk_hammer_go`) beat `full_wait8` **4 of 4** (`27.8 v 53.0` dead, same 54 men).

---

## 1. One-factor-at-a-time breakdown (144 logged battles + traces)

Command pattern: `.probe/battle godot --headless --path $PWD/fight --fixed-fps 30 --script $PWD/.probe/exp/diag.gd -- --quick --map=meadow --seed=S --captains [--keep-front --arrive-together ...] RED.json BLUE.json` (both colours swapped; `results.jsonl` has all 144 runs; zero red/blue bias: **60 of 120** red wins across Stage 1–2).

| Test (all `--captains`; flags below) | Attacker wins | Dead atk v def | Gap | Key measured cause |
| --- | ---: | ---: | ---: | --- |
| `base_off` (no flags, 54v54) **RAN** | 1 / 12 | 51.8 v 24.0 | **+27.8** | Staggered foot + riders + bows + ducking + pure melee |
| `base_both` (`--keep-front --arrive-together`) **RAN** | 2 / 12 | 49.8 v 34.2 | **+15.7** | **−12.1 men** (44%) from level foot lines |
| `nobows` (no archers, riders on) **RAN** | 1 / 8 | 44.2 v 23.8 | +20.5 | Riders alone still crush attacker 7–1 |
| `nb_rd5` (no archers, atk riders held 5 s) **RAN** | 0 / 6 | 45.0 v 23.0 | +22.0 | Still arrived 1.8 s early (`15.3 s` v `t0=17.1 s`) |
| `noriders` (no riders, archers on) **RAN** | 1 / 8 | 46.4 v 29.1 | +17.2 | Level contact (`e2` 30.6 v 30.1); bows decide |
| `nr_noduck` (`--no-duck`) **RAN** | 1 / 6 | 42.3 v 30.2 | +12.2 | **−5.0 men**; atk bow dmg +10s jumped `169 → 246` (+46%) |
| `infonly` (no bows, no riders) **RAN** | 3 / 8 | 36.5 v 27.1 | **+9.4** | Closest base fight; `sword` still −100 dmg at +5 s |
| `inf_adv_wait` (`advance` v `wait8`, inf only) **RAN** | 1 / 8 | 36.6 v 19.0 | +17.6 | Walking in formation loses *harder* than charging |
| `pure_sw` (24v24 swords) **RAN** | 2 / 8 | 19.9 v 10.6 | +9.2 | `stam0` 0.911 v 0.980; `e5` 16.6 v 18.4 |
| `psw_stam` (24v24 swords, `INF_STAM=1`) **RAN** | 1 / 6 | 20.8 v 9.8 | +11.0 | **Stamina = 0%** of the gap |
| `sw1` (12v12 single-rank swords) **RAN** | 0 / 8 | 11.0 v 2.6 | +8.4 | Charging line narrows `13.8 → 11.6 m`; `wait`: 1–5 v 0 |
| `pure_sh` (24v24 shields, no rush) **RAN** | 1 / 8 | 20.0 v 5.2 | +14.8 | `stam0` 1.000 v 0.999; `e2` 12.1 v 12.0 |
| `psh_flat` (`--flat-ground`) **RAN** | 1 / 6 | 19.2 v 5.2 | +14.0 | Meadow bowl height (`±0.08 m`) = only **0.8** men |
| `psh_norel` (`--no-reliefs`) **RAN** | 2 / 4 | 13.8 v 12.0 | +1.8 | Small sample; at +10 s `wait8` still led `319 v 270` (+18%) |
| `pure_sp` (24v24 spears) **RAN** | 3 / 8 | 16.6 v 15.2 | +1.4 | Nearly even (note: 7/8 red wins; small sample) |
| `psh_hold` (`charge` v permanent `hold`) **RAN** | **2 / 2** | 4.5 v 22.5 | **−18.0** | Standing forever loses; it is `hold → charge@8m` that wins |
| `full_all` (all 5 off + rd5 + advbow) **RAN** | 1 / 4 | 48.0 v 38.0 | +10.0 | **−5.7** off `base_both`, **−17.8** off `base_off` |

### The four causes that actually explain the gap
1. **Foot stagger (fixed by `--keep-front --arrive-together`, ~44% of the casualty gap).** `base_off → base_both` cut dead-gap from `+27.8` to `+15.7` and aligned `shields`/`left`/`right`/`spears` within `~0.9 s` (`noriders`: within `0.1 s`). **RAN.**
2. **Riders are excluded from `--arrive-together` (`fight/fight_soldier.gd:74`).** `_ahead()` explicitly skips `u.mounted`. On `base_both`, attacker riders still arrived at **`10.9 s` — 5–6 s ahead of their own foot (`16.1–17.0 s`) and 4.2 s ahead of defender riders (`15.1 s`)** — hitting healthy holding swords alone (`horse` stamina `0.705 v 0.976`), taking `steady` counter-blows (`fight/combat.gd:262`), and scoring **0.4 charge kills** at +10 s (`1.4` at end). Defender riders arrived right as infantry clashed, scoring **2.6 kills** at +10 s (**`7.2` at end — 5.1× more!**). **Even delaying attacker riders 5 s (`nb_rd5`) still left them 1.8 s early.** **RAN + READ.**
3. **Bow range + `ducks()` asymmetry (`fight/care.gd:261`, `fight/combat.gd:543`, `fight/fight_soldier.gd:524`).** Because `charge` archers stop at `near = 32.3 m` (`0.85 × 38`), attacker bows sit **29.7 m** from the fight while defender bows sit **18.9 m** away (`14.8 m` in `noriders`). Meanwhile defenders crouch behind shields (`duck_s`: `56.7 v 0` in `base_both`; `284.7 v 0` in `noriders`). Disabling ducking (`--no-duck`) raised attacker bow damage +46% (`169 → 246`) and cut `noriders`'s gap from `+17.2` to `+12.2`; the remaining `246 v 313` is pure bow distance. **RAN + READ.**
4. **Pure infantry `charge` vs `hold → charge@8m` (+13% to +18% damage at +5–10 s).** Even with zero bows, zero riders, zero stamina loss, flat ground, and no reliefs, `wait8` beat `charge` in every melee-only +10 s snapshot: `psh_flat` (`333 v 294`, +13.3%), `psh_norel` (`319 v 270`, +18.1%), `psw_stam` (`1308 v 1150`, +13.7%), `infonly` (`729 v 629`, +15.9% at +5 s), `sw1` (`812 v 594`, +36.7%).
   - In `sw1`, the charging line **pinched** from `13.8 m → 11.6 m` (`aim = e.position - u.position`), putting 1–5 men in `wait` while the defender fought 12-wide, and `Tricks._reliefs()` (`fight/tricks.gd:416`) then pulled **both hurt and fresh men** out into `state = "form"` (`shift=true`). **RAN + READ.**
   - In `pure_sh` (`trace_blk.gd`, `trace_atk.gd`, `who_first.gd`), the defender entered melee more compact (`depth 2.0 m v 3.9 m` at `t=22`, `wall 23 v 18`), struck earlier on both colours (`20.90` on B, `20.97` on A), and took **16–17% fewer unblocked hits** (`32 v 38` on A, `25 v 30` on B), while the 2nd rank targeting through the 1st pushed `e.attackers` to `3–5` (slashing block chance from `0.90` toward `0.35`, `fight/combat.gd:139`). Adding `--cover` (`at_him(e)` instead of `e.attackers`) tied `hit_n` on B (`18 v 18`). **RAN + READ.** *(Note: `psh_mirror` shows a shield-wall mirror still ends `23v3` / `1v22` once one wall cracks.)*

*(Minor, ruled out: **foot stamina** had 0 effect in `psw_stam`; **meadow bowl** — `World.ground(0, ±16) = +0.281 m` vs `z=0: 0.000 m` — cost only 0.8 men in `psh_flat`.)*

---

## 2. Credible attacking plans (same 54 men unless noted, `--keep-front --arrive-together`)

| Plan vs `full_wait8` | Atk wins | Dead atk v def | Time | Why |
| --- | ---: | ---: | ---: | --- |
| `atk_hammer_go` (both swords + riders on weak flank; shields/spears/bows advance) **RAN** | **4 / 4** | **27.8 v 53.0** | 57–77 s | 20 swords + 6 riders break `left` at 27–30 s; `spears` meet enemy riders instead of swords |
| `atk_double_envelop` (shields/spears/bows hold; swords & riders wide) **RAN** | **2 / 4** | 49.8 v 45.5 | 141–197 s | Was `0/16` in the strategic-depth audit; `--keep-front` lets the pin hold |
| `atk_pin_bows` (foot advance; riders wide to bows) **RAN** | 1 / 4 | 51.2 v 36.0 | 85–180 s | Foot still hits `wait8` head-on with no local mass |
| `atk_bow_trade` (equal budget `1138 v 1136`: −10 swords, +12 archers = 20 bows, hold) **RAN** | 2 / 4 | `A: 5v51.5`, `B: 55v13.5` | `1175 s` / `81 s` | Colour-split bug on `main` (see §4 below) |
| `ridge` / `wood` (`full_charge` v `full_wait8`) **RAN** | 1/2, 0/2 | 46v36.5, 53v19.5 | 65–115 s | Terrain alone does not save a straight frontal charge |

---

## 3. What we disagree with in earlier reports
- **Strategic-depth audit:** "Waiting beats nearly everything, and flanking never beats waiting (`0/16`)." **Disagree.** With `--keep-front --arrive-together`, concentrated mass (`atk_hammer_go`) beat `full_wait8` **4/4** (`27.8 v 53.0`), and double envelopment moved from `0/16` to **2/4**. The audit only tested frontal/split plans on the old crowd rules.
- **Codex assessment:** "Advancing foot, holding horse, and charging together at 10 m still lost; pure-sword stamina matters." **Partly disagree.** In `psw_stam` (`INF_STAM=1`), stamina explained **0%** of pure swords' loss (`2/8 → 1/6`), and `inf_adv` actually lost *worse* than `inf_charge` (`1/8` v `3/8`) — **width pinch during approach** and **`attackers` counting non-striking 2nd rankers** drive the pure-infantry edge.

---

## 4. Plainly broken on `main`
- **`fight/fight_soldier.gd:46` (`if game.combat.quiet == 20.0:`)** broke `atk_bow_trade` by colour (**RAN** with `why_bt.gd`):
  - On `A` (20 bows = Red), arrow hits reset `quiet` before `20.0`, so `full_wait8` **never moved for 1,201 s (20 min)** and died `2 v 52` to arrows.
  - On `B` (20 bows = Blue), `quiet` hit `20.0` at `t=21.0 s`, and because `up[1] = 56 > up[0] = 54`, the rule ordered the **20-archer** army to `advance` into `full_wait8`'s trap, dying `12 v 55` in `80 s`.

---

## 5. Two smallest things worth building (D5: bodies, not bonuses)
1. **Include riders in `--arrive-together` (or give riders a `wait-for-foot` / stay-abreast step) + let `charge` archers keep walking up to effective distance (`14–18 m`, matching `advance`)** (`fight/fight_soldier.gd:74, 524`).
   - *Changes for the player:* An attack lands as one blow (foot, horse, bows) instead of sacrificing riders 5 s early and fighting 10 m farther from own bows.
   - *Proves it wrong:* Attacker `horse charge` kills don't rise from `1.4` toward `~5+`, or `full_charge` v `full_wait8` stays `≤ 2/12`.
2. **Stop charging infantry from pinching in x and stop counting 2nd-rank `wait` men in `attackers` for guard penalty** (keep `u.lane` blend while `d > 2.5 m` in `fight_soldier.gd:675`, and use `combat.at_him(e)` — already written at `combat.gd:149` — or only count `state in ["duel","strike","laststand"]` in `fight_soldier.gd:15`).
   - *Changes for the player:* A formed line keeps its frontage through a short charge instead of bunching behind its center, and a shield bearer's guard is broken only by men actually able to strike him.
   - *Proves it wrong:* `sw1` stays `0/8` with `w` still shrinking `> 1.5 m`, or `psh_flat`/`pure_sw` still give `wait8` `+13%` damage at `+10 s`.

## 6. What stays unknown
- Our `atk_hammer_go` (`4/4`) and `double_env` (`2/4`) used `N = 4` battles each; they need 12–20 seeds and a reactive `General` opponent (not static `full_wait8`) before trusting the win rate.
- Only `full_wait8` (54 men) and single-arm mirrors were tested; we did not test `pike`, `knight`, `crossbow`, or `General.KNOWN` personalities.
- Why `pure_sp` leaned Red (`7/8`) while `psh_norel` leaned Blue (`4/4`) was not isolated (likely small-sample noise; total across Stage 1–2 was `60/120` red).
- Diagnostic CLI flags left in this worktree (`--flat-ground`, `--no-duck`, `--no-reliefs`) are off by default; revert or keep as desired.
