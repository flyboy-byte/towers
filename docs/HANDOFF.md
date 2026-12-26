# Towers · handoff

2026-12-26 · Snapshot after `ad390c4`. The playable game lives in `game/` (fork of Legiomachia, MIT) with the war room host in `arena/warroom.py` and desktop launcher in `game/install.sh`. Older Phase 0 notes live in [docs/archive/phase0.md](archive/phase0.md).

## Newest: the Godot fight (`fight/`)

`fight/run.sh` plays a 50 v 50 close up: soldiers with elbows, nerves and stamina, formed shield walls, cavalry, a camera that cuts to the action, and armies any AI can write and command as JSON ([fight/README.md](../fight/README.md)). It is a separate prototype with its own rules, not yet connected to the war room. **Owner's open decision:** which of `fight/` and `game/` gets the investment. Unchecked: how it feels in motion, sound, and balance beyond the sample armies.

## What runs today

- **Battle game:** `game/play.sh` (or `game/install.sh` for desktop app). Pick a general (12 JSON plans in `game/public/plans/`), army preset (balanced, horse, foot, bows), and battlefield (open field, Crestline Ridge, Twin Fords — [docs/MAPS.md](MAPS.md)).
- **MCP & wing captains:** `arena/warroom.py` exposes general seats (`red`, `blue`) and optional wing captains (`<side>-{left,centre,right}`), `wait_for_news`, general override, rate limits, and strict `Bearer` auth. Setup guide: [docs/PLAY_WITH_AGENTS.md](PLAY_WITH_AGENTS.md).
- **Presentation tracks pushed:** pooled gore/dropped gear + toggle (`3084bec`), story-following camera (`4ecd509`), procedural audio + order horns (`d9d6f1b`).
- **Grid-v1 reference:** preserved in `arena/` with docs in [docs/GRID_ARENA.md](GRID_ARENA.md) and its own tests.
- **Active split:** Claude owns soldiers, army setup, fairness, UI/desktop app, and Go core; Antigravity owns MCP/captains/protections/gore/camera/audio/plans/docs; second Gemini owns maps.

## Still open

1. **F-02 (needs a real screen):** Watch a real clash on GPU and write `docs/evidence/F-02.md`.
2. **Real LAN + browser playtest:** Exercise two seats over LAN, real WebGL FPS at 500 men, browser Web Audio balance, and general win-rate balance.
3. **Host-side fairness & Go core:** Browser currently runs variable-step (`dt`) with omniscient state; `r.manual = true` disables some autonomous regiment moves ([F-04-control.md](evidence/F-04-control.md)). Claude is building a native Go headless core.
4. **License bundle:** Append verbatim `node_modules/three/LICENSE` into `game/public/THIRD_PARTY_NOTICES.txt` before external redistribution.
5. **Formal decision:** [docs/decisions/001-foundation.md](decisions/001-foundation.md) remains `proposed` pending F-02.

## Leaving the next handoff

Cite the exact commit, separate RAN / READ / INFERRED / UNCHECKED honestly, and keep it short.
