// Procedural WebAudio sound: no assets. Metal/shield clashes, brass war horns,
// war cries/crowd swells, hoof gallop cadence and arrow volleys, attenuated by
// distance to the camera with bounded voice counts and cooldowns.
import { Music } from './music.js';
import { trackFor } from './tracks.js';
import { cosmeticRand } from '../util.js'; // audio dressing only, never simulation
import { ramp, gain, env, filter, osc, noiseBurst } from './synth.js';

// Mirrors sim/defs.js agent kinds to keep audio decoupled from sim modules.
const K_INF = 0, K_CAV = 1, K_CHR = 3;
const MAX_VOICES = 28;
const PRIORITY_VOICE_HEADROOM = 8;

const ORDER_MOTIFS = {
  charge: [[1, 0, 0.22], [1.5, 0.24, 0.24], [2, 0.5, 0.85]],
  attack: [[1, 0, 0.22], [1.5, 0.24, 0.24], [2, 0.5, 0.85]],
  advance: [[1, 0, 0.34], [1.333, 0.38, 0.62]],
  move: [[1, 0, 0.34], [1.333, 0.38, 0.62]],
  hold: [[1, 0, 0.9]],
  defend: [[1, 0, 0.9]],
  stand: [[1, 0, 0.9]],
  fall_back: [[1.5, 0, 0.24], [1.189, 0.28, 0.26], [1, 0.58, 0.52]],
  retreat: [[1.5, 0, 0.24], [1.189, 0.28, 0.26], [1, 0.58, 0.52]],
  withdraw: [[1.5, 0, 0.24], [1.189, 0.28, 0.26], [1, 0.58, 0.52]],
  fire: [[1.5, 0, 0.14], [1.5, 0.22, 0.18]],
  volley: [[1.5, 0, 0.14], [1.5, 0.22, 0.18]],
  shoot: [[1.5, 0, 0.14], [1.5, 0.22, 0.18]],
  rout: [[1.189, 0, 0.32], [0.89, 0.36, 0.55]],
};

function normalizeOrderKind(kind) {
  if (typeof kind !== 'string') return 'move';
  const k = kind.toLowerCase().replace(/[\s-]+/g, '_');
  return ORDER_MOTIFS[k] ? k : 'move';
}

