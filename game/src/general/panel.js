// Towers: what each general said would happen, what they ordered, who is wavering
// and why, and at the end who called it right.
import { General, mood } from './general.js';
import { el, COLORS } from './dom.js';

const MOODS = { steady: '#8fd07a', wavering: '#e8c35c', breaking: '#e8776b' };
const WHY = { captaindeath: 'their captain fell', standardlost: 'the banner is down', officerdeath: 'the wing commander is dead', generaldeath: 'the general is dead' };
const SIGHT = 130;

// what one side may know: its own men, and enemies near any of them
function report(world, team, news, wings) {
  const mine = world.regs.filter((r) => r.team === team && r.alive > 0 && !r.follow && !r.T.commander);
  const fwd = team === 0 ? 1 : -1;
  return {
    time: Math.floor(world.elapsed()),
    own: mine.map((r) => ({ wing: wings.get(r), name: r.name, type: r.type, men: r.alive, mood: mood(r), order: r.order, ahead: Math.round(r.cz * fwd), side: Math.round(-r.cx * fwd) })),
    enemy: world.regs.filter((e) => e.team !== team && e.alive > 0 && mine.some((r) => Math.hypot(e.cx - r.cx, e.cz - r.cz) < SIGHT))
      .map((e) => ({ kind: e.T.name, men: Math.max(5, Math.round(e.alive / 5) * 5), ahead: Math.round(e.cz * fwd), side: Math.round(-e.cx * fwd) })),
    news,
  };
}

