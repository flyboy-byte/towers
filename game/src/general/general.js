// Towers: a general follows a public plan. The plan is data (public/plans/*.json),
// so any person or AI can write one. Orders go through world.issue, so they take
// time to arrive like a player's orders do.
import { K_CAV, K_INF, WEAPONS } from '../sim/defs.js';

const GROUPS = {
  all: () => true,
  knights: (r) => r.type === 'eu_knight',
  squires: (r) => r.type === 'eu_squire',
  horse: (r) => r.kind === K_CAV,
  infantry: (r) => r.type === 'eu_heavyinf',
  crossbows: (r) => r.type === 'eu_xbow_e',
  reserve: (r) => r.type === 'eu_shieldwall',
};
// a single company: knights_centre, squires_left, infantry_right ...
const SINGLE = ['knights_left', 'knights_centre', 'knights_right', 'squires_left', 'squires_right', 'infantry_left', 'infantry_right'];
export const WHO = [...Object.keys(GROUPS), 'left', 'right', 'centre', ...SINGLE];
export const DO = ['hold', 'advance', 'charge', 'fall_back'];

// 'left'/'right' are as the general sees the field (team 1 faces the other way).
function inGroup(r, who, x0) {
  if (SINGLE.includes(who)) {
    const [kind, side] = who.split('_');
    const x = x0 * (r.team === 0 ? 1 : -1);
    return GROUPS[kind](r) && side === (x > 10 ? 'left' : x < -10 ? 'right' : 'centre');
  }
  if (who === 'left') return x0 * (r.team === 0 ? 1 : -1) > 20;
  if (who === 'right') return x0 * (r.team === 0 ? 1 : -1) < -20;
  if (who === 'centre') return Math.abs(x0) <= 40;
  return (GROUPS[who] || (() => false))(r);
}

export class General {
  constructor(world, team, plan) {
    this.w = world; this.team = team; this.plan = plan;
    // the general's own guard follows him and takes no orders
    this.regs = world.regs.filter((r) => r.team === team && !r.follow && !r.T.commander && (r.kind === K_INF || r.kind === K_CAV));
    this.x0 = new Map(this.regs.map((r) => [r, r.ax]));
    this.start = this.regs.reduce((n, r) => n + r.alive, 0);
    this.intent = new Map();
    this.fired = (plan.rules || []).map(() => null);
  }
  // a new order during the battle
  add(rule) {
    (this.plan.rules ||= []).push(rule);
    this.fired.push(null);
  }
  group(who) {
    const list = Array.isArray(who) ? who : [who || 'all'];
    return this.regs.filter((r) => r.alive > 0 && list.some((g) => inGroup(r, g, this.x0.get(r))));
  }
  // fighting units only: nobody gallops past an army to murder a lone commander
  enemies() { return this.w.regs.filter((r) => r.team !== this.team && r.alive > 0 && r.order !== 'rout' && !r.follow && !r.T.commander); }
  nearest(r, prefer) {
    const score = (e) => Math.hypot(e.cx - r.cx, e.cz - r.cz) - (prefer && prefer(e) ? 80 : 0);
    return this.enemies().reduce((best, e) => (!best || score(e) < score(best) ? e : best), null);
  }
  ready(when, regs) {
    const t = this.w.elapsed();
    if (when.time !== undefined && t < when.time) return false;
    if (when.enemy_within !== undefined && !regs.some((r) => this.enemies().some((e) => Math.hypot(e.cx - r.cx, e.cz - r.cz) < when.enemy_within))) return false;
    if (when.enemy_wavering && !this.enemies().some((e) => mood(e) !== 'steady')) return false;
    if (when.losses !== undefined && 1 - this.regs.reduce((n, r) => n + r.alive, 0) / this.start < when.losses) return false;
    return true;
  }
  // returns the rules that fired this tick
  update() {
    const out = [];
    (this.plan.rules || []).forEach((rule, i) => {
      if (this.fired[i] !== null) return;
      const regs = this.group(rule.who);
      if (!regs.length || !this.ready(rule.when || {}, regs)) return;
      this.fired[i] = this.w.elapsed();
      for (const r of regs) this.intent.set(r, { do: rule.do, target: rule.target, sent: false });
      out.push(rule);
    });
    for (const [r, it] of this.intent) this.carryOut(r, it);
    return out;
  }
  carryOut(r, it) {
    if (r.alive === 0 || r.order === 'rout') return;
    // while the plan owns a regiment, the built-in commander leaves it alone
    // (upstream clears this when a routed regiment rallies)
    r.manual = true;
    if (this.w.pending.some((p) => p.reg === r)) return;
    const fwd = this.team === 0 ? 1 : -1;
    if (this.commonSense(r, it)) return;
    if (it.do === 'charge') {
      // keep at it: a finished charge picks the next enemy
      if (r.order === 'charge' || (r.order === 'fire' && r.targetReg && r.targetReg.alive > 0)) return;
      const pref = it.target === 'archers' ? (e) => e.type === 'eu_xbow_e'
        : it.target === 'horse' ? (e) => e.kind === K_CAV : null;
      const e = this.nearest(r, pref);
      const W = r.kind === K_INF ? WEAPONS[r.T.weapon] : null;
      if (e) this.w.issue(r, W && W.ranged && !W.ranged.ammo ? 'fire' : 'charge', e);
    } else if (it.do === 'advance') {
      // keep closing until there is someone to fight, not one short march
      if (it.sent && r.order !== 'hold') return;
      it.sent = true;
      const e = this.nearest(r);
      if (!e) return;
      const d = Math.hypot(e.cx - r.cx, e.cz - r.cz), step = Math.min(40, d - 14);
      if (step > 4) this.w.issue(r, 'move', r.cx + (e.cx - r.cx) / d * step, r.cz + (e.cz - r.cz) / d * step, this.team === 0 ? 0 : Math.PI);
    } else if (!it.sent) {
      it.sent = true;
      if (it.do === 'hold') this.w.issue(r, 'hold');
      else this.w.issue(r, 'move', r.cx, r.cz - fwd * 40, this.team === 0 ? 0 : Math.PI);
    }
  }
}

// No plan makes soldiers stupid: whatever the general said, they answer a threat.
General.prototype.commonSense = function (r, it) {
  if (it.do === 'charge' || it.do === 'fall_back') return false;
  const e = this.nearest(r);
  if (!e) return false;
  const d = Math.hypot(e.cx - r.cx, e.cz - r.cz);
  const W = r.kind === K_INF ? WEAPONS[r.T.weapon] : null;
  if (W && W.ranged) {
    // shooters give ground before swordsmen reach them, and shoot otherwise
    if (d < 18 && e.kind === K_INF && this.w.elapsed() > (it.backedAt || 0) + 8) {
      it.backedAt = this.w.elapsed();
      this.w.issue(r, 'move', r.cx - (e.cx - r.cx), r.cz - (e.cz - r.cz));
    } else if (d < W.ranged.range && r.order === 'hold') this.w.issue(r, 'fire', e);
    else return false;
    return true;
  }
  // horse left standing is horse wasted, so it counter-charges from further out
  if (d < (r.kind === K_CAV ? 45 : 16) && r.order !== 'charge') { this.w.issue(r, 'charge', e); return true; }
  return false;
};

export function mood(r) {
  if (r.order === 'rout') return 'breaking';
  return r.morale < 0.55 || r.fleeFrac > 0.15 ? 'wavering' : 'steady';
}
