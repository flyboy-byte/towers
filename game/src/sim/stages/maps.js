// Single registry for data-driven battlefields.
// Add a map object to DATA_MAPS and it is automatically wired into STAGE_NAMES,
// STAGE_FAMILY, and buildStage() in src/sim/stage.js. See docs/MAPS.md.
import { L } from '../../i18n.js';

export const DATA_MAPS = [
  {
    id: 'ridge',
    name: L('丘の尾根', 'Crestline Ridge'),
    family: 'field',
    mirror: true,
    summary: 'East-west ridge with twin knolls, wooded flanks, and a central saddle to seize and hold.',
    size: { halfX: 230, halfZ: 185, flatR: 165 },
    ground: { elevation: 0.6, ripple: 0.55, outerHills: true },
    hilly: true,
    hills: [
      { x: 0, z: 0, h: 6.2, len: 144, width: 22, rot: 0 },
      { x: -72, z: 0, h: 5.4, r: 28 },
    ],
    woods: [
      { x: -162, z: -8, rx: 28, rz: 36, density: 0.58, minScale: 0.9, maxScale: 1.55 },
    ],
    mud: [
      { x: -46, z: -32, r: 13, depth: 0.5 },
    ],
    roads: [
      { pts: [[-10, -165], [-4, -80], [0, 0]], w: 5.5, firm: true },
    ],
    objective: { x: 0, z: 0, r: 28, label: L('尾根の鞍部', 'Ridge Saddle') },
    deploy: {
      team0: { x0: -145, z0: -145, x1: 145, z1: -45, facing: 0 },
    },
  },
  {
    id: 'twin_fords',
    name: L('二瀬の河原', 'Twin Fords'),
    family: 'field',
    mirror: true,
    summary: 'Deep winding river with two wide mirrored fords and flanking overlook knolls — no center bridge.',
    size: { halfX: 235, halfZ: 185, flatR: 165 },
    ground: { elevation: 1.0, ripple: 0.45, outerHills: true },
    hilly: true,
    river: {
      amp: 6,
      freq: 0.011,
      half: 11,
      waterLevel: -0.45,
      bed: -2.8,
      fordBed: -0.95,
      fordHalf: 18,
      fords: [-82],
      bridges: [],
    },
    hills: [
      { x: -148, z: -44, h: 4.5, r: 22 },
    ],
    woods: [
      { x: -158, z: -22, rx: 26, rz: 24, density: 0.55, minScale: 0.85, maxScale: 1.45 },
    ],
    mud: [
      { x: -32, z: -24, r: 13, depth: 0.55 },
    ],
    roads: [
      { pts: [[-86, -155], [-82, -65], [-82, 0]], w: 5.2, firm: true },
      { pts: [[86, -155], [82, -65], [82, 0]], w: 5.2, firm: true },
    ],
    objective: { x: 0, z: 0, r: 30, label: L('中央の河岸', 'River Bend') },
    deploy: {
      team0: { x0: -145, z0: -145, x1: 145, z1: -45, facing: 0 },
    },
  },
];

export const DATA_MAP_BY_ID = Object.fromEntries(DATA_MAPS.map(m => [m.id, m]));
