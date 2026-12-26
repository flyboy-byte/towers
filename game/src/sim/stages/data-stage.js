// Data-driven stage compiler: turns a plain map definition object (see maps.js
// and docs/MAPS.md) into a Stage ready for Nav, World, Combat and terrain.js.
import { smoothstep, clamp, rand, randRange } from '../../util.js';
import { F_HOUSE } from '../stage-flags.js';
import { segListDist } from '../stage-geometry.js';

const ROAD_COLOR = 0x8f7350; // matches ROAD constant in terrain.js
const DEFAULT_WL = -0.45;
const DEFAULT_FIELD_COLORS = [0x77572f, 0x5d7d33, 0x6d8a3c, 0xa3945f, 0xb3a06b];

// Precompute rotated/scaled hill descriptors so bakeTerrain() stays allocation-free.
function compileHill(h, S) {
  const cx = h.x * S, cz = h.z * S;
  const rot = h.rot || 0;
  const cs = Math.cos(rot), sn = Math.sin(rot);
  if (h.len) {
    const halfLen = (h.len * S) / 2;
    const width = Math.max(1, (h.width || 20) * S);
    return { kind: 'ridge', cx, cz, h: h.h, halfLen, cs, sn, inv2s2: 1 / (2 * width * width) };
  }
  const rx = Math.max(1, (h.rx ?? h.r ?? 24) * S);
  const rz = Math.max(1, (h.rz ?? h.r ?? 24) * S);
  return { kind: 'ell', cx, cz, h: h.h, cs, sn, inv2rx2: 1 / (2 * rx * rx), inv2rz2: 1 / (2 * rz * rz) };
}

function mirrorPair(list, isMirror, makeTwin) {
  if (!list || !list.length) return [];
  const out = [];
  for (const item of list) {
    out.push(item);
    if (isMirror) {
      const twin = makeTwin(item);
      if (twin) out.push(twin);
    }
  }
  return out;
}

function nearZero(x, z) { return Math.abs(x) < 1e-6 && Math.abs(z) < 1e-6; }

function expandFords(rawFords, isMirror) {
  const out = [];
  const add = x => {
    if (!out.some(v => Math.abs(v - x) < 1e-3)) out.push(x);
  };
  for (const x of rawFords || []) {
    add(x);
    if (isMirror && Math.abs(x) >= 1e-3) add(-x);
  }
  return out;
}

function expandBridges(rawBridges, isMirror) {
  const out = [];
  const add = b => {
    if (!out.some(v => Math.abs(v.x - b.x) < 1e-3)) out.push(b);
  };
  for (const b of rawBridges || []) {
    add(b);
    if (isMirror && Math.abs(b.x) >= 1e-3) add({ ...b, x: -b.x });
  }
  return out;
}

function compileDeploy(deploy, S, isMirror) {
  if (!deploy) return null;
  const scaleBox = box => ({
    x0: box.x0 * S,
    z0: box.z0 * S,
    x1: box.x1 * S,
    z1: box.z1 * S,
    facing: box.facing ?? 0,
  });
  const t0 = deploy.team0 ? scaleBox(deploy.team0) : null;
  let t1 = deploy.team1 ? scaleBox(deploy.team1) : null;
  if (!t1 && t0 && isMirror) {
    t1 = { x0: -t0.x1, z0: -t0.z1, x1: -t0.x0, z1: -t0.z0, facing: Math.PI };
  }
  return { team0: t0, team1: t1 };
}

function inBox(x, z, box, pad = 0) {
  if (!box) return false;
  return x >= box.x0 - pad && x <= box.x1 + pad && z >= box.z0 - pad && z <= box.z1 + pad;
}

