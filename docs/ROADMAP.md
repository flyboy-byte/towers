# Towers roadmap

[PLAN.md](../PLAN.md) sets the direction. The owner lifted the no-gameplay gate on **2026-12-26** and a first playable build is live in `game/` (`e240cf9`). Earlier Phase 0 queues live in the [archive](archive/phase0.md).

## Foundation queue

Use one ID per contribution. An unchecked box means the work or maintainer sign-off is still open.

- [ ] **F-01 · Linux baseline** — [report ready](evidence/F-01.md). Stock Legiomachia builds, runs offline and repeats headlessly on Linux.
- [ ] **F-02 · Spectator and placement review** — **next missing evidence.** Needs a real graphical session. Watch a clash on real hardware using [battle experience](BATTLE_EXPERIENCE.md) and write `docs/evidence/F-02.md`.
- [ ] **F-03 · Distribution audit** — [report ready](evidence/F-03.md). MIT code, no Steam runtime. Inline GitHub logo removed from `game/index.html` and `game/public/THIRD_PARTY_NOTICES.txt` added; verbatim `three/LICENSE` still needs copying before external redistribution.
- [ ] **F-04 · Command fairness** — [report](evidence/F-04.md) and [control follow-up](evidence/F-04-control.md) ready. Mirrored live trial and fixed-step host sim remain open.
- [ ] **F-05 · Focused comparison** — only run if F-02 reveals a defect in Legiomachia that warrants checking a competing demo from [STACK.md](STACK.md).
- [ ] **F-06 · Decision review** — [001-foundation.md](decisions/001-foundation.md) remains proposed until the owner records the decision after F-02.

## Playable backlog

Follow-ups from the first playable (`e240cf9`):

- **Era-independent general groups** — `game/src/general/general.js` currently hardcodes `europe-mid` unit IDs.
- **Live LAN & MCP playtest** — two real seats (friend link + `claude mcp add`) playing a full match and rematch.
- **Host-authoritative fixed step** — browser currently steps by frame time; move authority to fixed-step if competitive fairness is needed.
- **Split `manual` ownership vs autonomy** — let owned regiments keep defensive/evacuation reactions ([F-04 follow-up](evidence/F-04-control.md)).
- **Draft & place** — equal-budget army selection before Start.

Older T-01–T-15 ideas remain available in `git show e240cf9:docs/ROADMAP.md` (see [Phase 0 archive](archive/phase0.md)).