export function attachGenerals(world, plans, { api = null, onEnd = null } = {}) {
  const generals = plans.map((p, team) => (p ? new General(world, team, structuredClone(p)) : null));
  const panel = el(document.body, 'div', '', 'position:fixed;right:8px;top:8px;width:300px;max-height:62vh;overflow:auto;background:rgba(20,18,14,.86);color:#eee;font:12px/1.4 system-ui,sans-serif;border-radius:10px;padding:10px;z-index:20');
  const toggle = el(panel, 'button', 'Generals ▾', 'all:unset;cursor:pointer;font-weight:700;display:block');
  const body = el(panel, 'div');
  toggle.onclick = () => { body.hidden = !body.hidden; };
  const rows = generals.map((g, team) => {
    if (!g) return new Map();
    el(body, 'div', g.plan.general, `margin-top:8px;font-weight:700;color:${COLORS[team]}`);
    el(body, 'div', `“${g.plan.says}”`);
    el(body, 'div', `Expects: ${g.plan.expects}`, 'opacity:.75');
    const list = el(body, 'div');
    const map = new Map((g.plan.rules || []).map((r) => [r, el(list, 'div', `○ ${r.say}`, 'opacity:.6')]));
    map.list = list;
    return map;
  });
  const news = [[], []];
  // the few moments a newcomer needs to follow why it ended this way
  const turns = [], noted = new Set();
  const turn = (team, key, text) => {
    if (noted.has(key)) return;
    noted.add(key);
    const t = Math.floor(world.elapsed());
    turns.push([`${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}  ${text}`, COLORS[team]]);
  };
  // a captain's wing is where the company deployed, not where it has wandered since
  const wings = new Map(world.regs.map((r) => {
    const x = r.ax * (r.team === 0 ? 1 : -1);
    return [r, x > 20 ? 'left' : x < -20 ? 'right' : 'centre'];
  }));
  let sync = 0, busy = false;
  const moodBox = el(body, 'div', '', 'margin-top:8px');
  const story = el(body, 'div', '', 'margin-top:8px;border-top:1px solid #555;padding-top:6px');

  const caption = (team, text) => {
    const t = Math.floor(world.elapsed());
    news[team].push(`${t}s ${text}`);
    if (news[team].length > 8) news[team].shift();
    const line = el(story, 'div', `${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}  ${text}`, `color:${COLORS[team]}`);
    story.prepend(line);
    while (story.children.length > 30) story.lastChild.remove();
  };

  const cause = new Map();
  world.on((type, data) => {
    if (!WHY[type]) return;
    const reg = type === 'standardlost' ? data : data.reg;
    const side = reg?.team ?? data.team;
    const whose = ['French', 'Imperial'][side];
    if (type === 'generaldeath') turn(side, 'general' + side, `The ${whose} general is killed`);
    else if (type === 'officerdeath') turn(side, 'officer' + side, `A ${whose} wing commander falls`);
    if (reg) cause.set(reg, { why: WHY[type], at: world.time });
  });

  const last = new Map();
  let next = 0, verdictShown = false;
  const update = () => {
    if (world.phase !== 'battle') return;
    generals.forEach((g, team) => {
      if (!g) return;
      for (const rule of g.update()) {
        g.last = rule.say;
        world.emit('order', { team, kind: rule.do });
        const row = rows[team].get(rule);
        row.textContent = `✓ ${rule.say}`;
        row.style.opacity = 1;
        caption(team, `${g.plan.general}: ${rule.say}`);
      }
    });
    if (api && !busy && performance.now() > sync) {
      busy = true;
      sync = performance.now() + 1000;
      api('report', { red: report(world, 0, news[0], wings), blue: report(world, 1, news[1], wings) }).then(({ orders }) => {
        ['red', 'blue'].forEach((side, team) => {
          for (const rule of orders[side]) {
            // a side with no plan gets a general the moment its player gives an order
            if (!generals[team]) {
              generals[team] = new General(world, team, { general: side, says: '', expects: '', rules: [] });
              rows[team] = new Map();
              rows[team].list = el(body, 'div', '', `color:${COLORS[team]}`);
            }
            generals[team].add(rule);
            rows[team].set(rule, el(rows[team].list, 'div', `○ ${rule.say}`, 'opacity:.6'));
          }
        });
      }).catch(() => {}).finally(() => { busy = false; });
    }
    if (world.time < next) return;
    next = world.time + 0.5;
    moodBox.textContent = '';
    for (const r of world.regs) {
      const m = r.alive ? mood(r) : 'breaking';
      const before = last.get(r) || 'steady';
      if (m !== before && r.alive) {
        const c = cause.get(r);
        const why = c && world.time - c.at < 20 ? c.why : r.fleeFrac > 0.15 ? 'men are running' : 'they are losing the fight';
        if (m === 'breaking' && r.initial >= 5) {
          const order = generals[r.team] && generals[r.team].last;
          turn(r.team, 'break' + r.team, `First ${['French', 'Imperial'][r.team]} company runs: ${r.name}, ${why}${order ? ` (last order: “${order}”)` : ''}`);
        }
        if (m !== 'steady') caption(r.team, `${r.name} ${m === 'breaking' ? 'break' : 'waver'}: ${why}`);
        else if (before === 'breaking') caption(r.team, `${r.name} rally`);
        last.set(r, m);
      }
      if (m !== 'steady' && r.alive) el(moodBox, 'div', `${r.name}: ${m} (${r.alive})`, `color:${MOODS[m]}`);
    }
    const [a, b] = world.counts();
    const routed = [0, 1].map((t) => world.regs.filter((r) => r.team === t).every((r) => r.order === 'rout' || !r.alive));
    if (!verdictShown && (routed[0] || routed[1] || Math.min(a, b) < 40)) {
      verdictShown = true;
      const win = routed[0] ? 1 : routed[1] ? 0 : a > b ? 0 : 1;
      const names = ['The French', 'The Imperial Army'];
      const title = `${generals[win]?.plan.general || names[win]} wins, ${Math.max(a, b)} men to ${Math.min(a, b)}`;
      const lines = generals.flatMap((g, t) => (g && g.plan.expects ? [[`${g.plan.general} expected: ${g.plan.expects} ${t === win ? '✓ won' : '✗ lost'}`, COLORS[t]]] : []));
      caption(win, `VERDICT: ${title}.`);
      if (turns.length) lines.push(['What decided it', '#eee'], ...turns.slice(0, 6));
      if (api) api('phase', { phase: 'over' }).catch(() => {});
      if (onEnd) onEnd({ title, lines });
    }
  };
  const step = world.update.bind(world);
  world.update = (dt) => { step(dt); update(); };
  return generals;
}
