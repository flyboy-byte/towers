# Towers roadmap

> Archived 2026-12-27. Queue for the older browser game; open leftovers are in [the backlog](../BACKLOG.md#11-left-from-before-the-audits).

[PLAN.md](../../PLAN.md) sets the direction: `fight/` is the main game now. The queue below is about the older browser game and is parked. The owner lifted the Phase 0 no-gameplay gate on **2026-12-26**. Earlier Phase 0 queues live in [docs/archive/phase0.md](phase0.md).

## Shipped in playable (`game/` + `arena/warroom.py`)

- Start screen with 12 preset generals (`anvil`, `hammer`, plus 10 personalities in `c1c71df`), army setup presets (balanced, horse, foot, bows — `34efc46`), and battlefield picker (open field, Crestline Ridge, Twin Fords — `b61e6a4`, `bdeb391`, `ce48f24`).
- Desktop app and installer (`game/install.sh` — `9b253fb`, `ad390c4`).
- Wing captain seats (`red-`/`blue-` `{left,centre,right}`) with filtered sight, general override, `wait_for_news`, per-seat rate limits, and [agent guide](../PLAY_WITH_AGENTS.md) (`8776c2f`, `784b974`, `11fc115`, `a31bd3e`).
- Gore & physics pieces with toggle (`3084bec`), story-following spectator camera (`4ecd509`), procedural battle audio with order horns (`d9d6f1b`).
- F-03 trademark cleanup: inline GitHub logo removed and `game/public/THIRD_PARTY_NOTICES.txt` added (`156674b`).

## Foundation queue

Use one ID per contribution. An unchecked box means the work or maintainer sign-off is still open.

- [ ] **F-01 · Linux baseline** — [report ready](../evidence/F-01.md). Stock Legiomachia builds, runs offline and repeats headlessly on Linux.
- [ ] **F-02 · Spectator and placement review** — **next missing visual evidence.** Needs a real graphical session. Watch a clash on real hardware using [battle experience](BATTLE_EXPERIENCE.md) and write `docs/evidence/F-02.md`.
- [ ] **F-03 · Distribution audit** — [report ready](../evidence/F-03.md). Verbatim `node_modules/three/LICENSE` still needs appending to `game/public/THIRD_PARTY_NOTICES.txt` before external redistribution.
- [ ] **F-04 · Command fairness** — [report](../evidence/F-04.md) and [control follow-up](../evidence/F-04-control.md) ready. Mirrored live trial and fixed-step host sim remain open.
- [ ] **F-05 · Focused comparison** — only run if F-02 reveals a defect in Legiomachia that warrants checking a competing demo from [STACK.md](STACK.md).
- [ ] **F-06 · Decision review** — [001-foundation.md](001-foundation.md) remains proposed until the owner records the decision after F-02.

## Next backlog

- **Go headless battle core** — Claude's track (fixed 60 Hz deterministic core beside JS).
- **Live LAN & MCP playtest** — two real seats (friend link + `claude mcp add`) playing a full match and rematch.
- **Wire optional hooks** — gore checkbox, `sound.playOrderHorn`, `rig.notifyEvent`/`onModeChange`, and the 10 new preset generals in `lobby.js` if not already hooked.
- **Split `manual` ownership vs autonomy** — let owned regiments keep defensive/evacuation reactions ([F-04 follow-up](../evidence/F-04-control.md)).
- **Draft & place** — equal-budget army selection before Start.
- **Balance** — tune win rates across the 12 preset generals and army presets.
