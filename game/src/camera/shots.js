import { groundHeight } from '../terrain.js';
import { K_INF, K_ELE } from '../sim/defs.js';

function safeGround(x, z) {
  if (!Number.isFinite(x) || !Number.isFinite(z)) return 0;
  try {
    const h = groundHeight(x, z);
    return Number.isFinite(h) ? h : 0;
  } catch {
    return 0;
  }
}

export function composeShot(rig, s, a, dt) {
  if (!rig || !s) return;
  const safeDt = Number.isFinite(dt) && dt > 0 ? dt : 0;
  if (s.r && s.er && s.r.alive && s.er.alive &&
      Number.isFinite(s.r.cx) && Number.isFinite(s.r.cz) &&
      Number.isFinite(s.er.cx) && Number.isFinite(s.er.cz)) {
    // the two lines keep moving: let the framing follow them
    const k = 1 - Math.exp(-safeDt * 0.8);
    s.rx = Number.isFinite(s.rx) ? s.rx : s.r.cx;
    s.rz = Number.isFinite(s.rz) ? s.rz : s.r.cz;
    s.ex = Number.isFinite(s.ex) ? s.ex : s.er.cx;
    s.ez = Number.isFinite(s.ez) ? s.ez : s.er.cz;
    s.rx += (s.r.cx - s.rx) * k; s.rz += (s.r.cz - s.rz) * k;
    s.ex += (s.er.cx - s.ex) * k; s.ez += (s.er.cz - s.ez) * k;
    s.fx = (s.rx + s.ex) / 2; s.fz = (s.rz + s.ez) / 2;
  }
  const hasRag = a && a.rag && a.rag.x && Number.isFinite(a.rag.x[0]) && Number.isFinite(a.rag.x[2]);
  const fxFallback = Number.isFinite(s.fx) ? s.fx : 0;
  const fzFallback = Number.isFinite(s.fz) ? s.fz : 0;
  const ax = hasRag ? a.rag.x[0] : (a && Number.isFinite(a.x) ? a.x : fxFallback);
  const az = hasRag ? a.rag.x[2] : (a && Number.isFinite(a.z) ? a.z : fzFallback);
  const gy = safeGround(ax, az);
  const heading = a && Number.isFinite(a.heading) ? a.heading : 0;
  const fx = a ? Math.sin(heading) : 0, fz = a ? Math.cos(heading) : 1;
  const rx = -fz, rz = fx;
  const side = Number.isFinite(s.side) ? s.side : 1;
  const t = Number.isFinite(s.t) ? s.t : 0;
  const span = Number.isFinite(s.span) ? s.span : 50;
  const angBase = Number.isFinite(s.ang) ? s.ang : 0;
  const h = !a || a.kind === K_INF ? 1.6 : a.kind === K_ELE ? 4.5 : 2.4;
  const sc = !a || a.kind === K_INF ? 1 : a.kind === K_ELE ? 2.2 : 1.5;
  switch (s.type) {
    case 'chase':
      // over the shoulder, high enough to see over the ranks
      rig.pos.set(ax - fx * 8 * sc + rx * 1.5 * side, gy + 2.6 * sc + 0.8, az - fz * 8 * sc + rz * 1.5 * side);
      rig.look.set(ax + fx * 12, gy + 0.8, az + fz * 12);
      break;
    case 'side': {
      // tracking shot from outside the unit's flank
      const r = a && a.reg;
      let off = 12 * sc;
      if (a && a.kind === K_INF && r && Number.isFinite(r.cols) && Number.isFinite(r.spX) &&
          Number.isFinite(r.cx) && Number.isFinite(r.cz)) {
        const half = r.cols * r.spX * 0.5;
        const lat = (ax - r.cx) * rx + (az - r.cz) * rz;
        off = Math.max(10, half - lat * side + 9);
      }
      rig.pos.set(ax + rx * off * side + fx * 3, gy + 2.0, az + rz * off * side + fz * 3);
      rig.look.set(ax + fx * 2, gy + h * 0.6, az + fz * 2);
      break;
    }
    case 'anticipate': {
      // Planted just behind the receiving line looking over their shoulders at the incoming charge
      if (s.px === undefined && s.tr && Number.isFinite(s.tr.cx) && Number.isFinite(s.tr.cz)) {
        let dx = s.tr.cx - ax, dz = s.tr.cz - az;
        const dl = Math.hypot(dx, dz) || 1; dx /= dl; dz /= dl;
        const sx = -dz * side, sz = dx * side;
        s.px = s.tr.cx + dx * 10 + sx * 3.5;
        s.pz = s.tr.cz + dz * 10 + sz * 3.5;
      }
      const px = Number.isFinite(s.px) ? s.px : (ax + fx * 26);
      const pz = Number.isFinite(s.pz) ? s.pz : (az + fz * 26);
      rig.pos.set(px, safeGround(px, pz) + 2.6, pz);
      rig.look.set(ax, gy + h * 0.75, az);
      break;
    }
    case 'front': {
      // camera planted ahead of the charge; the unit comes straight at it
      if (!Number.isFinite(s.px) || !Number.isFinite(s.pz)) {
        s.px = ax + fx * 30 * sc + rx * 4 * side;
        s.pz = az + fz * 30 * sc + rz * 4 * side;
      }
      rig.pos.set(s.px, safeGround(s.px, s.pz) + 1.2, s.pz);
      rig.look.set(ax, gy + h * 0.7, az);
      break;
    }
    case 'low':
      rig.pos.set(ax + fx * 8 * sc + rx * 5 * side, gy + 0.8, az + fz * 8 * sc + rz * 5 * side);
      rig.look.set(ax, gy + h, az);
      break;
    case 'high':
      rig.pos.set(ax - fx * 22 + rx * 8 * side, gy + 16, az - fz * 22 + rz * 8 * side);
      rig.look.set(ax + fx * 10, gy, az + fz * 10);
      break;
    case 'wide': {
      // high, slowly orbiting and backing off: the whole clash in frame, aimed at local ground
      const wfx = fxFallback, wfz = fzFallback;
      const R = 50 + span * 0.5 + t * 2, ang = angBase + t * 0.07;
      const px = wfx + Math.cos(ang) * R, pz = wfz + Math.sin(ang) * R;
      const fy = safeGround(wfx, wfz);
      const baseY = Math.max(safeGround(px, pz), fy);
      rig.pos.set(px, baseY + 28 + span * 0.2 + t, pz);
      rig.look.set(wfx, fy + 2, wfz);
      break;
    }
    case 'vista': {
      // from behind one army, over the heads, looking across at the other; drifts sideways
      const vrx = Number.isFinite(s.rx) ? s.rx : fxFallback;
      const vrz = Number.isFinite(s.rz) ? s.rz : fzFallback;
      const vex = Number.isFinite(s.ex) ? s.ex : fxFallback;
      const vez = Number.isFinite(s.ez) ? s.ez : fzFallback + 20;
      let dx = vex - vrx, dz = vez - vrz;
      const dl = Math.hypot(dx, dz) || 1; dx /= dl; dz /= dl;
      const sx = -dz * side, sz = dx * side;
      const back = 55 + span * 0.3, drift = -12 + t * 2.2;
      const px = vrx - dx * back + sx * (20 + drift), pz = vrz - dz * back + sz * (20 + drift);
      const lx = fxFallback + dx * 10, lz = fzFallback + dz * 10;
      const ly = safeGround(lx, lz);
      rig.pos.set(px, Math.max(safeGround(px, pz), ly) + 20 + span * 0.12, pz);
      rig.look.set(lx, ly + 2, lz);
      break;
    }
    case 'crane': {
      const ang = angBase + t * 0.12;
      rig.pos.set(ax + Math.cos(ang) * 30, gy + 14 + t * 1.2, az + Math.sin(ang) * 30);
      rig.look.set(ax, gy + 1, az);
      break;
    }
  }
}
