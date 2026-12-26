# Towers · handoff

2026-12-26 · First playable shipped at `e240cf9` on a fork of Legiomachia (`game/`, imported at `e3ee9c5`). Owner lifted the no-gameplay gate on 2026-12-26. Older Phase 0 handoff material is in [docs/archive/phase0.md](archive/phase0.md).

## Where things stand

- **Playable today:** `game/play.sh` builds `game/` and starts `arena/warroom.py`. Two sides pick preset plans or join via friend link / MCP (`claude mcp add`), press **Fight**, watch generals call orders and soldiers react, and get a verdict card. Rematches keep submitted plans.
- **Grid-v1 harness:** still intact in `arena/` with 18 passing tests and optional headless Godot replay viewer.
- **War room security & tests:** bearer prefix is now required on `/api/seat/*`, tokens are 128-bit URL-safe (22 chars for phone links), and `tests/test_warroom.py` covers auth, host-only routes and plan/order limits.
- **F-03 cleanup:** inline GitHub SVG logo replaced in `game/index.html` and `game/public/THIRD_PARTY_NOTICES.txt` added (copied into `game/dist/` on build).

## What is still open

1. **F-02 (needs a real screen):** Nobody has recorded a real GPU visual/FPS review yet. Write `docs/evidence/F-02.md` after watching a medieval field clash.
2. **Real LAN + MCP match:** Exercise two external/local seats end to end and log any usability or timing friction.
3. **Known code gaps:**
   - `game/src/general/general.js` hardcodes `europe-mid` unit IDs.
   - Browser simulation runs variable-step (`dt`) and holds omniscient truth; `r.manual = true` disables some autonomous regiment behaviors ([F-04-control.md](evidence/F-04-control.md)).
   - `--lan` runs plain HTTP (trusted networks only).
   - Verbatim `node_modules/three/LICENSE` should be appended/included before distributing a built bundle externally.
4. **Formal decision:** [docs/decisions/001-foundation.md](decisions/001-foundation.md) is still marked `proposed` pending F-02.

## How to leave the next handoff

Cite the exact commit, what you ran/read/inferred/left unchecked, and leave unchecked roadmap boxes open until accepted by the maintainer. Keep updates short.