// Fast analytic height evaluator invoked by Stage.terrainExact(x, z).
export function evalDataHeight(st, x, z) {
  const dm = st.dataMap;
  const r = Math.hypot(x, z);
  let h = dm.elevation;
  if (dm.ripple > 0) {
    if (dm.mirror) {
      h += dm.ripple * (0.7 * Math.cos(x * 0.019) * Math.cos(z * 0.016) + 0.35 * Math.cos(x * 0.047 + z * 0.041));
    } else {
      h += dm.ripple * (0.7 * Math.sin(x * 0.019 + 0.5) * Math.cos(z * 0.016) + 0.35 * Math.sin(x * 0.047 + z * 0.041));
    }
  }
  for (let i = 0; i < dm.hills.length; i++) {
    const hl = dm.hills[i];
    const dx = x - hl.cx, dz = z - hl.cz;
    const lx = dx * hl.cs + dz * hl.sn;
    const lz = -dx * hl.sn + dz * hl.cs;
    if (hl.kind === 'ridge') {
      let ex = lx;
      if (ex > hl.halfLen) ex -= hl.halfLen;
      else if (ex < -hl.halfLen) ex += hl.halfLen;
      else ex = 0;
      const d2 = ex * ex + lz * lz;
      if (d2 * hl.inv2s2 < 12) h += hl.h * Math.exp(-d2 * hl.inv2s2);
    } else {
      const q = lx * lx * hl.inv2rx2 + lz * lz * hl.inv2rz2;
      if (q < 12) h += hl.h * Math.exp(-q);
    }
  }
  if (dm.outerHills) {
    const rim = smoothstep(st.flatR, st.flatR + 180, r);
    if (rim > 0) {
      if (dm.mirror) {
        const big = 9 * Math.cos(x * 0.009) * Math.cos(z * 0.011)
          + 6 * Math.cos(x * 0.021 - z * 0.017) + 7;
        const gNoise = Math.abs(Math.sin(x * 0.028 + Math.sin(z * 0.019) * 1.4));
        h += rim * (big - 1.1 * Math.pow(1 - gNoise, 3));
      } else {
        const big = 9 * Math.sin(x * 0.009 + 1.3) * Math.cos(z * 0.011 - 0.4)
          + 6 * Math.sin(x * 0.021 - z * 0.017) + 7;
        const gNoise = Math.abs(Math.sin(x * 0.028 + Math.sin(z * 0.019) * 1.4));
        h += rim * (big - 1.1 * Math.pow(1 - gNoise, 3));
      }
    }
  }
  const R = st.river;
  if (R) {
    const d = Math.abs(z - st.riverZ(x));
    const ch = smoothstep(R.half + 7, R.half - 2, d);
    if (ch > 0) {
      let f = 0;
      if (R.fordHalf > 0) {
        f = smoothstep(R.fordHalf + 12, R.fordHalf, Math.abs(x - R.fordX));
        if (R.extraFords) {
          for (let i = 0; i < R.extraFords.length; i++) {
            const ef = smoothstep(R.fordHalf + 12, R.fordHalf, Math.abs(x - R.extraFords[i]));
            if (ef > f) f = ef;
          }
        }
      }
      const bank = d / R.half;
      let bed = R.bed + (R.fordBed - R.bed) * f + 0.9 * bank * bank;
      if (st.pools) {
        for (let i = 0; i < st.pools.length; i++) {
          const px = st.pools[i];
          bed -= 2.2 * Math.exp(-((x - px) * (x - px) + d * d) / 128);
        }
      }
      h = h * 0.4 + (bed - h * 0.4) * ch;
    } else {
      h = dm.elevation + (h - dm.elevation) * (0.4 + 0.6 * smoothstep(R.half + 7, R.half + 60, d));
    }
  }
  return h;
}

function addTree(st, x, z, s) {
  st.trees.push({ x, z, s });
  st.setRect(x - 1, z - 1, x + 1, z + 1, st.terrain(x, z) + 3.2, F_HOUSE);
}