export class Sound {
  constructor() {
    this.ctx = null;
    this.budget = {};
    this.rumbleLevel = 0;
    this.musicOn = false;
    this.rainLevel = 0;
    // music context from main ({ family, stage, weather, seed }): may arrive
    // before unlock() creates the Music, so it is stored and applied later
    this.musicContext = null;
    this._appliedTrackKey = null;
    // continuous music intensity bookkeeping
    this._intSmooth = null;
    this._prevKills = null;
    this._prevKillT = null;
    this._deathRate = 0;
    // SFX voice limiter, cadence, and cooldown state
    this._voiceEnds = [];
    this._hoofPhase = 0;
    this._lastHoofT = -10;
    this._fightSmooth = 0;
    this._lastHornT = [-10, -10];
  }
  // Store the stage/weather/seed context; apply it to the music when there is
  // one. A new track is only loaded when family/stage/seed actually change, so
  // a weather-only update does not restart the song.
  setMusicContext(ctxObj) {
    if (!ctxObj) return;
    this.musicContext = { ...(this.musicContext || {}), ...ctxObj };
    this.applyMusicContext();
  }
  applyMusicContext() {
    if (!this.music || !this.musicContext) return;
    const c = this.musicContext;
    if (c.family !== undefined || c.stage !== undefined || c.seed !== undefined) {
      const key = `${c.family || ''}|${c.stage || ''}|${c.seed ?? ''}`;
      if (key !== this._appliedTrackKey) {
        this._appliedTrackKey = key;
        this.music.setTrack(trackFor(c.family, c.stage, c.track), c.seed);
      }
    }
    if (c.weather) this.music.setWeatherMode(c.weather);
  }
  setWeatherMode(key) {
    this.musicContext = { ...(this.musicContext || {}), weather: key };
    if (this.music) this.music.setWeatherMode(key);
  }
  gameOver(win) {
    if (this.music) this.music.playJingle(win);
  }
  setRain(v) {
    this.rainLevel = v;
    if (this.ctx && this.rain) this.rain.gain.setTargetAtTime(v * 0.16, this.ctx.currentTime, 0.8);
  }
  setMusic(on) {
    this.musicOn = on;
    if (this.music) this.music.setEnabled(on);
  }
  unlock() {
    if (this.ctx) { if (this.ctx.state === 'suspended') this.ctx.resume(); return; }
    if (typeof window === 'undefined') return;
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    let ctx;
    try { ctx = new AC(); } catch (e) { return; }
    this.ctx = ctx;
    this.master = gain(ctx, 0.55, ctx.destination);
    // gentle limiter so dense clashes, horns and crowd swells never clip
    const comp = ctx.createDynamicsCompressor();
    comp.threshold.value = -8;
    comp.knee.value = 14;
    comp.ratio.value = 8;
    comp.attack.value = 0.004;
    comp.release.value = 0.14;
    comp.connect(this.master);
    this.limiter = comp;
    this.sfxBus = gain(ctx, 1, this.limiter);
    // shared noise buffer
    const len = ctx.sampleRate * 2;
    const buf = ctx.createBuffer(1, len, ctx.sampleRate);
    const d = buf.getChannelData(0);
    for (let i = 0; i < len; i++) d[i] = cosmeticRand() * 2 - 1;
    this.noise = buf;
    this.music = new Music(ctx, buf, this.limiter);
    this.applyMusicContext();
    if (this.musicOn) this.music.setEnabled(true);
    // continuous beds of looped filtered noise: battle crowd, hooves, and the rain hiss
    const bed = (rate, type, f, v) => {
      const src = ctx.createBufferSource(); src.buffer = buf; src.loop = true; src.playbackRate.value = rate;
      const g = gain(ctx, v, this.sfxBus);
      src.connect(filter(ctx, type, f)).connect(g); src.start();
      return g;
    };
    this.bed = bed(1, 'lowpass', 460, 0);
    this.hoof = bed(0.5, 'lowpass', 95, 0);
    this.rain = bed(1.3, 'highpass', 1800, this.rainLevel * 0.16);
  }
  _dest() { return this.sfxBus || this.master; }
  _pruneVoices(t) {
    const ve = this._voiceEnds;
    let w = 0;
    for (let i = 0; i < ve.length; i++) if (ve[i] > t) ve[w++] = ve[i];
    ve.length = w;
  }
  _reserveVoices(count, endT, priority = false) {
    if (!this.ctx) return false;
    const t = this.ctx.currentTime;
    this._pruneVoices(t);
    const cap = priority ? MAX_VOICES + PRIORITY_VOICE_HEADROOM : MAX_VOICES;
    if (this._voiceEnds.length + count > cap) return false;
    for (let i = 0; i < count; i++) this._voiceEnds.push(endT);
    return true;
  }
  gainAt(data, camera) {
    if (!data || !camera || (data.x === undefined && data.cx === undefined)) return 0.6;
    const x = data.cx !== undefined ? data.cx : data.x, z = data.cz !== undefined ? data.cz : data.z;
    const d = Math.hypot(x - camera.position.x, z - camera.position.z, camera.position.y * 0.5);
    return Math.min(1, 18 / (d + 6));
  }
  allow(type, max, windowSec = 0.12) {
    if (!this.ctx) return false;
    const t = this.ctx.currentTime;
    const b = this.budget[type] || (this.budget[type] = { t: -1e9, n: 0 });
    if (t - b.t > windowSec) { b.t = t; b.n = 0; }
    if (b.n >= max) return false;
    b.n++; return true;
  }
  noiseBurst(g, dur, f, q, type = 'bandpass', delay = 0, priority = false) {
    if (!this.ctx || g < 0.004) return;
    const t = this.ctx.currentTime + delay;
    if (!this._reserveVoices(1, t + dur + 0.06, priority)) return;
    noiseBurst(this.ctx, this.noise, this._dest(), t, dur, g, f, q, type, 0.8 + cosmeticRand() * 0.4);
  }
  metal(g, kind = 'blade', intensity = 0.5) {
    if (!this.ctx || g < 0.02) return;
    const ctx = this.ctx, t = ctx.currentTime, dest = this._dest();
    const clampedG = Math.min(1, g);
    const bright = 0.55 + Math.min(1, intensity) * 0.45;
    if (kind === 'break') {
      if (!this._reserveVoices(3, t + 0.32)) return;
      const lp = filter(ctx, 'lowpass', 1200 + clampedG * 3200);
      lp.connect(dest);
      noiseBurst(ctx, this.noise, lp, t, 0.11, clampedG * 0.55, 1100, 1.3, 'bandpass', 0.9 + cosmeticRand() * 0.25);
      noiseBurst(ctx, this.noise, lp, t + 0.02, 0.22, clampedG * 0.4, 340, 1.0, 'lowpass', 0.75);
      const o = osc(ctx, 'triangle', 260, env(ctx, lp, [[clampedG * 0.22, t], [0.0005, t + 0.18, 'e']]), t, t + 0.2);
      ramp(o.frequency, [[260, t], [95, t + 0.16, 'e']]);
      return;
    }
    if (kind === 'shield') {
      if (!this._reserveVoices(3, t + 0.24)) return;
      const lp = filter(ctx, 'lowpass', 900 + clampedG * 2800);
      lp.connect(dest);
      // woody shield face thump
      const th = osc(ctx, 'triangle', 200 + cosmeticRand() * 45, env(ctx, lp, [[clampedG * 0.22, t], [0.0005, t + 0.13, 'e']]), t, t + 0.15);
      ramp(th.frequency, [[210, t], [88, t + 0.12, 'e']]);
      noiseBurst(ctx, this.noise, lp, t, 0.075, clampedG * 0.42, 460 + cosmeticRand() * 220, 1.4, 'bandpass', 0.85 + cosmeticRand() * 0.3);
      // subtle iron boss/rim ring
      osc(ctx, 'square', 1450 + cosmeticRand() * 700, env(ctx, lp, [[clampedG * 0.03 * bright, t], [0.0005, t + 0.14, 'e']]), t, t + 0.16);
      return;
    }
    const need = kind === 'clash' ? 5 : 4;
    if (!this._reserveVoices(need, t + 0.34)) return;
    // roll off harsh highs on distant hits
    const lp = filter(ctx, 'lowpass', 1400 + clampedG * 4600);
    lp.connect(dest);
    const base = (kind === 'clash' ? 720 : 960) + cosmeticRand() * (kind === 'clash' ? 900 : 1300);
    const amp = clampedG * (kind === 'clash' ? 0.055 : 0.042) * bright;
    for (const [m, wave] of [[1, 'triangle'], [2.76, 'square'], [5.1, 'sine']]) {
      const startG = Math.max(0.0002, amp / m);
      osc(ctx, wave, base * m, env(ctx, lp, [[startG, t], [0.0001, t + 0.24 / m + 0.05, 'e']]), t, t + 0.32);
    }
    noiseBurst(ctx, this.noise, lp, t, kind === 'clash' ? 0.11 : 0.075, clampedG * (0.34 + 0.16 * bright), kind === 'clash' ? 2800 : 3600, 1.6, 'bandpass', 0.85 + cosmeticRand() * 0.35);
    if (kind === 'clash') {
      noiseBurst(ctx, this.noise, lp, t, 0.14, clampedG * 0.28, 320, 0.9, 'lowpass', 0.8);
    }
  }
  _hoofBeat(g, delay, pitch = 1) {
    if (!this.ctx || g < 0.01) return;
    const t = this.ctx.currentTime + delay;
    if (!this._reserveVoices(2, t + 0.12)) return;
    const dest = this._dest();
    // muted turf thump + crisp ground clop
    noiseBurst(this.ctx, this.noise, dest, t, 0.065, g * 0.34, 150 * pitch, 1.0, 'lowpass', 0.72 + cosmeticRand() * 0.18);
    noiseBurst(this.ctx, this.noise, dest, t, 0.038, g * 0.2, 760 * pitch, 2.0, 'bandpass', 0.9 + cosmeticRand() * 0.25);
  }
  _hoofGallop(g, strideDur) {
    const base = 0.86 + cosmeticRand() * 0.28;
    const step = Math.min(0.11, Math.max(0.045, strideDur * 0.18));
    this._hoofBeat(g * 0.75, 0, base * 1.06);
    this._hoofBeat(g * 0.95, step + cosmeticRand() * 0.015, base * 0.94);
    this._hoofBeat(g * 1.0, step * 2.1 + cosmeticRand() * 0.018, base * 0.88);
  }
  _brassNote(freq, t, dur, g, brightness = 1000, dest = this._dest()) {
    const ctx = this.ctx;
    const atk = Math.min(0.11, dur * 0.28);
    const rel = Math.min(0.22, dur * 0.35);
    const end = t + dur + 0.06;
    const lp = filter(ctx, 'lowpass', brightness, 1.4);
    ramp(lp.frequency, [
      [Math.max(260, brightness * 0.42), t],
      [brightness, t + atk, 'l'],
      [Math.max(320, brightness * 0.72), Math.max(t + atk, t + dur - rel), 'l'],
      [Math.max(220, brightness * 0.35), t + dur, 'l'],
    ]);
    lp.connect(env(ctx, dest, [
      [0.0001, t],
      [g * 0.19, t + atk, 'l'],
      [g * 0.16, Math.max(t + atk, t + dur - rel), 'l'],
      [0.0001, t + dur, 'l'],
    ]));
    for (const [wave, m, det] of [['sawtooth', 1, 0], ['sawtooth', 1.5, 4], ['triangle', 2, -3]]) {
      const o = osc(ctx, wave, freq * m, lp, t, end, det);
      ramp(o.frequency, [[freq * m * 0.955, t], [freq * m, t + Math.min(0.09, atk + 0.02), 'l']]);
    }
    // subtle brass lip/breath attack
    if (g > 0.02) noiseBurst(ctx, this.noise, dest, t, 0.07, g * 0.08, Math.min(1800, brightness * 0.9), 1.8, 'bandpass', 0.9);
  }
  horn(g, pitch = 110, dur = 2.2, delay = 0) {
    if (!this.ctx || this.ctx.state !== 'running' || g < 0.01) return;
    const t = this.ctx.currentTime + delay;
    if (!this._reserveVoices(4, t + dur + 0.1, true)) return;
    this._brassNote(pitch, t, dur, Math.min(1, g), 920);
  }
  playOrderHorn(team = 0, kind = 'move', g = 0.72) {
    if (!this.ctx || this.ctx.state !== 'running') return false;
    const t = this.ctx.currentTime;
    const ti = team === 1 ? 1 : 0;
    if (t - this._lastHornT[ti] < 0.55) return false;
    const k = normalizeOrderKind(kind);
    const motif = ORDER_MOTIFS[k];
    const amp = Math.min(1, Math.max(0, Number.isFinite(g) ? g : 0.72));
    if (amp < 0.01) return false;
    const last = motif[motif.length - 1];
    const totalDur = last[1] + last[2];
    if (!this._reserveVoices(motif.length * 4, t + totalDur + 0.1, true)) return false;
    this._lastHornT[ti] = t;
    // distinct horn pitch & brightness per side so spectators hear who ordered
    const root = ti === 1 ? 147 : 110;
    const bright = ti === 1 ? 1250 : 940;
    for (const [ratio, off, dur] of motif) {
      this._brassNote(root * ratio, t + off, dur, amp, bright);
    }
    return true;
  }
  cry(g, kind = 'charge') {
    if (!this.ctx || this.ctx.state !== 'running' || g < 0.02) return;
    // many voices shouting: detuned formant-filtered noise swell
    const ctx = this.ctx, t = ctx.currentTime, dest = this._dest();
    const clampedG = Math.min(1.1, g);
    const spec = kind === 'rout'
      ? { dur: 2.4, atk: 0.32, peak: 0.44, forms: [[560, 380], [980, 680], [1500, 1020]], q: 3.0 }
      : kind === 'contact'
      ? { dur: 1.8, atk: 0.18, peak: 0.48, forms: [[420, 480], [780, 860], [1220, 1340]], q: 3.2 }
      : kind === 'rally'
      ? { dur: 1.7, atk: 0.3, peak: 0.4, forms: [[480, 620], [860, 1080]], q: 3.6 }
      : { dur: 2.6, atk: 0.42, peak: 0.5, forms: [[470, 590], [840, 1040], [1320, 1560]], q: 3.8 };
    const useForms = clampedG < 0.25 ? spec.forms.slice(0, 2) : spec.forms;
    if (!this._reserveVoices(useForms.length, t + spec.dur + 0.1)) return;
    for (const [f0, f1] of useForms) {
      const s = ctx.createBufferSource();
      s.buffer = this.noise; s.loop = true;
      s.playbackRate.value = 0.92 + cosmeticRand() * 0.16;
      const bp = filter(ctx, 'bandpass', f0, spec.q);
      ramp(bp.frequency, [[f0, t], [f1, t + spec.dur * 0.72, 'l']]);
      s.connect(bp).connect(env(ctx, dest, [[0, t], [clampedG * spec.peak, t + spec.atk, 'l'], [0, t + spec.dur, 'l']]));
      s.start(t, cosmeticRand() * 1.5);
      s.stop(t + spec.dur + 0.06);
    }
  }
  trumpet(g) {
    if (!this.ctx || g < 0.01) return;
    const ctx = this.ctx, t = ctx.currentTime;
    if (!this._reserveVoices(2, t + 1.32, true)) return;
    const bp = filter(ctx, 'bandpass', 1100, 2);
    bp.connect(env(ctx, this._dest(), [[0, t], [Math.min(1, g) * 0.35, t + 0.1, 'l'], [0, t + 1.2, 'l']]));
    ramp(osc(ctx, 'sawtooth', 380, bp, t, t + 1.3).frequency, [[380, t], [620, t + 0.3, 'l'], [480, t + 1.1, 'l']]);
  }
  event(type, data, camera) {
    if (!this.ctx || this.ctx.state !== 'running') return;
    const g = this.gainAt(data, camera);
    switch (type) {
      case 'start':
        this.horn(0.85, 98, 2.6, 0);
        this.horn(0.58, 131, 1.9, 0.9);
        break;
      case 'order': {
        const team = data && data.team !== undefined ? data.team : (data && data.reg ? data.reg.team : 0);
        const kind = data ? (data.kind || data.do || data.order || 'move') : 'move';
        this.playOrderHorn(team, kind, Math.max(0.45, g * 0.85));
        break;
      }
      case 'charge':
        if (this.allow('charge', 1, 2.2)) {
          this.cry(g * 1.35, 'charge');
          const team = data && data.team === 1 ? 1 : 0;
          if (this.ctx.currentTime - this._lastHornT[team] > 1.2) {
            this.playOrderHorn(team, 'charge', Math.max(0.35, g * 0.72));
          }
        }
        break;
      case 'rout':
        if (this.allow('rout', 1, 3.0)) this.cry(Math.max(0.28, g * 0.95), 'rout');
        break;
      case 'rally':
        if (this.allow('rally', 1, 2.5)) this.cry(Math.max(0.25, g * 0.65), 'rally');
        break;
      case 'volley': if (this.allow('volley', 1)) this.noiseBurst(g * 0.6, 1.2, 2500, 0.7, 'highpass', 0.4); break;
      case 'block': if (g > 0.08 && this.allow('metal', 3)) this.metal(g, 'shield', 0.6); break;
      case 'shieldbreak': if (g > 0.08 && this.allow('sbreak', 2, 0.2)) this.metal(g, 'break', 0.8); break;
      case 'clash': if (g > 0.08 && this.allow('metal', 3)) this.metal(g, 'clash', 0.85); break;
      case 'hurt': case 'death': if (g > 0.1 && this.allow('hit', 3)) this.noiseBurst(g * 0.5, 0.12, 300, 1.2); break;
      case 'crash': if (this.allow('crash', 2)) { this.noiseBurst(g * 1.2, 0.35, 160, 0.8, 'lowpass'); this.metal(g * 0.65, 'clash', 0.9); } break;
      case 'impale': case 'mountdeath': if (this.allow('md', 2)) this.noiseBurst(g, 0.5, 120, 0.7, 'lowpass'); break;
      case 'thud': if (this.allow('thud', 2)) this.noiseBurst(g * 1.3, 0.4, 80, 0.7, 'lowpass'); break;
      case 'trumpet': if (this.allow('trumpet', 1)) this.trumpet(g); break;
      case 'gatehit': if (this.allow('gate', 1)) { this.noiseBurst(g * 1.6, 0.6, 70, 0.8, 'lowpass'); this.noiseBurst(g * 0.6, 0.2, 400, 1); } break;
      case 'gatebreak': this.noiseBurst(1.2, 1.5, 90, 0.6, 'lowpass', 0, true); this.cry(0.85, 'charge'); if (this.music) this.music.stinger('gatebreak'); break;
      case 'reinforce': if (this.music) this.music.stinger('reinforce'); break;
      case 'bridge': this.noiseBurst(1.0, 2.0, 200, 0.5, 'lowpass'); break;
      case 'rock': if (this.allow('rock', 2)) this.noiseBurst(g * 1.4, 0.5, 90, 0.7, 'lowpass'); break;
      case 'bombard': if (this.allow('bombard', 1)) { this.noiseBurst(g * 2.2, 1.6, 60, 0.6, 'lowpass', 0, true); this.noiseBurst(g, 0.25, 500, 0.7, 'lowpass'); } break;
      case 'rocketvolley': if (this.allow('rockets', 1)) this.noiseBurst(g * 1.2, 1.8, 1900, 0.8, 'bandpass', 0.3); break;
      case 'trebuchet': if (this.allow('onager', 1)) this.noiseBurst(g, 0.5, 180, 1, 'lowpass'); break;
      case 'firepot': if (this.allow('firepot', 2)) { this.noiseBurst(g * 1.3, 0.6, 130, 0.7, 'lowpass'); this.noiseBurst(g * 0.5, 0.9, 1600, 0.6, 'bandpass'); } break;
      case 'walldrop': if (data && data.kind === 'oil' && this.allow('oil', 1)) this.noiseBurst(g * 0.7, 1.2, 3200, 0.6, 'highpass', 0.2); break;
      case 'onager': if (this.allow('onager', 1)) this.noiseBurst(g * 0.8, 0.25, 250, 1.2); break;
      case 'sling': if (this.allow('sling', 2)) this.noiseBurst(g * 0.25, 0.15, 1800, 3); break;
      case 'javelin': if (this.allow('jav', 2)) this.noiseBurst(g * 0.3, 0.3, 900, 2, 'bandpass'); break;
      case 'work': if (g > 0.15 && this.allow('work', 2)) this.noiseBurst(g * 0.35, 0.06, 1400, 4); break;
      case 'bite': if (g > 0.15 && this.allow('bite', 2)) this.noiseBurst(g * 0.5, 0.12, 700, 3); break;
      case 'ladderfall': case 'fall': if (this.allow('fall', 2)) this.noiseBurst(g * 0.8, 0.3, 150, 0.8, 'lowpass'); break;
      case 'generaldeath': this.horn(0.55, 82, 2.4); if (this.music) this.music.stinger('generaldeath'); break;
      case 'officerdeath': this.horn(0.5, 82, 2.4); break;
      case 'reserve':
        if (data && data.army && data.army.team !== undefined) this.playOrderHorn(data.army.team, 'advance', 0.6);
        else this.horn(0.5, 123, 1.5);
        break;
    }
  }
  update(dt, world, camera, ts) {
    if (!this.ctx || !world || !camera) return;
    // ambient bed follows how much fighting / galloping is near the camera
    let fight = 0, gallop = 0, cavPower = 0, cavSpeedSum = 0, cavWeight = 0;
    const cx = camera.position.x, cz = camera.position.z;
    const A = world.agents;
    for (let i = 0; i < A.length; i += 3) {
      const a = A[i];
      if (a.state !== 0) continue;
      const d = Math.hypot(a.x - cx, a.z - cz) + camera.position.y * 0.5;
      const w = 30 / (d + 30);
      if (a.target && a.tdist < 5) fight += w;
      const spd = Math.hypot(a.vx, a.vz);
      if (a.kind !== K_INF && spd > 4) {
        gallop += w * 4;
        if (a.kind === K_CAV || a.kind === K_CHR) {
          const charging = a.mode === 'charge' ? 1.35 : 1;
          const cw = w * charging * Math.min(1.4, (spd - 3.2) / 6);
          cavPower += cw;
          cavSpeedSum += spd * cw;
          cavWeight += cw;
        }
      } else if (spd > 3.5) {
        gallop += w * 0.3;
      }
    }
    // continuous music intensity: a base for the phase, plus how much fighting
    // is in earshot, plus the smoothed casualty rate, minus a dip while the
    // player's own regiments are routing. Smoothed again here so it breathes.
    if (world.kills && typeof world.time === 'number') {
      const kills = world.kills[0] + world.kills[1];
      if (this._prevKills === null) { this._prevKills = kills; this._prevKillT = world.time; }
      else if (world.time - this._prevKillT >= 0.5) {
        const raw = (kills - this._prevKills) / Math.max(0.001, world.time - this._prevKillT);
        this._deathRate = this._deathRate * 0.6 + raw * 0.4;
        this._prevKills = kills; this._prevKillT = world.time;
      }
    }
    let target = world.phase === 'battle' ? 0.45 : 0.18;
    target += Math.min(0.35, fight * 0.01);
    target += Math.min(0.2, this._deathRate * 0.02);
    if (world.regs) {
      let routs = 0;
      for (const r of world.regs) if (r.team === 0 && r.order === 'rout') routs++;
      target -= Math.min(0.2, routs * 0.05);
    }
    target = Math.min(1, Math.max(0, target));
    if (this._intSmooth === null) this._intSmooth = target;
    else this._intSmooth += (target - this._intSmooth) * Math.min(1, dt * 1.5);
    if (this.music) this.music.setIntensity(this._intSmooth);
    const k = Math.min(1, ts);
    const meleeIntensity = Math.min(1, fight * 0.018);
    if (this.bed) {
      const bedTarget = Math.min(0.55, fight * 0.0065 + Math.min(0.12, this._deathRate * 0.015)) * k;
      this.bed.gain.value += (bedTarget - this.bed.gain.value) * Math.min(1, dt * 2);
    }
    if (this.hoof) {
      this.hoof.gain.value += (Math.min(1.1, gallop * 0.02) * k - this.hoof.gain.value) * Math.min(1, dt * 2);
    }
    if (ts > 0 && this.ctx.state === 'running') {
      const t = this.ctx.currentTime;
      // distant war cry & dull clash swell when fighting suddenly spikes (line contact)
      if (world.phase === 'battle' && fight > 9 && fight - this._fightSmooth > 5.5 && this.allow('contact', 1, 5.0)) {
        this.cry(Math.min(0.8, 0.28 + meleeIntensity * 0.48), 'contact');
        this.metal(Math.min(0.7, 0.22 + meleeIntensity * 0.4), 'clash', meleeIntensity);
      }
      // rhythmic hoof gallop cadence scaled by nearby cavalry speed and count
      if (cavPower > 0.25) {
        const avgSpd = cavWeight > 0 ? cavSpeedSum / cavWeight : 7;
        const cadenceHz = Math.min(3.3, Math.max(1.7, avgSpd * 0.28));
        this._hoofPhase += dt * cadenceHz * Math.min(2, ts);
        if (this._hoofPhase >= 1 && t - this._lastHoofT >= 0.19) {
          this._hoofPhase -= Math.floor(this._hoofPhase);
          this._lastHoofT = t;
          this._hoofGallop(Math.min(0.85, (0.14 + cavPower * 0.08) * k), 1 / cadenceHz);
        }
      } else {
        this._hoofPhase = 0;
      }
      // metal & shield clash layers proportional to fighting density and intensity
      const clashRate = Math.min(5.5, fight * 0.16) * ts;
      if (cosmeticRand() < clashRate * dt && this.allow('ambmetal', 3, 0.16)) {
        const roll = cosmeticRand();
        const kind = roll < 0.36 ? 'shield' : roll < 0.56 ? 'clash' : 'blade';
        this.metal(Math.min(0.65, 0.1 + meleeIntensity * 0.48), kind, meleeIntensity);
      }
    }
    this._fightSmooth += (fight - this._fightSmooth) * Math.min(1, dt * 0.65);
  }
}
