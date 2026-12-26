// Towers: the start screen and the end card, and the link to the war room server
// (arena/warroom.py). Without the server, the start screen still offers presets.
import { attachGenerals } from './panel.js';
import { el, COLORS } from './dom.js';
import { ARMIES, armyParam } from './armies.js';
import { DATA_MAPS } from '../sim/stages/maps.js';

const PRESETS = [
  ['hammer', 'Baron Roderic: knights first'], ['anvil', 'Lady Ysolde: let their horses come'], ['cautious', 'Abbot Aldwin: hold and bleed them'],
  ['reckless', 'Countess Maren: everything forward'], ['pincer', 'Marshal Corvus: wrap both wings'], ['counter', 'Dame Beatrice: take the blow, strike back'],
  ['skirmish', 'Captain Hal: screen and harry'], ['refused_right', 'Duke Godfrey: crush their left'], ['right_wheel', 'Lord Cassian: swing the right'],
  ['grinder', 'Master Torin: grind on foot'], ['turtle', 'Warden Sigrid: dig in'], ['opportunist', 'Sera Vane: probe, then strike late'],
  ['none', 'Built-in commander'],
];
const BUTTON = 'all:unset;cursor:pointer;background:#8a6a26;color:#fff;font-weight:700;border-radius:8px;padding:10px 18px;text-align:center';

async function api(path, body) {
  const res = await fetch('api/host/' + path, body ? { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) } : {});
  if (!res.ok) throw new Error('war room ' + res.status);
  return res.json();
}

function reload(key, value) {
  const params = new URLSearchParams(location.search);
  params.set(key, value);
  location.search = params;
}

async function preset(name) {
  if (name === 'none') return null;
  return (await fetch(`plans/${name}.json`)).json();
}