function populateWoods(st, rawWoods, isMirror, clearSegs, objective, deploy) {
  if (!rawWoods || !rawWoods.length) return;
  const S = st.S;
  const R = st.river;
  st.trees = [];

  const isClear = (x, z, wood) => {
    if (R && Math.abs(z - st.riverZ(x)) < R.half + 5) return true;
    if (clearSegs.length && segListDist(clearSegs, x, z) < 5.5) return true;
    if (objective && Math.hypot(x - objective.x, z - objective.z) < objective.r + 3) return true;
    if (deploy && (inBox(x, z, deploy.team0, 2) || inBox(x, z, deploy.team1, 2))) return true;
    if (wood.clear) {
      for (const [cx, cz, cr] of wood.clear) {
        if (Math.hypot(x - cx * S, z - cz * S) < cr * S) return true;
      }
    }
    return false;
  };

  for (const w of rawWoods) {
    const cx = w.x * S, cz = w.z * S;
    const rx = Math.max(4, (w.rx ?? w.r ?? 24) * S);
    const rz = Math.max(4, (w.rz ?? w.r ?? 24) * S);
    const rot = w.rot || 0;
    const cs = Math.cos(rot), sn = Math.sin(rot);
    const density = clamp(w.density ?? 0.55, 0.05, 0.95);
    const minS = w.minScale ?? 0.85, maxS = w.maxScale ?? 1.55;
    const step = 4; // spacing so woods read clearly as groves without fusing into solid walls
    const canMirror = isMirror && !nearZero(w.x, w.z);
    const limX = Math.ceil(rx + rz), limZ = Math.ceil(rx + rz);

    for (let dx = -limX; dx <= limX; dx += step) {
      for (let dz = -limZ; dz <= limZ; dz += step) {
        const lx = dx * cs + dz * sn;
        const lz = -dx * sn + dz * cs;
        const q = (lx * lx) / (rx * rx) + (lz * lz) / (rz * rz);
        if (q > 1) continue;
        const edge = smoothstep(1, 0.45, q);
        if (rand() >= density * edge) continue;
        const x = cx + dx + randRange(-0.9, 0.9);
        const z = cz + dz + randRange(-0.9, 0.9);
        const s = randRange(minS, maxS);
        if (Math.abs(x) >= 490 || Math.abs(z) >= 490) continue;
        if (!isClear(x, z, w)) addTree(st, x, z, s);
        if (canMirror) {
          const mx = -x, mz = -z;
          const mw = w.clear ? { clear: w.clear.map(([qx, qz, qr]) => [-qx, -qz, qr]) } : w;
          if (!isClear(mx, mz, mw)) addTree(st, mx, mz, s);
        }
      }
    }
  }
}

