// Towers: army setup. Every army costs about the same; only the mix differs.
// Cost per man: knight 18, squire 10, man-at-arms 3, crossbow 3, shieldwall 2.5.
// Entries are [columns, ranks] per regiment, so the plan groups always exist.
export const ARMIES = {
  balanced: { label: 'Balanced', mix: {} },
  horse: { label: 'Horse: more riders, thin line', mix: { eu_knight: [8, 4], eu_squire: [10, 3], eu_heavyinf: [10, 7], eu_shieldwall: [10, 6] } },
  foot: { label: 'Foot: a wall of men, few riders', mix: { eu_knight: [6, 2], eu_squire: [6, 2], eu_heavyinf: [26, 9], eu_shieldwall: [22, 12] } },
  bows: { label: 'Bows: three times the crossbows', mix: { eu_knight: [8, 2], eu_squire: [8, 2], eu_heavyinf: [18, 8], eu_xbow_e: [18, 9], eu_shieldwall: [14, 17] } },
};
export const armyParam = (team) => (team === 0 ? 'redarmy' : 'bluearmy');

export function armyRoster(team, roster) {
  const name = new URLSearchParams(globalThis.location?.search || '').get(armyParam(team));
  const mix = (ARMIES[name] || ARMIES.balanced).mix;
  return roster.map(([type, cols, rows, ...rest]) => [type, ...(mix[type] || [cols, rows]), ...rest]);
}
