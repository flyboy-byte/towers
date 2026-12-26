import { frameAll, nextStop } from './overview.js';
import { composeShot } from './shots.js';
import { installCameraInput } from './camera-input.js';
import { CameraEvents, finiteNum, hasFinitePos, isObjectKey } from './camera-events.js';
// RTS camera with follow and an automatic "film director" mode.
import * as THREE from 'three';
import { clamp, lerp, wrapAngle } from '../util.js';
import { groundHeight, waterLevel } from '../terrain.js';
import { K_INF, K_CAV, K_ELE, K_CHR } from '../sim/defs.js';
import { F_WALL, F_TOWER, F_HOUSE } from '../sim/stage.js';
import { isActive } from '../sim/world.js';

function safeGround(x, z) {
  if (!Number.isFinite(x) || !Number.isFinite(z)) return 0;
  try {
    const h = groundHeight(x, z);
    return Number.isFinite(h) ? h : 0;
  } catch {
    return 0;
  }
}

function safeWater() {
  try {
    const w = waterLevel();
    return Number.isFinite(w) ? w : -1e9;
  } catch {
    return -1e9;
  }
}

function isFiniteVec3(v) {
  return Boolean(v && Number.isFinite(v.x) && Number.isFinite(v.y) && Number.isFinite(v.z));
}

// Private PRNG for camera choices so the director never touches the sim rand() stream.
let _camSeed = 0x51a7c0de;
function camRand() {
  _camSeed = (_camSeed * 1664525 + 1013904223) >>> 0;
  return _camSeed / 4294967296;
}
function camRange(a, b) { return a + (b - a) * camRand(); }

// Event weights and lifetimes for the cinematic priority queue.
const EVENT_SPEC = {
  gatebreak:        { weight: 10.0, ttl: 10, interrupt: true },
  generaldeath:     { weight: 9.5,  ttl: 8,  interrupt: true },
  commander_danger: { weight: 8.5,  ttl: 6,  interrupt: true },
  officerdeath:     { weight: 7.5,  ttl: 7,  interrupt: true },
  captaindeath:     { weight: 7.2,  ttl: 7,  interrupt: true },
  standardlost:     { weight: 7.0,  ttl: 7,  interrupt: true },
  breaking:         { weight: 7.2,  ttl: 8,  interrupt: true },
  ladder:           { weight: 6.8,  ttl: 8,  interrupt: true },
  rout:             { weight: 6.5,  ttl: 9,  interrupt: false },
  closing_charge:   { weight: 6.4,  ttl: 5,  interrupt: true },
  wavering:         { weight: 5.8,  ttl: 6,  interrupt: false },
  clash:            { weight: 5.6,  ttl: 6,  interrupt: false },
  crash:            { weight: 5.5,  ttl: 6,  interrupt: false },
  charge:           { weight: 5.0,  ttl: 7,  interrupt: false },
  flee:             { weight: 3.5,  ttl: 5,  interrupt: false },
};

// Minimum hold times (seconds) to avoid frantic ping-ponging between story beats.
const MIN_HOLD_ORDINARY = 5.0;
const MIN_HOLD_INTERRUPT = 3.2;
const MIN_HOLD_URGENT = 2.0;

