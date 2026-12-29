# Deep Dive 5: Pre-Battle Opening, Building Works & Camera Moves

Deployment scenes, animated building and digging, time-lapse walls, camera pans, duration, and skipping.

Source tags: `OFFICIAL` | `DEVELOPER` | `PLAYER REPORT` | `INFERRED`.

---

## 1. How comparable games handle the opening & construction

| Game | Pre-battle / Construction Scene | Camera | Duration & Skip | Source |
| --- | --- | --- | --- | --- |
| **Total War** (*Medieval II – Warhammer III*) | Deployment phase lets player place units and deployables (e.g. sharpened stakes in *Medieval II*). Clicking *Start Battle* sometimes triggers a short establishing sweep before freeing the RTS camera. | Wide panoramic sweep across the two facing armies, lowering toward center line. | Short (2–5 s); free camera toggle / skip directly into command. | [Medieval II manual (Feral Interactive)](https://www.feralinteractive.com/en/manual/medieval2/latest/steam/) (`OFFICIAL`) + player search summaries (`PLAYER REPORT`). |
| **Stronghold** | Live construction with workers walking, digging moats, raising stone walls block-by-block with dust puffs and hammering audio. | Player-controlled; players often watch their castle go up in fast-forward. | Variable / player-paced; fast-forward speed key available. | Search summaries (`PLAYER REPORT`; manual PDF failed redirect check). |
| **Age of Empires IV** | Animated wooden scaffolding rising sequentially around buildings, dust clouds, worker hammering cycles, crisp completion thud. | Free RTS camera. | Real-time (or fast-forwarded in replays/timelapses). | Search summaries (`PLAYER REPORT`). |
| **Manor Lords** | Organic gridless construction — timber beams/frames appearing stage by stage, dirt foundation cleared first, builders carrying logs. | Free camera; community loves recording slow-pan timelapses. | Real-time paced by economy. | Search summaries (`PLAYER REPORT`). |
| **Bad North** | Instant diorama arrival — island zooms cleanly in, Viking boats emerge from fog on the horizon so threat direction is obvious within 2 seconds. | Smooth establishing zoom onto the island, hands control immediately. | ~1–2 s; zero wasted time. | [Bad North team page](https://www.badnorth.com/team) (`DEVELOPER`) + search summaries. |
| **Towers (current code — `fight/raising.gd`)** | **Already built!** Men stand at the works while temporary display geometry animates: **stakes** tilt up from flat ground and hammer down (`drive`), **ditches** rise smoothly from turf height (`CUSTOM0.x` shader), **stone walls/towers/gates** build in **13 stepped courses** (`floorf(progress * 13.0)` shader discard), **rams/belfries** assemble frame → roof/wheels → draped hides → flags, up to **8 nearby soldiers** swing overhead working poses, with dust puffs & pitched wood/clang foley. | **`_frame_works()`** (`raising.gd:345-363`): smooth linear camera pan across `_engine_bounds` (siege) or `_work_bounds` (field works) via `RenderingServer.camera_set_transform()`, leaving the real camera node free to restore on skip! | **`FULL := 3.9 s`** (`BUSY := 2.85 s` on >9 pieces, >100 stakes, or low quality). **Skips immediately** on any key, mouse press (LMB/RMB/MMB), or screen touch (`_input()`, line 417). | Direct read of `fight/raising.gd` (`INFERRED` / code audit). |

---

## 2. What makes a pre-battle time-lapse feel great vs annoying

1. **Hit the 3–5 second sweet spot:**
   - Less than 2 s feels like a pop-in glitch.
   - More than 6–8 s makes players hit `Space` immediately on battle #2.
   - Towers' `3.9 s` / `2.85 s` duration (`raising.gd:5-6`) is **spot-on**.
2. **Stagger left-to-right so the eye reads motion:**
   - Towers already computes `across := (p.x - left) / (right - left)` (`raising.gd:74-75`) so stakes and walls ripple across the field instead of popping up all at once — great touch!
3. **Show distinct material stages, not just uniform scaling:**
   - Scaling a wall vertically (`scale.y`) looks cheap and stretches textures.
   - **Stepped masonry courses** (Towers already does 13 courses via fragment discard!), **timber-frame-then-roof-then-hides** for siege engines (Towers already does this!), and **laid-flat-then-tilted-then-driven-down** stakes (`raising.gd:173-179`) read unmistakably as *sped-up building*.
4. **Always let players see *both* the builders and the approaching threat:**
   - Owner asked: *"I want men to form up and build or dig the works before battle with a panning camera, walls sped up."*
   - Right now, `raising.gd:358-360` looks at `_work_bounds` from a fixed offset `Vector3(0.72, 0.67, lerpf(-0.34, -0.24, progress)) * distance`. That sweep is quite subtle (`-0.34` → `-0.24`, only `0.10` of distance!).
   - **Easy upgrade:** Widen the pan arc slightly (e.g. `lerpf(-0.45, 0.35, progress)` with subtle ease-in-out and slightly lower pitch so the silhouette of workers hammering stakes and walls rising pops against the sky).
5. **Confirm men visibly march into place during the opening:**
   - Right now `raising.gd` picks up to `8` (`4` when busy) idle nearby foot soldiers to swing hammers/spades (`_choose_worker`, line 294). Adding a small **dust kick** under their feet and subtle soil particles where `action == "dig"` sells "digging the trench" immediately.
6. **Zero-friction skip signal:**
   - Towers already skips on any key/click/touch (`_input()`, line 417) — great! Add a tiny, low-alpha bottom-right caption (`"Click or press any key to skip"`) that vanishes on finish so first-time players know they are in control.
7. **Don't break manual camera:**
   - Towers uses `RenderingServer.camera_set_transform()` and restores cleanly on `_restore_camera()`, **and** guards `if camera and not camera.manual:` (`raising.gd:321`). Keep that guarantee — players hate losing camera control.
