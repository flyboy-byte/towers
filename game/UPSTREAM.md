# Where this came from

Fork of [Legiomachia](https://github.com/reki2000/legiomachia) by reki2000, MIT (see LICENSE), imported at `e3ee9c5ee6f77668c8d168b5ed173b78efbd0406` on 2026-12-26. Left out: upstream workflows, agent instructions and screenshots. Later commits in this folder are Towers changes. `README.md` is upstream's.

## Changes made here (MIT, same as upstream)

- New: `src/general/` (generals, start screen, verdict), `public/plans/`, `public/join.html`, `play.sh`.
- `src/main.js`: start screen hook; default era `europe-mid`, size `S`.
- `src/eras/europe.js`, `src/sim/equipment-looks.js`: brighter team surcoats and shields; men-at-arms and squires carry shields.
- `src/ui/panels.js`: army list starts closed.
- `src/sim/ai/shared.js`: nobody (bar cowards and shirkers) runs before his company has lost a quarter. Upstream bench numbers differ from here on.
- `src/eras/europe.js`: men-at-arms carry spears, so held infantry stop riders.
- `src/render/fx.js`, `bodies.js`: blood stays on the ground.