export class CameraRig extends CameraEvents {
  constructor(camera, dom) {
    super();
    this.camera = camera;
    this.baseFov = (camera && Number.isFinite(camera.fov) && camera.fov > 0) ? camera.fov : 50;
    this.povAgent = null;
    this.povYaw = 0;
    this.povBobT = 0;
    this.povDeadT = 0;
    this.target = new THREE.Vector3(0, 0, -30);
    this.yaw = Math.PI; this.pitch = 0.32; this.dist = 95;
    this.overviewDist = 0;
    this.mode = 'cine';
    this.onModeChange = null;
    this.keys = new Set();
    this.follow = null;
    this.shot = null; this.shotT = 0;
    this._storyClock = 0;
    this.resetDirector(55);
    this._boundWorld = null;
    this.pos = new THREE.Vector3();
    this.look = new THREE.Vector3();
    this.smoothPos = new THREE.Vector3();
    this.smoothLook = new THREE.Vector3();
    this.first = true;
    this.cut = false;
    this.transT = 1;
    this.transDur = 0.9;
    installCameraInput(this, dom);
  }
  storyTime(world) {
    return world && Number.isFinite(world.time) ? world.time : this._storyClock;
  }
  bindWorld(world) {
    if (!world || this._boundWorld === world) return;
    this._boundWorld = world;
    this._storyClock = Number.isFinite(world.time) ? world.time : 0;
    this.resetDirector(this._storyClock + camRange(50, 75));
    if (typeof world.on === 'function') {
      world.on((type, data) => this.onEvent(type, data, world));
    }
  }
  // Public 1-line hook for explicit story events (standardlost, captaindeath, officerdeath, generaldeath, etc.).
  notifyEvent(type, data, world = this._boundWorld) {
    this.onEvent(type, data, world);
  }
  // Cleanly return to story-following mode from manual/free/overview/follow/pov control.
  resumeStory(world = this._boundWorld) {
    this.setMode('cine', world);
  }
  // Immediate manual take-over without fighting the user.
  yieldToManual() {
    if (this.mode === 'free') return;
    this.setMode('free', this._boundWorld);
  }
  // director memory: queued events, recent subjects, story axis
  resetDirector(nextPovAt) {
    this.events = []; this.recentRouts = []; this.recentTypes = []; this.recentRegs = [];
    this.anticipatedRegs = new WeakMap(); this.subjectCooldown = new WeakMap();
    this.chargeCooldown = new WeakMap(); this.waverCooldown = new WeakMap(); this.clashCooldown = new WeakMap();
    this.curSubjectKey = null; this.subjectDwell = 0;
    this.nextPovAt = Number.isFinite(nextPovAt) ? nextPovAt : 55;
    this.dangerT = 0;
    this.axisX = 0; this.axisZ = 1; this.axisSide = 1;
    this.firstClashT = null; this.lastRoutWideT = -99;
  }
  onEvent(type, data, world) {
    const spec = EVENT_SPEC[type];
    if (!spec || !data || typeof data !== 'object') return;
    const now = this.storyTime(world);
    let x = NaN, z = NaN, subject = null, reg = null, gate = null;
    if (type === 'gatebreak') {
      gate = data; x = data.cx; z = data.cz;
    } else if (type === 'ladder') {
      x = data.footX ?? data.cx ?? data.x; z = data.footZ ?? data.cz ?? data.z;
    } else if (type === 'rout' || type === 'standardlost' || type === 'charge' || type === 'wavering' || type === 'breaking') {
      reg = data;
      x = Number.isFinite(data.cx) ? data.cx : data.x;
      z = Number.isFinite(data.cz) ? data.cz : data.z;
    } else {
      subject = data.subject || data;
      reg = data.reg || (subject && subject.reg) || null;
      x = Number.isFinite(data.x) ? data.x : (Number.isFinite(data.cx) ? data.cx : (reg && Number.isFinite(reg.cx) ? reg.cx : NaN));
      z = Number.isFinite(data.z) ? data.z : (Number.isFinite(data.cz) ? data.cz : (reg && Number.isFinite(reg.cz) ? reg.cz : NaN));
    }
    if (!Number.isFinite(x) || !Number.isFinite(z)) return;
    if (type === 'rout') {
      this.recentRouts.push({ x, z, t: now });
      this.recentRouts = this.recentRouts.filter(r => now - r.t <= 16);
      // Several neighbouring routs -> widen out to show the collapsing flank
      if (this.recentRouts.length >= 2 && now - this.lastRoutWideT > 14) {
        const near = this.recentRouts.filter(r => Math.hypot(r.x - x, r.z - z) < 130);
        if (near.length >= 2) {
          let sx = 0, sz = 0;
          for (const r of near) { sx += r.x; sz += r.z; }
          this.lastRoutWideT = now;
          this.pushEvent('rout_cascade', {
            x: sx / near.length, z: sz / near.length, reg, weight: 8.2, ttl: 9, interrupt: true,
          }, now);
        }
      }
    }
    this.pushEvent(type, { x, z, subject, reg, gate, weight: spec.weight, ttl: spec.ttl, interrupt: spec.interrupt }, now);
  }
  // Centroids of surviving regiments per team (for story-arc vistas and framing).
  armyCentres(world) {
    const out = [{ x: 0, z: 0, n: 0 }, { x: 0, z: 0, n: 0 }];
    const regs = world && Array.isArray(world.regs) ? world.regs : [];
    for (const r of regs) {
      if (!r || !Number.isFinite(r.alive) || r.alive <= 0) continue;
      if (!Number.isFinite(r.cx) || !Number.isFinite(r.cz)) continue;
      const c = out[r.team];
      if (!c) continue;
      c.x += r.cx * r.alive; c.z += r.cz * r.alive; c.n += r.alive;
    }
    for (const c of out) if (c.n > 0) { c.x /= c.n; c.z /= c.n; }
    return out;
  }
  // Update the smoothed battle axis (team 0 -> team 1) to maintain the 180-degree rule.
  updateBattleAxis(world, dt) {
    const ac = this.armyCentres(world);
    if (ac[0].n > 0 && ac[1].n > 0) {
      let dx = ac[1].x - ac[0].x, dz = ac[1].z - ac[0].z;
      const dl = Math.hypot(dx, dz);
      if (dl > 5 && Number.isFinite(dl)) {
        dx /= dl; dz /= dl;
        const e = 1 - Math.exp(-dt * 0.4);
        this.axisX += (dx - this.axisX) * e;
        this.axisZ += (dz - this.axisZ) * e;
        const nl = Math.hypot(this.axisX, this.axisZ) || 1;
        this.axisX /= nl; this.axisZ /= nl;
      }
    }
  }
  // Return +1 or -1 for s.side so the camera stays on this.axisSide of the battle axis.
  consistentSide(a) {
    const sx = -this.axisZ * this.axisSide, sz = this.axisX * this.axisSide;
    if (!a || !Number.isFinite(a.heading)) return this.axisSide;
    const fx = Math.sin(a.heading), fz = Math.cos(a.heading);
    const rx = -fz, rz = fx;
    return (sx * rx + sz * rz) >= 0 ? 1 : -1;
  }
  // Choose a shot type from pool avoiding recent repeats; when crossing the axis, use a high bridge shot.
  pickShotType(pool, crossAxis = false) {
    if (crossAxis) return camRand() < 0.5 ? 'high' : 'crane';
    const last = this.recentTypes[this.recentTypes.length - 1];
    const prev2 = this.recentTypes.slice(-2);
    let fresh = pool.filter(t => !prev2.includes(t));
    if (!fresh.length) fresh = pool.filter(t => t !== last);
    if (!fresh.length) fresh = pool;
    return fresh[Math.floor(camRand() * fresh.length)];
  }
  recordShot(type, reg) {
    this.recentTypes.push(type);
    if (this.recentTypes.length > 4) this.recentTypes.shift();
    if (reg) {
      this.recentRegs.push(reg);
      if (this.recentRegs.length > 3) this.recentRegs.shift();
    }
  }
  beginTransition(urgent = false) {
    if (this.first) { this.cut = true; this.transT = 1; return; }
    this.cut = false;
    this.transT = 0;
    this.transDur = urgent ? 0.55 : 1.05;
  }
  setMode(m, world) {
    if (world) this.bindWorld(world);
    const prev = this.mode;
    if (m === 'overview' && world) {
      // start over the busiest spot, looking north over the Legion's back
      this.tour = null; this.tourT = 0;
      this.nextStop(world, true);
      this.yaw = Math.PI; this.pitch = 0.95; this.first = true;
    } else if (m === 'free' && prev !== 'free' && prev !== 'overview') {
      // hand control back from wherever the camera currently is (if initialized and finite)
      if (!this.first && isFiniteVec3(this.smoothPos) && isFiniteVec3(this.smoothLook)) {
        this.target.copy(this.smoothLook);
        this.target.y = 0;
        const d = new THREE.Vector3().subVectors(this.smoothPos, this.smoothLook);
        const len = d.length();
        if (Number.isFinite(len) && len > 0.001) {
          this.dist = clamp(len, 8, 300);
          this.yaw = Math.atan2(d.x, d.z);
          this.pitch = clamp(Math.asin(clamp(d.y / len, -1, 1)), 0.05, 1.4);
        }
      }
    }
    this.mode = m;
    this.shotT = 0;
    if (m === 'cine' && prev !== 'cine') {
      this.beginTransition(false);
    }
    if (m === 'pov' && world) {
      if (!this.follow || !isActive(this.follow) || !hasFinitePos(this.follow)) {
        this.follow = this.pickPovCandidate(world, this.follow);
      }
      this.povDeadT = 0;
      this.cut = true;
    }
    if (m === 'follow' && world && (!this.follow || !isActive(this.follow) || !hasFinitePos(this.follow))) {
      this.follow = this.pickInteresting(world);
    }
    if (prev !== m && typeof this.onModeChange === 'function') {
      this.onModeChange(m);
    }
  }
  setFov(targetFov, dt) {
    if (!this.camera || !Number.isFinite(this.camera.fov) || !Number.isFinite(targetFov)) return;
    const next = Math.abs(this.camera.fov - targetFov) < 0.05
      ? targetFov
      : lerp(this.camera.fov, targetFov, 1 - Math.exp(-dt * 8));
    if (next !== this.camera.fov && Number.isFinite(next)) {
      this.camera.fov = next;
      if (this.camera.updateProjectionMatrix) this.camera.updateProjectionMatrix();
    }
  }
  // Pick a soldier suited for first-person POV: ladder climber, charging rider, or front-rank fighter.
  pickPovCandidate(world, preferred = null, strict = false) {
    if (!strict && preferred && isActive(preferred) && hasFinitePos(preferred)) return preferred;
    if (!strict && preferred && preferred.reg && preferred.reg.alive > 0 && Array.isArray(preferred.reg.agents)) {
      for (const m of preferred.reg.agents) if (m && isActive(m) && hasFinitePos(m)) return m;
    }
    const agents = world && Array.isArray(world.agents) ? world.agents : [];
    const cands = [];
    for (const a of agents) {
      if (!a || !isActive(a) || !hasFinitePos(a)) continue;
      let s = 0;
      const r = a.reg;
      if (a.climbing) s = 8.5;
      else if ((a.kind === K_CAV || a.kind === K_CHR) && a.mode === 'charge') s = 7.5;
      else if (a.kind === K_INF && r && a.slot < r.cols && (r.charging || (a.target && a.tdist < 6))) s = 6.8;
      else if (!strict && a.target && a.tdist < 6) s = 4.0;
      if (s > 0) {
        if (r && this.recentRegs.includes(r)) s -= 1.8;
        cands.push([s + camRand() * 1.5, a]);
      }
    }
    if (cands.length) {
      cands.sort((x, y) => y[0] - x[0]);
      return cands[Math.floor(camRand() * Math.min(8, cands.length))][1];
    }
    return strict ? null : this.pickInteresting(world);
  }
  // Position camera at a soldier's eye with smoothed facing yaw, stride bob, and wider 75-deg FOV.
  povFrame(a, dt, cut) {
    if (!a || !hasFinitePos(a)) return;
    const hasRag = a.rag && a.rag.x && Number.isFinite(a.rag.x[0]) && Number.isFinite(a.rag.x[2]);
    const ax = hasRag ? a.rag.x[0] : a.x;
    const az = hasRag ? a.rag.x[2] : a.z;
    const baseY = Number.isFinite(a.y) ? a.y : safeGround(ax, az);
    const ay = hasRag && Number.isFinite(a.rag.x[1])
      ? (a.rag.x[1] - 0.9)
      : (a.climbing ? baseY : Math.max(baseY, safeGround(ax, az)));
    const eyeH = a.kind === K_INF ? 1.60 : a.kind === K_ELE ? 4.25 : a.kind === K_CHR ? 2.15 : 2.42;
    const heading = Number.isFinite(a.heading) ? a.heading : 0;
    if (cut || !Number.isFinite(this.povYaw)) this.povYaw = heading;
    else this.povYaw = wrapAngle(this.povYaw + wrapAngle(heading - this.povYaw) * (1 - Math.exp(-dt * 8)));
    const sp = Math.hypot(finiteNum(a.vx, 0), finiteNum(a.vz, 0));
    this.povBobT += dt * (a.kind === K_INF ? 10 : 12) * clamp(sp / 4, 0.2, 1.8);
    const bobY = Math.sin(this.povBobT) * clamp(sp * 0.014, 0, 0.08);
    const bobX = Math.cos(this.povBobT * 0.5) * clamp(sp * 0.008, 0, 0.04);
    const fx = Math.sin(this.povYaw), fz = Math.cos(this.povYaw);
    const rx = -fz, rz = fx;
    this.pos.set(ax + fx * 0.22 + rx * bobX, ay + eyeH + bobY, az + fz * 0.22 + rz * bobX);
    const pitchOff = a.climbing ? 0.35 : a.kind === K_ELE ? -0.18 : a.kind === K_CAV ? -0.06 : -0.02;
    this.look.set(this.pos.x + fx * 18, this.pos.y + pitchOff * 18, this.pos.z + fz * 18);
    this.povAgent = a;
    this.setFov(75, dt);
    if (cut) { this.smoothPos.copy(this.pos); this.smoothLook.copy(this.look); }
    this.apply(dt, 24);
  }
  frameAll(world) { return frameAll(world); }
  nextStop(world, jump) { nextStop(this, world, jump, camRand, camRange); }
  followAgent(a) {
    if (!a || !hasFinitePos(a)) return;
    const prev = this.mode;
    this.follow = a;
    this.mode = 'follow';
    if (prev !== 'follow' && typeof this.onModeChange === 'function') this.onModeChange('follow');
  }

