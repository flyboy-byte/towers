# Towers · Creative Game Design (`gem-design`)

**Answer first:** Towers already has the bones of a great story machine—feigned flight, standard bearers, prisoners you can rescue mid-battle, remembered heroes, a rival series, and 8 tactical maps—but **hides almost all of it** behind flat-meadow tests, silent AI-vs-AI fights, and battles that grind to the last corpse. The single highest-effect change to build tomorrow is **a real army break + ending beat** (the `--army-breaks` switch built and tested here cut mop-up in 8/8 battles and flipped 0/8 winners, paired with distinct win/loss audio and a spectator turning point). Next: **surface the hidden stories already in the code**—feigned flight, banners, mid-battle Accord/rescues, and surviving named heroes across a 3-battle rivalry.

---

## What I disagree with (and the evidence)

1. **"Waiting always beats attacking" is partly a meadow artifact.** (`RAN`)
   The strategic-depth audit only tested `meadow`, where the river and bridge sit *outside* the arena (`world.gd:127-134`, `_stream_base_z = edge + 12.0`). Running the same `d_p_wait` vs `d_p_charge` (54 men, `--captains`, seeds 1–2, both colours, 4 battles/map):
   ```
   .probe/battle godot --headless --path $PWD/fight --fixed-fps 30 -- --quick --captains --map=<MAP> --seed=<S> <A> <B>
   ```
   `ridge` 4/4, `village` 4/4, `hillfort` 4/4, `sunken_road` 4/4, `meadow` 3/4, `ford` 3/4, `wood` 3/4—**but `bridge` 0/4 (`p_charge` won all 4).** On `bridge`, seizing the single stone crossing beat waiting. Checked raw `bridge` seed 1: red wait lost `how=field left=33 dead=[35,15] t=83`, blue wait lost `how=field left=14 dead=[34,36] t=153`. Checked raw `meadow` seed 1 red wait: `p_charge` won `left=15 dead=[46,32] t=99` (contradicting the audit's 24/24, likely seed/army/commit difference). *Caveat:* 4 battles/map is small; my first regex misread `left=` as `t=` and was discarded after inspecting raw lines.
   **Design lesson:** before bending combat numbers to punish waiting, give the player **ground that pays immediately** (bridges, crests, woods)—it already flips the meta on `bridge`.

2. **Deception already works—the audit just confounded it.** (`RAN`)
   `docs/audit/2026-12-31-strategic-depth.md:30` dismissed `feign` because 3/4 of the army also held back. Isolating `feign` in two identical 54-man armies (`scratch/bait_hold.json` vs `scratch/bait_feign.json`; only difference: `shields` trigger `feign` at `enemy_within: 6`), seeds 1–3, both colours vs `d_p_charge`:
   - `bait_hold` (no feign): **4/6 wins** (winning `left`: 8, 6, 23, 19; mean **14.0**; `t=` 93–147 s).
   - `bait_feign` (with feign): **6/6 wins** (`left`: 28, 41, 24, 31, 33, 25; mean **30.3**; `t=` 70–131 s, incl. 1 `surrender`).
   *Caveat:* n=6 per arm is small, not final proof—but feigned flight clearly deserves spotlighting, not shelving.

3. **We are building polish for features spectators never see.** (`READ`)
   - **Spectators get no turning point:** `herald.gd:27` skips `_check_turning_point` unless `game.reins != null`. Watching two AIs never names *why* the fight turned.
   - **Same mournful horn for win and loss:** `sound.gd:404-406` calls `play("surrender", Vector3.ZERO)` on every `is_over` regardless of winner.
   - **Accord is invisible in quick duels:** `accord.gd:18` defaults `unasked := ""`, so all 730 lines of medic tents, quarter, prisoners, and mid-battle rescues (plus `camera.gd:283` rescue shot and `chronicle.gd:85` log) never fire without a war room.
   - **Only 7 of 24 ready armies carry a `standard`** (`rg -l '"standard"' fight/armies/`), even though `combat.gd:346-351` already emits `banner_down` and drops morale by `-0.22*(1.2-nerve)` across 14 m, and `heroes.gd:40` celebrates a standard bearer holding out.
   - **Heroes vanish between battles:** `chronicle.gd:479` displays `Heroes.pick` on the end screen, but `fight_campaign.gd:109-118` sends only `u.kind` counts (`left[side][u.kind] += 1`), throwing away every survivor's name and deed.

4. **Challenging our assumptions in `PLAN.md` / `DIRECTIONS.md`.** (`INFERRED`)
   - *Nobody will care about* micro-tuning `+0.05` line-holding odds on an empty meadow if the battle still ends with 35 s of zombie mop-up and a falling surrender horn.
   - *Missing from every good battle story:* **initiative** (a cost to sitting still—e.g. a crossing/crest or free bow fire), **irreversible loss** (a banner falling or named veteran dying), **a climax** (the rout), and **continuity** (a rival who remembers last round).

---

## Offline experiment run in this worktree (`--army-breaks`, `RAN`)

Edited `fight/fight_soldier.gd` (+11/-2 lines, **off by default**; `--army-breaks` flag). When `up[team] <= began[team] * 0.30` and outnumbered 2:1 (outside siege and lull), ordinary men (not `SWORN`) take `-0.45` morale goal, can waver with `foes == 0`, and actually run off the edge (`_has_cause`). No damage bonuses, no forced surrender. Determinism check: `p_wait_vs_charge_s1` OFF reproduced exact `dead=[46,32] t=99` from before the edit.

| Matchup (paired, `--captains`) | Winner | `t` OFF → ON | Dead OFF → ON (both sides) |
| --- | --- | --- | --- |
| `p_wait_vs_charge_s1` (meadow) | SAME (`p_charge`) | 99 → **70 s** (−29) | 78 → **70** (46/32 → 41/29) |
| `p_wait_vs_charge_s2` (meadow) | SAME (`p_wait`) | 63 → **50 s** (−13) | 43 → **39** (9/34 → 9/30) |
| `bridge_s1` (bridge) | SAME (`p_charge`) | 83 → **78 s** (−5) | 50 → **43** (35/15 → 29/14) |
| `crossing_s1415` (`--general=both`, ford) | SAME (`Warden Edric`) | 216 → **194 s** (−22) | 189 → **171** (93/96 → 87/84) |
| `hidden_vs_wall_s1` (`--general=both`) | SAME (`Lady Ysolde`) | 114 → **112 s** (−2) | 42 → **39** (29/13 → 26/13) |
| `hammer_vs_wall_s2` (`--general=both`) | SAME (`Lady Ysolde`) | 87 → **72 s** (−15) | 37 → **26** (29/8 → 19/7) |
| `arrows_vs_warband_s1` (`--general=both`) | SAME (`Lord Fenwick`) | 48 → **46 s** (−2) | 46 → **42** (12/34 → 11/31) |
| `feign_vs_charge_s1` (meadow) | SAME (`bait_feign`) | 70 → **58 s** (−12) | 61 → **52** (24/37 → 21/31) |

**Result:** **0/8 winner flips**, **faster in 8/8** (−100 s of mop-up total, median −12.5 s), **64 fewer dead across 8 battles** (survivors who ran instead of dying, setting up ransom/continuity/prisoners). *Why `how=field` stayed:* ordinary men ran off the map edge while sworn men stood—a true physical rout.

---

## Five ranked small experiments (using what already exists)

1. **Let beaten armies break + proper ending beat** *(build tomorrow)*
   - *Change:* Turn on `--army-breaks` (tuned after play), split win/loss end horn in `sound.gd:406`, hold 4 s on cheering survivors before opening `chronicle.gd`, and call `_check_turning_point` for spectators (`herald.gd:27`).
   - *Player decides:* push to finish a rout, rally/save runners, or fight on with sworn men. *Watcher sees:* a real climax (line breaks, rout, chase, cheering winners) instead of mop-up.
   - *Size:* ~60 lines across `fight_soldier.gd`, `sound.gd`, `herald.gd`, `fight_verdict.gd`.
   - *Fails if:* comebacks disappear (test >20 seeds: winner flips should stay ~0%), or a player watches 30 s left wanting to fight it out.

2. **Make `accord` live in quick AI-vs-AI & duels (opt-in default: `quarter,tent`)** *(build second)*
   - *Change:* Flip `accord.unasked` or lobby preset to `quarter,tent` for default quick duels so medic tents, kneeling prisoners, and mid-battle rescues (`camera.gd:283`) actually happen.
   - *Player decides:* break a flank to free your prisoners, or protect wounded limping to the tent. *Watcher sees:* sparing, captivity, and rescues instead of pure slaughter.
   - *Size:* <15 lines (+ balance check on surrender count).
   - *Fails if:* prisoners clutter the field, slow frames, or end fights confusingly via early mass surrender.

3. **One banner per army you'd hate to lose (and a banner-down beat)**
   - *Change:* Ensure every ready army (or army generator) has a named `standard` bearer (only 7/24 do now); show a tiny persistent name/flag over him and announce when he dies or holds past 50% losses (`combat.gd:346`, `heroes.gd:40`).
   - *Player decides:* risk the banner to steady a cracking wing, or target theirs to shatter nerve. *Watcher sees:* a visible heart of the army falling and men reeling.
   - *Size:* data in `fight/armies/*.json` + ~25 lines display/callout.
   - *Fails if:* players ignore him, sniping the banner becomes a boring one-trick win, or it adds HUD clutter.

4. **Name the feint when it springs (deception made readable)**
   - *Change:* When a `feigning()` company turns and charges pursuers (`fight_soldier.gd:437`), emit one caption + short camera beat ("Feigned flight! They turn!"). Same for a watchful general catching it (`general.gd:165`).
   - *Player decides:* chase the runners or hold the trap; risk feigning with your own wings. *Watcher sees:* a clever bluff paid off in real time.
   - *Size:* ~20 lines across `fight_soldier.gd` and `herald.gd`.
   - *Fails if:* captions spam on partial turns or players still can't tell feigned flight from real panic without reading text.

5. **Carry 1–2 remembered heroes + one true line into the next round of `Rivalry` / wars**
   - *Change:* Pass `Heroes.pick` names/deeds through `rivalry.gd` and `fight_campaign.gd:109` (no stat bonuses—only name + deed line at reveal: *"Alden returns—he held the standard last time"*), plus one chronicle sentence from the rival (*"Your riders got round my bows last time"*).
   - *Player decides:* protect or avenge a survivor you recognize. *Watcher sees:* a three-battle arc instead of three strangers.
   - *Size:* ~50 lines across `rivalry.gd`, `duel.gd`, `fight_campaign.gd`.
   - *Fails if:* nobody mentions or protects the named man, or the reveal text slows down rematch speed.

---

## What stays unknown
- **Human play feel:** zero human playtests, zero audio listening, zero rendered screenshots checked; `--army-breaks` could feel abrupt or awesome in real time (threshold `0.30` and `2:1` are untuned).
- **Large samples & other armies:** terrain check was 4 battles/map (32 total); feign check was 6/arm (12 total); `--army-breaks` was 8 paired battles (16 total). Total Godot runs: **64/150**.
- **Whether the 30–35% threshold kills real comebacks** from behind against human commanders (needs 20+ close seeds + `back.gd` check before turning on by default).
- **Whether `ridge`/`hillfort`/`wood` change with `--general=both`** (not tested; only `d_p_wait` vs `d_p_charge` ran on 8 maps).