export function buildDataStage(st, def) {
  const S = st.S;
  const isMirror = !!def.mirror;
  const sz = def.size || {};
  const halfX = Math.min(480, Math.round((sz.halfX ?? 220) * S));
  const halfZ = Math.min(480, Math.round((sz.halfZ ?? 180) * S));
  st.flatR = (sz.flatR ?? 160) * S;
  st.bounds = { x0: -halfX, z0: -halfZ, x1: halfX, z1: halfZ };
  st.mapMeta = { id: def.id, family: def.family || 'field', mirror: isMirror, summary: def.summary || '' };

  const g = def.ground || {};
  const rawHills = mirrorPair(def.hills, isMirror, h => (nearZero(h.x, h.z) ? null : { ...h, x: -h.x, z: -h.z }));
  const hills = rawHills.map(h => compileHill(h, S));

  st.dataMap = {
    mirror: isMirror,
    elevation: g.elevation ?? 0,
    ripple: g.ripple ?? 1,
    outerHills: g.outerHills !== false,
    hills,
  };

  // Terrain modifiers
  const hasHills = hills.length > 0;
  st.hilly = def.hilly ?? hasHills;
  st.sloped = def.sloped ?? (hasHills || !!def.river);

  // Objective & deploy contracts
  const obj = def.objective || {};
  st.objective = {
    x: (obj.x ?? 0) * S,
    z: (obj.z ?? 0) * S,
    r: obj.r ?? 28,
    label: obj.label || null,
  };
  st.deploy = compileDeploy(def.deploy, S, isMirror);

  // Raster bounds cover the battlefield (plus river/bridges margin if needed).
  const margin = sz.rasterMargin ?? 12;
  let rx = halfX + margin, rz = halfZ + margin;
  if (def.river) {
    rz = Math.max(rz, Math.ceil((def.river.half ?? 12) + 30 + (def.river.amp ?? 0)));
  }
  rx = Math.min(490, rx);
  rz = Math.min(490, rz);
  st.initRaster(-rx, -rz, rx, rz);

  // River / fords / bridges
  let riverBridges = [];
  if (def.river) {
    const rv = def.river;
    const fords = expandFords(rv.fords, isMirror).map(x => x * S);
    const hasFord = fords.length > 0;
    st.river = {
      amp: rv.amp ?? 4,
      freq: rv.freq ?? 0.012,
      half: rv.half ?? 12,
      fordX: hasFord ? fords[0] : 0,
      fordHalf: hasFord ? (rv.fordHalf ?? 14) : -1e5,
      extraFords: fords.length > 1 ? fords.slice(1) : null,
      bed: rv.bed ?? -2.8,
      fordBed: rv.fordBed ?? -0.95,
    };
    if (rv.pools && rv.pools.length) {
      st.pools = expandFords(rv.pools, isMirror).map(x => x * S);
    }
    st.WL = rv.waterLevel ?? DEFAULT_WL;
    st.hasWater = true;
    riverBridges = expandBridges(rv.bridges, isMirror);
    for (const b of riverBridges) {
      const br = st.addBridge(b.x * S, b.width ?? 7, b.wood !== false);
      if (!st.woodBridge && br.wood) st.woodBridge = br;
      if (!st.stoneBridge && !br.wood) st.stoneBridge = br;
    }
  }

  // Mud patches
  const mudList = mirrorPair(def.mud, isMirror, m => (nearZero(m.x, m.z) ? null : { ...m, x: -m.x, z: -m.z }));
  if (mudList.length) {
    st.mudAreas = mudList.map(m => ({
      x: m.x * S,
      z: m.z * S,
      r: Math.max(2, m.r),
      depth: clamp(m.depth ?? 0.6, 0, 1),
    }));
  }

  // Roads & visual field patches (shared with terrain.js via groundPaint)
  const ribbons = [];
  const patches = [];
  const roadSegs = [];
  const roads = mirrorPair(def.roads, isMirror, rd => {
    const pts = rd.pts.map(([x, z]) => [-x, -z]).reverse();
    const same = pts.length === rd.pts.length && pts.every((p, i) => Math.abs(p[0] - rd.pts[i][0]) < 1e-3 && Math.abs(p[1] - rd.pts[i][1]) < 1e-3);
    return same ? null : { ...rd, pts };
  });
  for (const rd of roads) {
    const pts = rd.pts.map(([x, z]) => [x * S, z * S]);
    ribbons.push({ pts, w: rd.w ?? 5.0, color: ROAD_COLOR });
    if (rd.firm !== false) {
      for (let i = 0; i + 1 < pts.length; i++) {
        roadSegs.push([pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]]);
      }
    }
  }
  if (roadSegs.length) st.roadSegs = roadSegs;

  const fields = mirrorPair(def.fields, isMirror, f => (nearZero(f.cx, f.cz) ? null : { ...f, cx: -f.cx, cz: -f.cz }));
  for (let i = 0; i < fields.length; i++) {
    const f = fields[i];
    const cx = f.cx * S, cz = f.cz * S, w = f.w * S, d = f.d * S, rot = f.rot || 0;
    const color = f.color ?? DEFAULT_FIELD_COLORS[i % DEFAULT_FIELD_COLORS.length];
    patches.push({ cx, cz, w, d, rot, color });
    if (f.hedges) {
      const cs = Math.cos(rot), sn = Math.sin(rot), hw = w / 2, hd = d / 2;
      const pt = (lx, lz) => [cx + lx * cs + lz * sn, cz - lx * sn + lz * cs];
      ribbons.push({ pts: [pt(-hw, -hd), pt(hw, -hd)], w: 1.3, color: 0x44582c });
      ribbons.push({ pts: [pt(-hw, -hd), pt(-hw, hd)], w: 1.3, color: 0x44582c });
    }
  }
  if (ribbons.length || patches.length) st.groundPaint = { ribbons, patches };

  // Enable Nav grid when obstacles, river, mud, or non-trivial woods exist.
  const hasWoods = !!(def.woods && def.woods.length);
  st.needsNav = def.needsNav ?? (hasWoods || !!def.river || mudList.length > 0 || hasHills);

  // Bake terrain once so tree placement samples the fast 1 m grid.
  st.bakeTerrain();
  populateWoods(st, def.woods, isMirror, roadSegs, st.objective, st.deploy);
}