  // a living general or wing commander with the enemy at his horse's head, wounded, or just hit
  commanderInDanger(world) {
    const armies = world && Array.isArray(world.armies) ? world.armies : [];
    const now = this.storyTime(world);
    let best = null, bs = 0;
    for (const army of armies) {
      if (!army) continue;
      const wings = Array.isArray(army.wings) ? army.wings : [];
      for (const c of [army.general, ...wings.map(w => w && w.commander)]) {
        if (!c || !isActive(c) || !hasFinitePos(c) || !c.crew || !c.crew[0] || !c.crew[0].alive) continue;
        const r = c.crew[0];
        let s = 0;
        const e = typeof world.nearestEnemy === 'function' ? world.nearestEnemy(c, 22) : null;
        if (e && hasFinitePos(e)) s += 3 + (22 - Math.hypot(e.x - c.x, e.z - c.z)) * 0.2;
        if (Number.isFinite(r.hp) && Number.isFinite(r.maxHp) && r.maxHp > 0 && r.hp < r.maxHp * 0.6) s += 2;
        if (now - finiteNum(c.lastHitT, -10) < 4) s += 2;
        if (s > 0 && c.rank >= 3) s += 2; // the general above all
        if (s > bs) { bs = s; best = c; }
      }
    }
    return bs >= 3 ? best : null;
  }
  // Detect charging cavalry/elephants/chariots 2-4 s before impact for an anticipation cut.
  findIncomingCharge(world) {
    const regs = world && Array.isArray(world.regs) ? world.regs : [];
    const now = this.storyTime(world);
    let best = null, bestTti = 99;
    for (const r of regs) {
      if (!r || !Array.isArray(r.agents) || r.alive <= 0 || r.order !== 'charge') continue;
      const tr = r.targetReg;
      if (!tr || tr.alive <= 0 || !Number.isFinite(tr.cx) || !Number.isFinite(tr.cz)) continue;
      const lastT = this.anticipatedRegs.get(r);
      if (lastT !== undefined && now - lastT < 16) continue;
      let lead = null, bestD = 1e9;
      for (const m of r.agents) {
        if (!m || !isActive(m) || !hasFinitePos(m)) continue;
        if (m.kind !== K_CAV && m.kind !== K_ELE && m.kind !== K_CHR) break;
        if (m.mode !== 'charge') continue;
        const d = Math.hypot(tr.cx - m.x, tr.cz - m.z);
        if (d < bestD) { bestD = d; lead = m; }
      }
      if (!lead) continue;
      const dx = tr.cx - lead.x, dz = tr.cz - lead.z, dist = Math.hypot(dx, dz) || 1;
      const vClose = (finiteNum(lead.vx, 0) * dx + finiteNum(lead.vz, 0) * dz) / dist;
      if (vClose < 4.5) continue;
      const tti = Math.max(0, dist - 6) / vClose;
      if (tti >= 2.0 && tti <= 4.2 && tti < bestTti) {
        bestTti = tti;
        best = { subject: lead, reg: r, targetReg: tr, tti };
      }
    }
    return best;
  }
  // Automatically detect story beats directly from world state (charges, skirmish clashes, wavering/breaking).
  scanStoryMoments(world, now) {
    const regs = world && Array.isArray(world.regs) ? world.regs : [];
    if (!regs.length) return;
    const activeRegs = [];
    for (const r of regs) {
      if (!r || !Number.isFinite(r.alive) || r.alive <= 0) continue;
      if (!Number.isFinite(r.cx) || !Number.isFinite(r.cz)) continue;
      activeRegs.push(r);
    }
    if (!activeRegs.length) return;

    // 1. Wavering / breaking formations
    let bestWaver = null, bestWaverScore = 0;
    for (const r of activeRegs) {
      const lastT = this.waverCooldown.get(r);
      if (lastT !== undefined && now - lastT < 24) continue;
      const isRouting = r.order === 'rout';
      let fleeing = 0, sampled = 0;
      if (Array.isArray(r.agents) && r.agents.length) {
        const step = Math.max(1, Math.floor(r.agents.length / 20));
        for (let i = 0; i < r.agents.length; i += step) {
          const a = r.agents[i];
          if (a && isActive(a)) { sampled++; if (a.fleeing) fleeing++; }
        }
      }
      const fleeFrac = sampled > 0 ? fleeing / sampled : 0;
      const morale = Number.isFinite(r.morale) ? r.morale : 1;
      const isBreaking = isRouting || fleeFrac >= 0.35;
      const isWavering = !isBreaking && (morale < 0.48 || fleeFrac >= 0.15);
      if (!isBreaking && !isWavering) continue;
      const score = (isBreaking ? 10 : 5) + (1 - clamp(morale, 0, 1)) * 4 + fleeFrac * 3;
      if (score > bestWaverScore) {
        bestWaverScore = score;
        bestWaver = { r, type: isBreaking ? 'breaking' : 'wavering' };
      }
    }
    if (bestWaver && (!this.shot || this.shot.a?.reg !== bestWaver.r)) {
      const { r, type } = bestWaver;
      this.waverCooldown.set(r, now);
      const spec = EVENT_SPEC[type];
      this.pushEvent(type, { x: r.cx, z: r.cz, reg: r, weight: spec.weight, ttl: spec.ttl, interrupt: spec.interrupt }, now);
    }

    // 2. Active charges / cavalry closing (beyond the 2-4.2 s anticipation window)
    let bestCharge = null, bestChargeScore = 0;
    for (const r of activeRegs) {
      if (!r.charging && r.order !== 'charge') continue;
      const lastT = this.chargeCooldown.get(r);
      if (lastT !== undefined && now - lastT < 18) continue;
      const tr = r.targetReg;
      if (!tr || tr.alive <= 0 || !Number.isFinite(tr.cx) || !Number.isFinite(tr.cz)) continue;
      const dist = Math.hypot(tr.cx - r.cx, tr.cz - r.cz);
      if (dist < 10 || dist > 75) continue;
      let lead = null, spd = 0;
      if (Array.isArray(r.agents)) {
        for (const m of r.agents) {
          if (!m || !isActive(m) || !hasFinitePos(m)) continue;
          const v = Math.hypot(finiteNum(m.vx, 0), finiteNum(m.vz, 0));
          if (v > spd) { spd = v; lead = m; }
          if (lead && spd >= 4.5 && (m.kind === K_CAV || m.kind === K_ELE || m.kind === K_CHR)) break;
        }
      }
      if (!lead || spd < 2.2) continue;
      const dx = tr.cx - lead.x, dz = tr.cz - lead.z, dl = Math.hypot(dx, dz) || 1;
      const vClose = (finiteNum(lead.vx, 0) * dx + finiteNum(lead.vz, 0) * dz) / dl;
      if (vClose < 1.8) continue;
      const cavBonus = (lead.kind === K_CAV || lead.kind === K_ELE || lead.kind === K_CHR) ? 4 : 0;
      const score = cavBonus + vClose + (75 - dist) * 0.05;
      if (score > bestChargeScore) {
        bestChargeScore = score;
        bestCharge = { r, lead, tr };
      }
    }
    if (bestCharge) {
      this.chargeCooldown.set(bestCharge.r, now);
      const spec = EVENT_SPEC.closing_charge;
      this.pushEvent('closing_charge', {
        x: bestCharge.lead.x, z: bestCharge.lead.z, subject: bestCharge.lead, reg: bestCharge.r,
        targetReg: bestCharge.tr, weight: spec.weight, ttl: spec.ttl, interrupt: spec.interrupt,
      }, now);
    }

    // 3. Hottest skirmish / melee clash
    let bestClash = null, bestClashScore = 0;
    for (let i = 0; i < activeRegs.length; i++) {
      const r = activeRegs[i];
      if (!r.engaged && !r.skirmishing) continue;
      const lastT = this.clashCooldown.get(r);
      if (lastT !== undefined && now - lastT < 22) continue;
      let foe = null, fd = 38;
      for (let j = 0; j < activeRegs.length; j++) {
        const o = activeRegs[j];
        if (o.team === r.team) continue;
        const d = Math.hypot(o.cx - r.cx, o.cz - r.cz);
        if (d < fd) { fd = d; foe = o; }
      }
      if (!foe) continue;
      const score = Math.min(80, r.alive + foe.alive) * 0.08 + (38 - fd) * 0.12 + (r.engaged ? 2 : 0);
      if (score > bestClashScore) {
        bestClashScore = score;
        bestClash = { r, foe };
      }
    }
    if (bestClash) {
      const { r, foe } = bestClash;
      this.clashCooldown.set(r, now);
      this.clashCooldown.set(foe, now);
      const spec = EVENT_SPEC.clash;
      this.pushEvent('clash', {
        x: (r.cx + foe.cx) * 0.5, z: (r.cz + foe.cz) * 0.5, reg: r, targetReg: foe,
        weight: spec.weight, ttl: spec.ttl, interrupt: spec.interrupt,
      }, now);
    }
  }
  pickInteresting(world) {
    const agents = world && Array.isArray(world.agents) ? world.agents : [];
    const now = this.storyTime(world);
    const cands = [];
    for (const a of agents) {
      if (!a || !isActive(a) || !hasFinitePos(a)) continue;
      let s = 0;
      const sp = Math.hypot(finiteNum(a.vx, 0), finiteNum(a.vz, 0));
      const r = a.reg;
      if (a.kind === K_CAV && a.mode === 'charge') s += 3 + sp * 0.3;
      if (a.kind === K_ELE && a.mode === 'charge') s += 4;
      if (a.kind === K_CHR && a.mode === 'charge') s += 3;
      if (a.kind === K_INF) {
        if (r && r.charging && sp > 3) s += 2;
        if (a.target && a.tdist < 6) s += 2.5;
        if (r && a.slot < r.cols) s += 0.5; // front rank
      }
      if (a.climbing) s += 5;
      if (a.swimming) s += 2;
      if (a.job) s += 1.5;
      if (a.kind === 5 && (a.mode === 'batter' || a.mode === 'approach')) s += 4;
      if (a.rank >= 2 && a.target) s += 3;
      const sk = this.subjectKey(a, r);
      if (this.isSubjectOnCooldown(sk, now) || (sk && sk === this.curSubjectKey)) s -= 8.0;
      else if (r && this.recentRegs.includes(r)) s -= 2.2;
      if (s > 0) cands.push([s + camRand() * 2, a]);
    }
    if (!cands.length) {
      const al = agents.filter(a => a && isActive(a) && hasFinitePos(a));
      return al.length ? al[Math.floor(camRand() * al.length)] : null;
    }
    cands.sort((x, y) => y[0] - x[0]);
    return cands[Math.floor(camRand() * Math.min(12, cands.length))][1];
  }

