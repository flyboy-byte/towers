# Writing Battle Maps

Data-driven battlefields are registered in **one file**: [maps.js](../game/src/sim/stages/maps.js).
[data-stage.js](../game/src/sim/stages/data-stage.js) compiles each entry into a `Stage`, and [stage.js](../game/src/sim/stage.js) automatically adds it to `STAGE_NAMES`, `STAGE_FAMILY`, and `buildStage(id, scale)`.

## Shipped data maps

| `id` | Name | Family | Mirror | Tactical shape |
| --- | --- | --- | --- | --- |
| `ridge` | Crestline Ridge | `field` | yes | East-west ridge with twin 12 m knolls, wooded flanks, and a central saddle to seize and hold. |
| `twin_fords` | Twin Fords | `field` | yes | Deep winding river with two wide fords at `x = ±82` and flanking knolls; no center bridge. |

Both use `family: 'field'` so existing medieval rosters (`europe-mid` / `fieldArmy`) deploy out of the box, and both use `mirror: true` (180° rotational symmetry around `(0, 0)`) to match `fieldArmy`'s team mirroring.

## Add a new map

1. Open [maps.js](../game/src/sim/stages/maps.js).
2. Append one object to `DATA_MAPS`.
3. Load `?stage=<id>` in the browser or pass `id` to `buildStage(id, scale)`.

No edits to `stage.js`, `terrain.js`, or `nav.js` are required.

```js
{
  id: 'my_field',
  name: L('日本語名', 'English Name'),
  family: 'field',
  mirror: true,
  summary: 'One line describing what changes tactically.',
  size: { halfX: 230, halfZ: 185, flatR: 165 },
  ground: { elevation: 0.6, ripple: 0.5, outerHills: true },
  hilly: true,
  hills: [{ x: 0, z: 0, h: 6, len: 120, width: 22, rot: 0 }],
  woods: [{ x: -160, z: 0, rx: 28, rz: 32, density: 0.55 }],
  river: {
    amp: 5, freq: 0.011, half: 11, waterLevel: -0.45,
    bed: -2.8, fordBed: -0.95, fordHalf: 18,
    fords: [-80],
    bridges: [{ x: 0, width: 7, wood: true }],
  },
  mud: [{ x: -40, z: -30, r: 12, depth: 0.5 }],
  roads: [{ pts: [[-80, -155], [-80, 0]], w: 5.2, firm: true }],
  fields: [{ cx: -90, cz: -95, w: 32, d: 24, rot: 0.05, hedges: true }],
  objective: { x: 0, z: 0, r: 28, label: L('中央', 'Centre') },
  deploy: { team0: { x0: -145, z0: -145, x1: 145, z1: -45, facing: 0 } },
}
```

## Field reference

All coordinates are meters before scaling by `st.S = Math.max(1, Math.sqrt(scale) * 0.8)`.
Team 0 deploys at negative `z` (facing `+z`); team 1 deploys at positive `z` (facing `-z`).

- **`id`** (required): unique URL key (`?stage=<id>`).
- **`name`** (required): `L(ja, en)` display string.
- **`family`**: `'field' | 'river' | 'harbor' | 'siege'` (default `'field'`).
- **`mirror`**: `true` mirrors hills, woods, mud, roads, fields, fords, bridges, pools, and `deploy.team0 -> deploy.team1` by `(x, z) -> (-x, -z)`. Items centered at `(0, 0)` are not duplicated.
- **`size`**: `{ halfX = 220, halfZ = 180, flatR = 160, rasterMargin = 12 }`. Sets `st.bounds`, `st.flatR`, and initializes the `0.5 m` raster (clamped within `±490 m`).
- **`ground`**: `{ elevation = 0, ripple = 1, outerHills = true }`. Set `elevation >= 0.8` on river maps so meadows stay above water level (`-0.45`).
- **`hilly` / `sloped` / `needsNav`**: auto-derived from features when omitted. `hilly: true` enables uphill slowdown (`world.js`) and high-ground melee damage bonus (`combat.js`).
- **`hills`**: array of shapes:
  - Elliptical/round hill: `{ x, z, h, r }` or `{ x, z, h, rx, rz, rot }`.
  - Ridge: `{ x, z, h, len, width, rot }`.
  - Negative `h` cuts a shallow hollow.
- **`woods`**: `{ x, z, rx, rz?, r?, rot?, density = 0.55, minScale = 0.85, maxScale = 1.55, clear?: [[x, z, r], ...] }`. Trees are placed as `2 m × 2 m` `F_HOUSE` blocks (blocking movement and arrows) on a `4 m` grid and automatically skip river channels, roads, `objective`, and `deploy` boxes.
- **`river`**: `{ amp = 4, freq = 0.012, half = 12, waterLevel = -0.45, bed = -2.8, fordBed = -0.95, fordHalf = 14, fords: [], bridges: [{ x, width, wood }], pools: [] }`.
  - `riverZ(x) = amp * Math.sin(x * freq)` (already 180° symmetric around `(0, 0)`).
  - Water deeper than `1.1 m` (`WL - h > 1.1`) is impassable in `nav.js`; `0.15 m..1.1 m` is walkable wading (`0.55×` speed).
- **`mud`**: `{ x, z, r, depth }` (`depth` clamped `0..1`). Slows movement via `stage.mudAt` (cavalry and heavy armor suffer more).
- **`roads`**: `{ pts: [[x, z], ...], w = 5, firm = true }`. Painted with `0x8f7350` so `terrain.js` blends them in. When `firm !== false`, added to `st.roadSegs` so `mudAt` exempts the road.
- **`fields`**: `{ cx, cz, w, d, rot = 0, color?, hedges? }`. Visual-only field patches and optional hedge ribbons via `stage.groundPaint`.
- **`objective`**: `{ x = 0, z = 0, r = 28, label? }`. Stored on `st.objective`.
- **`deploy`**: `{ team0: { x0, z0, x1, z1, facing? }, team1? }`. Stored on `st.deploy` and kept clear of generated trees.

## Fairness and engine constraints

- **Keep deploy zones clear:** `ROSTER_EU2` (via `fieldArmy`) spawns inside `x ∈ [-130, 130]`, `z ∈ [-135, -45]` for team 0 and mirrored for team 1. Keep rivers, deep water, and dense woods out of those boxes.
- **Check slopes against `nav.js`:** navigation cells are `2 m` wide. Max step height is `1.05 m` (`0.525` slope) for infantry and `0.60 m` (`0.30` slope) for cavalry. For a Gaussian hill of height `h` and sigma `w`, peak slope is `~0.606 * h / w`.
- **What is contract-only today:** `objective.js` currently defaults `field` capture points to `(0, 0, 30)` and `eras/deploy.js` (`fieldArmy`) uses its own fixed formation offsets rather than reading `st.objective` / `st.deploy`. Keep the tactical objective at `(0, 0)` until those files consume `st.objective` / `st.deploy`.
- **Terrain renderer note:** on river maps with multiple fords, `terrain.js` only adds its subtle verge darkening for `river.fordX`; adding `roads` entries for every ford ensures all crossings render clearly with dirt lanes.

## Quick verification

Run from `game/`:

```sh
node tools/test.mjs
```

Confirm your new map builds, has reachable spawns for both infantry (`cls = 0`) and cavalry (`cls = 1`), and respects mirror symmetry with a short one-off Node check before committing.
