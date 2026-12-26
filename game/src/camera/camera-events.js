// Event selection for the cinematic director; state is owned by CameraRig.
import { isActive } from '../sim/world.js';

export function finiteNum(v, fallback = 0) {
  return Number.isFinite(v) ? v : fallback;
}

export function hasFinitePos(a) {
  if (!a || typeof a !== 'object') return false;
  if (a.rag && a.rag.x && Number.isFinite(a.rag.x[0]) && Number.isFinite(a.rag.x[2])) return true;
  return Number.isFinite(a.x) && Number.isFinite(a.z);
}

export function isObjectKey(k) {
  return k !== null && typeof k === 'object';
}

export class CameraEvents {
  pushEvent(type, ev, now) {
    if (!type || !ev || !Number.isFinite(ev.x) || !Number.isFinite(ev.z)) return;
    const tNow = finiteNum(now, 0);
    const weight = Math.max(0, finiteNum(ev.weight, 1));
    const ttl = Math.max(0.1, finiteNum(ev.ttl, 6));
    if (!Array.isArray(this.events)) this.events = [];
    // Merge nearby duplicates of the same event type within 28 m
    for (const q of this.events) {
      if (q.type === type) {
        const d = Math.hypot(q.x - ev.x, q.z - ev.z);
        if (d < 28) {
          // Idempotent guard: ignore duplicate delivery of the same tick's event (e.g. world.on + notifyEvent)
          if (Math.abs(tNow - q.t) < 0.05 && d < 1) return;
          q.t = tNow;
          q.count = (q.count || 1) + 1;
          q.weight = Math.max(q.weight, weight) + Math.min(2.0, 0.35);
          if (ev.subject) q.subject = ev.subject;
          if (ev.reg) q.reg = ev.reg;
          if (ev.targetReg) q.targetReg = ev.targetReg;
          if (ev.gate) q.gate = ev.gate;
          q.ttl = Math.max(q.ttl, ttl);
          q.interrupt = Boolean(q.interrupt || ev.interrupt);
          q.x = (q.x + ev.x) * 0.5;
          q.z = (q.z + ev.z) * 0.5;
          return;
        }
      }
    }
    this.events.push({ ...ev, type, weight, ttl, t: tNow, count: 1 });
    if (this.events.length > 32) this.events.shift();
  }
  pruneEvents(now) {
    if (!Array.isArray(this.events)) { this.events = []; return; }
    const tNow = finiteNum(now, 0);
    for (let i = this.events.length - 1; i >= 0; i--) {
      const e = this.events[i];
      if (!e || !Number.isFinite(e.t) || !Number.isFinite(e.ttl) || tNow - e.t > e.ttl) {
        this.events.splice(i, 1);
      }
    }
  }
  subjectKey(a, reg) {
    if (isObjectKey(reg)) return reg;
    if (a && isObjectKey(a.reg)) return a.reg;
    return isObjectKey(a) ? a : null;
  }
  isSubjectOnCooldown(key, now) {
    if (!isObjectKey(key) || !this.subjectCooldown) return false;
    const until = this.subjectCooldown.get(key);
    return Number.isFinite(until) && until > finiteNum(now, 0);
  }
  eventScore(e, now) {
    if (!e || !Number.isFinite(e.ttl) || e.ttl <= 0) return 0;
    const age = Math.max(0, finiteNum(now, 0) - finiteNum(e.t, 0));
    const fresh = Math.max(0.15, 1 - age / e.ttl);
    let sc = finiteNum(e.weight, 0) * fresh;
    // Penalize events for a subject that just hit its dwell cap (except gatebreak/generaldeath)
    if (e.type !== 'gatebreak' && e.type !== 'generaldeath') {
      const k = this.subjectKey(e.subject, e.reg);
      if (this.isSubjectOnCooldown(k, now)) sc *= 0.2;
    }
    return sc;
  }
  popBestEvent(now) {
    this.pruneEvents(now);
    let bi = -1, bs = 0;
    for (let i = 0; i < this.events.length; i++) {
      const s = this.eventScore(this.events[i], now);
      if (s > bs) { bs = s; bi = i; }
    }
    if (bi < 0) return null;
    const ev = this.events.splice(bi, 1)[0];
    ev.score = bs;
    return ev;
  }
  peekBestEvent(now) {
    this.pruneEvents(now);
    let best = null, bs = 0;
    for (const e of this.events) {
      const s = this.eventScore(e, now);
      if (s > bs) { bs = s; best = e; }
    }
    return best ? { ev: best, score: bs } : null;
  }
  // Pick a live agent associated with an event (subject, regiment member, or nearest active fighter).
  resolveEventAgent(ev, world) {
    if (!ev) return null;
    if (ev.subject && ev.subject.state !== 4 && isActive(ev.subject) && hasFinitePos(ev.subject)) return ev.subject;
    if (ev.reg && Array.isArray(ev.reg.agents)) {
      for (const m of ev.reg.agents) {
        if (m && isActive(m) && hasFinitePos(m)) return m;
      }
    }
    if (!world || !Array.isArray(world.agents) || !Number.isFinite(ev.x) || !Number.isFinite(ev.z)) return null;
    let best = null, bd = 35;
    for (const a of world.agents) {
      if (!a || !isActive(a) || !hasFinitePos(a)) continue;
      const d = Math.hypot(a.x - ev.x, a.z - ev.z);
      if (d < bd) { bd = d; best = a; }
    }
    return best;
  }
}