export async function showLobby(world, start) {
  const room = await api('setup').catch(() => null);
  if (room) await api('phase', { phase: 'lobby' });
  const shade = el(document.body, 'div', '', 'position:fixed;inset:0;background:rgba(10,9,7,.72);z-index:50;display:flex;align-items:center;justify-content:center;font:14px/1.45 system-ui,sans-serif;color:#eee;overflow:auto');
  const card = el(shade, 'div', '', 'background:#1d1a16;border-radius:14px;padding:22px;width:min(760px,94vw);max-height:94vh;overflow:auto;box-sizing:border-box');
  el(card, 'div', 'TOWERS', 'font-size:26px;font-weight:800;letter-spacing:4px');
  el(card, 'div', 'Two generals say what will happen. Press Fight and see who was right.', 'opacity:.75;margin-bottom:14px');
  const mapRow = el(card, 'div', '', 'margin-bottom:12px');
  el(mapRow, 'span', 'Battlefield ', 'opacity:.7');
  const map = el(mapRow, 'select', '', 'padding:8px;border-radius:8px;background:#2a2621;color:#eee;max-width:100%');
  el(map, 'option', 'Open Field').value = 'field';
  for (const m of DATA_MAPS) el(map, 'option', m.name).value = m.id;
  map.value = new URLSearchParams(location.search).get('stage') || 'field';
  const about = el(mapRow, 'div', DATA_MAPS.find((m) => m.id === map.value)?.summary || 'Flat ground. Nothing to hide behind.', 'font-size:12px;opacity:.7;margin-top:4px');
  map.onchange = () => { about.textContent = 'Loading…'; reload('stage', map.value); };
  const cols = el(card, 'div', '', 'display:flex;gap:14px;flex-wrap:wrap');
  const sides = ['red', 'blue'].map((side, i) => {
    const col = el(cols, 'div', '', 'flex:1;min-width:280px;border:1px solid #444;border-radius:10px;padding:12px');
    el(col, 'div', side === 'red' ? 'French (red)' : 'Imperial Army (blue)', `font-weight:700;color:${COLORS[i]}`);
    const select = el(col, 'select', '', 'width:100%;margin:8px 0;padding:8px;border-radius:8px;background:#2a2621;color:#eee');
    for (const [value, label] of PRESETS) el(select, 'option', label).value = value;
    select.value = sessionStorage.getItem('towers-' + side) || (i ? 'anvil' : 'hammer');
    const status = el(col, 'div', '', 'min-height:3em;font-size:13px');
    let preview = null;
    el(col, 'div', 'Army (all cost the same)', 'font-size:12px;opacity:.7;margin-top:6px');
    const army = el(col, 'select', '', 'width:100%;margin:4px 0;padding:8px;border-radius:8px;background:#2a2621;color:#eee');
    for (const [value, a] of Object.entries(ARMIES)) el(army, 'option', a.label).value = value;
    army.value = new URLSearchParams(location.search).get(armyParam(i)) || 'balanced';
    // the battlefield is built when the page loads, so a new army means a reload
    army.onchange = () => reload(armyParam(i), army.value);
    const describe = async () => {
      const custom = room && room.plans[side];
      const p = custom || await preset(select.value);
      if (p === preview) return;
      preview = p;
      select.hidden = !!custom;
      status.textContent = custom ? `Player plan received: ${p.general}. “${p.says}”` : p ? `“${p.says}”` : 'No plan: the simulator commands.';
    };
    select.onchange = () => { sessionStorage.setItem('towers-' + side, select.value); describe(); };
    describe();
    if (room) {
      const join = el(col, 'details', '', 'margin-top:8px;font-size:12px');
      el(join, 'summary', 'Let a friend or an AI command this side');
      for (const [label, value] of [['Friend opens', room.join[side].page], ['Claude Code', room.join[side].mcp]]) {
        el(join, 'div', label, 'opacity:.7;margin-top:6px');
        el(join, 'code', value, 'display:block;word-break:break-all;user-select:all;background:#111;padding:6px;border-radius:6px');
      }
      const captains = el(col, 'details', '', 'margin-top:6px;font-size:12px');
      el(captains, 'summary', 'Wing captains (helpers under this general)');
      for (const [wing, links] of Object.entries(room.join[side].captains || {})) {
        for (const [label, value] of [[`${wing}: friend opens`, links.page], [`${wing}: Claude Code`, links.mcp]]) {
          el(captains, 'div', label, 'opacity:.7;margin-top:6px');
          el(captains, 'code', value, 'display:block;word-break:break-all;user-select:all;background:#111;padding:6px;border-radius:6px');
        }
      }
    }
    return { select, describe, side };
  });
  const fight = el(card, 'button', 'Fight', BUTTON + ';display:block;margin:16px auto 0;font-size:20px;padding:12px 60px');
  if (!room) el(card, 'div', 'Playing alone on this screen. Run game/play.sh to let friends and AI agents join.', 'opacity:.6;font-size:12px;margin-top:8px;text-align:center');

  const timer = room && setInterval(async () => {
    const fresh = await api('setup').catch(() => null);
    if (!fresh) return;
    room.plans = fresh.plans;
    for (const s of sides) s.describe();
  }, 1500);

  fight.onclick = async () => {
    fight.disabled = true;
    clearInterval(timer);
    if (room) room.plans = (await api('setup')).plans;
    const plans = await Promise.all(sides.map((s) => (room && room.plans[s.side]) || preset(s.select.value)));
    attachGenerals(world, plans, { api: room ? api : null, onEnd: showEnd });
    if (room) await api('phase', { phase: 'battle' });
    shade.remove();
    start();
  };
}

function showEnd({ title, lines }) {
  const card = el(document.body, 'div', '', 'position:fixed;left:50%;bottom:110px;transform:translateX(-50%);background:#1d1a16;color:#eee;border-radius:14px;padding:18px 22px;width:min(520px,92vw);z-index:40;font:14px/1.45 system-ui,sans-serif;text-align:center;box-shadow:0 8px 30px rgba(0,0,0,.5)');
  el(card, 'div', title, 'font-size:20px;font-weight:800;margin-bottom:8px');
  for (const [text, color] of lines) el(card, 'div', text, `color:${color}`);
  const row = el(card, 'div', '', 'display:flex;gap:10px;justify-content:center;margin-top:12px');
  el(row, 'button', 'Rematch', BUTTON).onclick = () => location.reload();
  el(row, 'button', 'Keep watching', BUTTON + ';background:#444').onclick = () => card.remove();
}