  update(dt, world) {
    const safeDt = Number.isFinite(dt) && dt > 0 ? dt : 0;
    if (world) {
      this.bindWorld(world);
      this._storyClock = Number.isFinite(world.time) ? world.time : (this._storyClock + safeDt);
    } else {
      this._storyClock += safeDt;
    }
    const now = this.storyTime(world);
    const k = this.keys;
    if (this.mode === 'overview') {
      if (!world) return;
      // glide to the next crowd and turn slowly round it
      this.tourT -= safeDt;
      if (this.tourT <= 0 || !this.tour) this.nextStop(world, false);
      const t = this.tour;
      if (t) {
        const e = 1 - Math.exp(-safeDt * 0.45);
        this.target.x += (t.x - this.target.x) * e; this.target.z += (t.z - this.target.z) * e;
        this.dist += (t.dist - this.dist) * e;
        this.yaw += t.spin * safeDt;
        this.yaw += (Math.PI - this.yaw) * safeDt * 0.02; // never far from looking north
        this.overviewDist = Math.max(this.dist, t.dist);
      }
    }
    if (this.mode === 'free' || this.mode === 'overview') {
      this.povAgent = null;
      this.setFov(this.baseFov, safeDt);
      const sp = Math.max(1, finiteNum(this.dist, 95)) * 0.9 * safeDt * (k.has('ShiftLeft') ? 3 : 1);
      const fx = -Math.sin(this.yaw), fz = -Math.cos(this.yaw);
      const rx = -fz, rz = fx;
      if (k.has('KeyW') || k.has('ArrowUp')) { this.target.x += fx * sp; this.target.z += fz * sp; }
      if (k.has('KeyS') || k.has('ArrowDown')) { this.target.x -= fx * sp; this.target.z -= fz * sp; }
      if (k.has('KeyD') || k.has('ArrowRight')) { this.target.x += rx * sp; this.target.z += rz * sp; }
      if (k.has('KeyA') || k.has('ArrowLeft')) { this.target.x -= rx * sp; this.target.z -= rz * sp; }
      if (k.has('KeyQ')) this.yaw += safeDt * 1.4;
      if (k.has('KeyE')) this.yaw -= safeDt * 1.4;
      if (k.has('KeyR')) this.pitch = clamp(this.pitch + safeDt, 0.03, 1.45);
      if (k.has('KeyF')) this.pitch = clamp(this.pitch - safeDt, 0.03, 1.45);
      this.target.x = clamp(finiteNum(this.target.x, 0), -450, 450);
      this.target.z = clamp(finiteNum(this.target.z, 0), -450, 450);
      this.target.y = safeGround(this.target.x, this.target.z);
      const cp = Math.cos(this.pitch);
      this.pos.set(
        this.target.x + Math.sin(this.yaw) * cp * this.dist,
        this.target.y + Math.sin(this.pitch) * this.dist + 1.5,
        this.target.z + Math.cos(this.yaw) * cp * this.dist,
      );
      this.look.copy(this.target); this.look.y += 1.5;
      this.apply(safeDt, this.touches && this.touches.size ? 45 : 12); // under a finger the ground keeps up with it
      return;
    }
    if (!world) return;
    if (this.mode === 'pov') {
      let a = this.follow;
      if (!a || a.state === 4 || !hasFinitePos(a)) {
        this.follow = a = this.pickPovCandidate(world, a, false);
        this.povDeadT = 0; this.cut = true;
      } else if (!isActive(a)) {
        this.povDeadT += safeDt;
        if (this.povDeadT > 1.1) {
          this.follow = a = this.pickPovCandidate(world, a, false);
          this.povDeadT = 0; this.cut = true;
        }
      } else {
        this.povDeadT = 0;
      }
      if (!a) { this.povAgent = null; this.setFov(this.baseFov, safeDt); return; }
      this.povFrame(a, safeDt, this.cut);
      this.cut = false;
      return;
    }
    if (this.mode === 'follow') {
      this.povAgent = null;
      this.setFov(this.baseFov, safeDt);
      const a = this.follow;
      if (!a || a.state === 4 || !hasFinitePos(a)) { this.follow = this.pickInteresting(world); return; }
      const hasRag = a.rag && a.rag.x && Number.isFinite(a.rag.x[0]) && Number.isFinite(a.rag.x[2]);
      const ax = hasRag ? a.rag.x[0] : a.x, az = hasRag ? a.rag.x[2] : a.z;
      const gy = safeGround(ax, az);
      const h = a.kind === K_INF ? 2.6 : a.kind === K_ELE ? 5.5 : 3.2;
      const back = a.kind === K_INF ? 6 : a.kind === K_ELE ? 14 : 9;
      const heading = Number.isFinite(a.heading) ? a.heading : 0;
      const fx = Math.sin(heading), fz = Math.cos(heading);
      if (k.has('KeyQ')) this.yaw += safeDt * 1.4;
      if (k.has('KeyE')) this.yaw -= safeDt * 1.4;
      const orbit = this.yaw - Math.PI;
      const ox = -(fx * Math.cos(orbit) - fz * Math.sin(orbit)), oz = -(fz * Math.cos(orbit) + fx * Math.sin(orbit));
      this.pos.set(ax + ox * back, gy + h + 0.8, az + oz * back);
      this.look.set(ax + fx * 8, gy + 1.0, az + fz * 8);
      this.apply(safeDt, 4);
      if (!isActive(a)) {
        this.shotT += safeDt;
        if (this.shotT > 3.5) { this.follow = this.pickInteresting(world); this.shotT = 0; }
      }
      return;
    }
    // cinematic story-following director
    const regs = Array.isArray(world.regs) ? world.regs : [];
    this.shotT -= safeDt;
    this.updateBattleAxis(world, safeDt);
    // Track continuous dwell on the same subject and cap at ~14 s so the camera moves on
    const activeKey = this.shot && !this.shot.anchor && !this.shot.boat ? this.subjectKey(this.shot.a, this.shot.a && this.shot.a.reg) : null;
    if (activeKey && activeKey === this.curSubjectKey) {
      this.subjectDwell += safeDt;
    } else {
      this.curSubjectKey = activeKey;
      this.subjectDwell = activeKey ? safeDt : 0;
    }
    const dwellExceeded = Boolean(activeKey && this.subjectDwell >= 14.0);
    if (dwellExceeded) {
      if (isObjectKey(activeKey)) this.subjectCooldown.set(activeKey, now + 22);
      this.shotT = 0;
    }
    // Story arc: battle end -> winner vista; deploy -> vista over both formations
    if (world.ended) {
      if (!this.shot || this.shot.type !== 'winnerVista') {
        const cnt = typeof world.counts === 'function' ? world.counts() : [0, 0];
        const winTeam = finiteNum(cnt[0], 0) >= finiteNum(cnt[1], 0) ? 0 : 1;
        const ac = this.armyCentres(world);
        const w = ac[winTeam].n > 0 ? ac[winTeam] : { x: 0, z: 0 };
        this.shot = { anchor: true, type: 'winnerVista', winTeam, fx: w.x, fz: w.z, span: 65, importance: 12, t: 0, ang: camRand() * 6.28 };
        this.shotT = 999;
        this.beginTransition(false);
      }
    } else if (world.phase === 'deploy') {
      if (!this.shot || this.shot.type !== 'deployVista') {
        const f = this.frameAll(world) || { x: 0, z: 0, dist: 140 };
        this.shot = { anchor: true, type: 'deployVista', fx: f.x, fz: f.z, span: clamp(f.dist * 0.75, 70, 180), importance: 1, t: 0, ang: Math.PI * 0.65 };
        this.shotT = 999;
        this.beginTransition(false);
      }
    } else {
      if (this.shot && this.shot.type === 'deployVista') { this.shot = null; this.shotT = 0; }
      // Detect first sustained engagement to move closer onto the frontline clash
      if (this.firstClashT === null) {
        let engRegs = 0;
        for (const r of regs) if (r && r.alive > 0 && r.engaged) engRegs++;
        if (engRegs >= 2) {
          this.firstClashT = now;
          if (this.shot && (this.shot.type === 'wide' || this.shot.type === 'vista')) this.shotT = Math.min(this.shotT, 0.5);
        }
      }
    }
    const inOpeningClash = this.firstClashT !== null && now - this.firstClashT < 18;
    // Periodically scan world state for story beats (commanders, charges, clashes, wavering/breaking)
    this.dangerT = (this.dangerT || 0) - safeDt;
    if (this.dangerT <= 0) {
      this.dangerT = 0.6;
      const cmd = this.commanderInDanger(world);
      const cmdKey = cmd ? this.subjectKey(cmd, cmd.reg) : null;
      if (cmd && cmd !== (this.shot && this.shot.a) && !this.isSubjectOnCooldown(cmdKey, now)) {
        const spec = EVENT_SPEC.commander_danger;
        this.pushEvent('commander_danger', { x: cmd.x, z: cmd.z, subject: cmd, reg: cmd.reg, weight: spec.weight, ttl: spec.ttl, interrupt: true }, now);
      }
      const inc = this.findIncomingCharge(world);
      if (inc) {
        this.anticipatedRegs.set(inc.reg, now);
        this.pushEvent('anticipate', {
          x: inc.targetReg.cx, z: inc.targetReg.cz, subject: inc.subject, reg: inc.reg, targetReg: inc.targetReg,
          weight: 7.4, ttl: 3.5, interrupt: true,
        }, now);
      }
      if (world.phase !== 'deploy' && !world.ended) {
        this.scanStoryMoments(world, now);
      }
    }
    // Check whether the current subject disappeared; try staying on the same regiment before cutting away
    let subjectGone = false;
    if (this.shot && !this.shot.boat && !this.shot.anchor) {
      const a = this.shot.a;
      if (!a || a.state === 4 || !hasFinitePos(a)) {
        let replacement = null;
        if (a && a.reg && Array.isArray(a.reg.agents)) {
          for (const m of a.reg.agents) {
            if (m && isActive(m) && hasFinitePos(m)) { replacement = m; break; }
          }
        }
        if (replacement) this.shot.a = replacement;
        else subjectGone = true;
      }
    }
    // Check whether a high-priority event should interrupt the current shot (respecting minimum hold times)
    const curElapsed = this.shot ? finiteNum(this.shot.t, 0) : 99;
    const curImp = this.shot ? finiteNum(this.shot.importance, 0) : 0;
    const topEv = this.peekBestEvent(now);
    const canCutOrdinary = curElapsed >= MIN_HOLD_ORDINARY;
    const shouldInterrupt = topEv && topEv.ev.interrupt && (
      (topEv.score >= 9.0 && curElapsed >= MIN_HOLD_URGENT && curImp < 9.0) ||
      (curElapsed >= MIN_HOLD_INTERRUPT && topEv.score > curImp + 2.0)
    );
    if (shouldInterrupt || subjectGone || dwellExceeded || (this.shotT <= 0 && canCutOrdinary) || !this.shot) {
      // Schedule a cinematic POV cut roughly once every 60-90 s during battle when a good candidate exists
      const emergency = Boolean(topEv && topEv.score >= 9.0);
      const povDue = world.phase === 'battle' && !world.ended && !emergency && now >= this.nextPovAt;
      const povCand = povDue ? this.pickPovCandidate(world, null, true) : null;
      if (povCand) {
        this.shot = { a: povCand, type: 'pov', importance: 5.0, t: 0, side: 1, ang: 0 };
        this.recordShot('pov', povCand.reg);
        this.nextPovAt = now + camRange(60, 90);
        this.shotT = camRange(5.0, 6.5);
        this.cut = true;
      } else {
        const ev = this.popBestEvent(now);
        const L = world.landing;
        const boats = L && Array.isArray(L.boats) ? L.boats.filter(b => b && (b.state === 'out' || b.state === 'unload')) : [];
        const fighting = regs.some(r => r && r.engaged);
        if (ev) {
          const dwell = clamp(5.0 + ev.score * 0.45, 5.5, 11.0);
          const urgent = ev.score >= 9.0;
          if (ev.type === 'gatebreak' && ev.gate && Number.isFinite(ev.gate.cx) && Number.isFinite(ev.gate.cz)) {
            // Gate breach hold: anchor to the shattered gate until troops finish pouring through
            this.shot = {
              anchor: true, gate: ev.gate, evType: 'gatebreak', importance: 10.5,
              type: 'gatebreach', side: camRand() < 0.5 ? 1 : -1, t: 0, quietT: 0, maxHold: 22, ang: camRand() * 6.28,
            };
            this.shotT = 6.5;
            this.beginTransition(true);
          } else if (ev.type === 'rout_cascade' || ev.type === 'clash') {
            // Several neighbouring routs or a major clash: frame the whole engagement cleanly
            const span = ev.type === 'rout_cascade' ? 95 : 58;
            this.shot = {
              anchor: true, evType: ev.type, importance: ev.score,
              type: 'wide', fx: ev.x, fz: ev.z, span, side: camRand() < 0.5 ? 1 : -1, t: 0, ang: camRand() * 6.28,
            };
            this.shotT = camRange(8, 11);
            this.beginTransition(false);
          } else if ((ev.type === 'anticipate' || ev.type === 'closing_charge') && ev.subject && ev.targetReg) {
            // Anticipation shot: plant behind the receiving line watching the charge thunder in
            this.shot = {
              a: ev.subject, tr: ev.targetReg, evType: ev.type, importance: ev.score,
              type: ev.type === 'anticipate' ? 'anticipate' : this.pickShotType(['anticipate', 'side', 'front']),
              side: this.consistentSide(ev.subject), t: 0, ang: 0,
            };
            this.recordShot(this.shot.type, ev.reg);
            this.shotT = camRange(5.5, 7.5);
            this.beginTransition(false);
          } else {
            const a = this.resolveEventAgent(ev, world);
            const evKey = a ? this.subjectKey(a, a.reg) : null;
            if (a && (!dwellExceeded || evKey !== activeKey)) {
              const types = (ev.type === 'rout' || ev.type === 'standardlost' || ev.type === 'wavering' || ev.type === 'breaking')
                ? ['high', 'crane', 'side']
                : ev.type === 'ladder'
                  ? ['side', 'high', 'crane']
                  : ['side', 'high', 'crane', 'chase'];
              const type = this.pickShotType(types);
              this.shot = {
                a, danger: ev.type === 'commander_danger', evType: ev.type, importance: ev.score,
                type, side: this.consistentSide(a), t: 0, ang: camRand() * 6.28,
              };
              this.recordShot(type, a.reg);
              this.shotT = dwell;
              this.beginTransition(urgent);
            } else {
              this.shot = null;
            }
          }
        } else if (boats.length && camRand() < (fighting ? 0.12 : 0.35)) {
          const b = boats[Math.floor(camRand() * boats.length)];
          const types = b.state === 'unload' ? ['beach', 'beach', 'boatHigh'] : ['boatChase', 'boatSide', 'boatHigh', 'boatFront'];
          this.shot = { boat: b, importance: 3.0, type: types[Math.floor(camRand() * types.length)], side: camRand() < 0.5 ? 1 : -1, t: 0, ang: camRand() * 6.28 };
          this.shotT = camRange(6.5, 9.5);
          this.beginTransition(false);
        } else this.shot = null; // an ordinary shot, picked below
      }
    }
    if (this.shot && this.shot.boat) { this.povAgent = null; this.setFov(this.baseFov, safeDt); this.boatShot(safeDt, world); return; }
    if (!this.shot || (!this.shot.anchor && (!this.shot.a || this.shot.a.state === 4 || !hasFinitePos(this.shot.a)))) {
      const a = this.pickInteresting(world);
      if (!a) return;
      const types = inOpeningClash
        ? ['chase', 'side', 'front', 'low']
        : (a.kind === K_INF ? ['chase', 'side', 'front', 'crane', 'high', 'side'] : ['chase', 'side', 'front', 'crane', 'low', 'high']);
      // Occasionally cross the battle axis, always bridging through a high/crane neutral shot
      const crossAxis = !inOpeningClash && camRand() < 0.12;
      if (crossAxis) this.axisSide = -this.axisSide;
      const type = this.pickShotType(types, crossAxis);
      this.shot = { a, importance: inOpeningClash ? 3.5 : 2.5, type, side: this.consistentSide(a), t: 0, ang: camRand() * 6.28 };
      this.shotT = camRange(6.0, 9.5);
      // now and then pull right back to show the whole engagement (suppressed during opening clash)
      if (!inOpeningClash && !crossAxis && camRand() < 0.2) {
        const r = a.reg;
        let er = null, ed = 1e9;
        if (r && Number.isFinite(r.cx) && Number.isFinite(r.cz)) for (const o of regs) {
          if (!o || o.team === r.team || o.alive === 0 || !Number.isFinite(o.cx) || !Number.isFinite(o.cz)) continue;
          const d = Math.hypot(o.cx - r.cx, o.cz - r.cz);
          if (d < ed) { ed = d; er = o; }
        }
        if (r && er) {
          const sh = this.shot;
          sh.type = this.pickShotType(['wide', 'vista']);
          sh.r = r; sh.er = er;
          sh.fx = (r.cx + er.cx) / 2; sh.fz = (r.cz + er.cz) / 2;     // middle of the clash
          sh.rx = r.cx; sh.rz = r.cz; sh.ex = er.cx; sh.ez = er.cz;
          sh.span = Math.max(40, Math.min(160, ed));                    // how far apart the two sides are
          // Keep vista on the consistent side of the battle axis
          const vx = er.cx - r.cx, vz = er.cz - r.cz;
          const vside = (-vz * (-this.axisZ * this.axisSide) + vx * (this.axisX * this.axisSide)) >= 0 ? 1 : -1;
          sh.side = vside;
          this.shotT = camRange(10, 14);
        }
      }
      this.recordShot(this.shot.type, a.reg);
      this.beginTransition(false);
    }
    const s = this.shot, a = s.a;
    s.t += safeDt;
    if (s.type === 'pov' && a) {
      if (!isActive(a) || !hasFinitePos(a)) { this.shotT = 0; this.povAgent = null; this.setFov(this.baseFov, safeDt); return; }
      this.povFrame(a, safeDt, this.cut);
      this.cut = false;
      return;
    }
    this.povAgent = null;
    this.setFov(this.baseFov, safeDt);
    if (s.type === 'gatebreach' && s.gate) {
      const g = s.gate;
      // Count active troops pouring through or fighting at the breach; release after ~4 quiet s
      const agents = Array.isArray(world.agents) ? world.agents : [];
      let pouring = 0;
      for (const ag of agents) {
        if (!ag || !isActive(ag) || !hasFinitePos(ag)) continue;
        if (Math.hypot(ag.x - g.cx, ag.z - g.cz) < 18 && (Math.hypot(finiteNum(ag.vx, 0), finiteNum(ag.vz, 0)) > 0.6 || ag.target)) pouring++;
      }
      if (pouring >= 3) s.quietT = 0;
      else s.quietT += safeDt;
      if (s.quietT < 4.0 && s.t < s.maxHold) this.shotT = Math.max(this.shotT, 0.5);
      else this.shotT = 0;
      const baseY = Number.isFinite(g.base) ? g.base : safeGround(g.cx, g.cz);
      const drift = clamp(s.t * 0.5, 0, 5);
      const px = g.cx + s.side * (11 + drift), pz = g.cz + 16;
      this.pos.set(px, Math.max(safeGround(px, pz), baseY) + 6.5, pz);
      this.look.set(g.cx, baseY + 2.2, g.cz - 2);
      this.settle(safeDt, 3.5, world);
      return;
    }
    if (s.type === 'deployVista' || s.type === 'winnerVista') {
      if (s.type === 'winnerVista') {
        const ac = this.armyCentres(world);
        const w = ac[s.winTeam];
        if (w && w.n > 0) {
          const e = 1 - Math.exp(-safeDt * 0.5);
          s.fx += (w.x - s.fx) * e; s.fz += (w.z - s.fz) * e;
        }
      }
      const R = s.type === 'deployVista' ? s.span * 0.95 : 58 + s.t * 1.2;
      const ang = s.ang + s.t * (s.type === 'deployVista' ? 0.045 : 0.06);
      const px = s.fx + Math.cos(ang) * R, pz = s.fz + Math.sin(ang) * R;
      const baseY = Math.max(safeGround(px, pz), safeGround(s.fx, s.fz));
      this.pos.set(px, baseY + (s.type === 'deployVista' ? 38 + s.span * 0.16 : 26 + s.t * 0.4), pz);
      this.look.set(s.fx, safeGround(s.fx, s.fz) + 2, s.fz);
      this.settle(safeDt, 2.5, world);
      return;
    }
    composeShot(this, s, a, safeDt);
    this.settle(safeDt, s.type === 'front' || s.type === 'anticipate' ? 30 : s.type === 'wide' || s.type === 'vista' ? 3 : 5, world);
  }
  // Sample both terrain and raster structures (walls, towers, houses) at the camera and
  // along the sightline ray, lifting the camera clear of walls, roofs, and ridges.
  ensureSightline(world) {
    const st = world && world.stage;
    if (!st || !st.terrain) return;
    const p = this.pos, l = this.look;
    if (!isFiniteVec3(p) || !isFiniteVec3(l)) return;
    const STRUCT = F_WALL | F_TOWER | F_HOUSE;
    const surfClear = (x, z) => {
      if (!Number.isFinite(x) || !Number.isFinite(z)) return 0;
      const th = st.terrain(x, z);
      const fh = st.floorAt ? st.floorAt(x, z) : th;
      const fl = st.flagAt ? st.flagAt(x, z) : 0;
      const extra = (fl & F_TOWER) ? 5.5 : (fl & STRUCT) ? 2.4 : 1.2; // towers carry roofs above their floor
      const base = Math.max(Number.isFinite(th) ? th : 0, Number.isFinite(fh) ? fh : 0);
      return base + extra;
    };
    // Keep the camera itself clear of walls, towers, merlons, and house roofs (2.2 m halo)
    let reqY = p.y;
    for (const [ox, oz] of [[0, 0], [2.2, 0], [-2.2, 0], [0, 2.2], [0, -2.2]]) {
      const c = surfClear(p.x + ox, p.z + oz);
      if (Number.isFinite(c) && c > reqY) reqY = c;
    }
    if (reqY > p.y) p.y = reqY;
    // Check sightline samples along camera -> look (stop slightly before subject on a wall)
    const steps = 7;
    for (let i = 1; i <= steps; i++) {
      const t = i / (steps + 1);
      if (t > 0.82 && st.flagAt && (st.flagAt(l.x, l.z) & STRUCT)) continue;
      const sx = p.x + (l.x - p.x) * t;
      const sz = p.z + (l.z - p.z) * t;
      const clearance = surfClear(sx, sz);
      const lineY = p.y * (1 - t) + l.y * t;
      if (clearance > lineY) {
        const need = (clearance - l.y * t) / (1 - t);
        if (Number.isFinite(need) && need > reqY) reqY = need;
      }
    }
    if (reqY > p.y && Number.isFinite(reqY)) p.y = Math.min(reqY, p.y + 35);
  }
  boatShot(dt, world) {
    const s = this.shot, b = s && s.boat;
    if (!b || !Number.isFinite(b.x) || !Number.isFinite(b.z)) { this.shotT = 0; return; }
    const WL = world && world.stage && Number.isFinite(world.stage.WL) ? world.stage.WL : 0;
    s.t += dt;
    const heading = Number.isFinite(b.heading) ? b.heading : 0;
    const len = Number.isFinite(b.len) ? b.len : 10;
    const fx = Math.sin(heading), fz = Math.cos(heading), rx = fz, rz = -fx;
    const bowX = b.x + fx * len * 0.5, bowZ = b.z + fz * len * 0.5;
    switch (s.type) {
      case 'boatChase':
        // astern and a little above: the boat's crowd and the beach ahead
        this.pos.set(b.x - fx * 15 + rx * 4 * s.side, WL + 5, b.z - fz * 15 + rz * 4 * s.side);
        this.look.set(b.x + fx * 14, WL + 1, b.z + fz * 14);
        break;
      case 'boatSide':
        this.pos.set(b.x + rx * 17 * s.side + fx * 5, WL + 2.6, b.z + rz * 17 * s.side + fz * 5);
        this.look.set(b.x + fx * 2, WL + 1, b.z + fz * 2);
        break;
      case 'boatFront': {
        // from the beach, looking out at the boats coming in
        const bx = Number.isFinite(b.dx) ? b.dx : b.x, bz = Number.isFinite(b.dz) ? b.dz : b.z;
        if (!Number.isFinite(s.px) || !Number.isFinite(s.pz)) { s.px = bx + rx * 10 * s.side; s.pz = bz + 9; }
        this.pos.set(s.px, safeGround(s.px, s.pz) + 1.8, s.pz);
        this.look.set(b.x, WL + 1.2, b.z);
        break;
      }
      case 'beach':
        // on the sand beside the bow as the men step out
        if (!Number.isFinite(s.px) || !Number.isFinite(s.pz)) { s.px = bowX + fx * 12 + rx * 9 * s.side; s.pz = bowZ + fz * 12 + rz * 9 * s.side; }
        this.pos.set(s.px, safeGround(s.px, s.pz) + 1.7, s.pz);
        this.look.set(bowX - fx * 1, WL + 0.9, bowZ - fz * 1);
        break;
      default: { // boatHigh: slow crane round the boat
        const ang = s.ang + s.t * 0.1;
        this.pos.set(b.x + Math.cos(ang) * 26, WL + 15 + s.t, b.z + Math.sin(ang) * 26);
        this.look.set(b.x, WL, b.z);
      }
    }
    this.settle(dt, s.type === 'beach' || s.type === 'boatFront' ? 30 : 5); // no sightline lift over water
  }
  // lift the sightline (when given the world), jump on initial frame, and damp smoothly on transitions
  settle(dt, stiffness, world) {
    if (world) this.ensureSightline(world);
    if (this.cut) {
      if (isFiniteVec3(this.pos)) this.smoothPos.copy(this.pos);
      if (isFiniteVec3(this.look)) this.smoothLook.copy(this.look);
      this.cut = false;
      this.transT = 1;
    }
    let eff = stiffness;
    if (this.transT < 1 && this.transDur > 0) {
      this.transT = Math.min(1, this.transT + (dt > 0 ? dt / this.transDur : 0));
      const ease = this.transT * this.transT * (3 - 2 * this.transT);
      eff = lerp(Math.min(stiffness, 2.8), stiffness, ease);
    }
    this.apply(dt, eff);
  }
  apply(dt, stiffness) {
    if (!isFiniteVec3(this.pos) || !isFiniteVec3(this.look)) return;
    const safeDt = Number.isFinite(dt) && dt > 0 ? dt : 0;
    const safeStiff = Number.isFinite(stiffness) && stiffness > 0 ? stiffness : 5;
    const snap = this.first || !isFiniteVec3(this.smoothPos) || !isFiniteVec3(this.smoothLook);
    const k = snap ? 1 : 1 - Math.exp(-safeStiff * safeDt);
    this.first = false;
    // the camera never goes under water, in any mode: the floor for the
    // camera height is the higher of the ground and the water surface
    // (+ margin). waterLevel() reads the stage's live WL, so the clamp
    // follows the flood as it rises; on a frozen river the ice sheet
    // sits at WL - 0.08, so the same line keeps the camera above it.
    // Clamping the desired pos as well as the smoothed one keeps the
    // rig from being dragged down and snapping back at the shore.
    const wl = safeWater();
    const w = wl > -1e8 ? wl + 0.45 : -Infinity;
    if (this.pos.y < w) this.pos.y = w;
    if (k === 1) {
      this.smoothPos.copy(this.pos);
      this.smoothLook.copy(this.look);
    } else if (k > 0) {
      this.smoothPos.lerp(this.pos, k);
      this.smoothLook.lerp(this.look, k);
    }
    const g = Math.max(safeGround(this.smoothPos.x, this.smoothPos.z) + 0.4, w);
    if (this.smoothPos.y < g) this.smoothPos.y = g;
    if (this.camera && this.camera.position && typeof this.camera.lookAt === 'function') {
      this.camera.position.copy(this.smoothPos);
      this.camera.lookAt(this.smoothLook);
    }
  }
}
