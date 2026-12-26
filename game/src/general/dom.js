export const COLORS = ['#e8776b', '#7ba7e8'];
// text goes in with textContent only: plans come from other people and AI agents
export function el(parent, tag, text, style) {
  const e = document.createElement(tag);
  if (text) e.textContent = text;
  if (style) e.style.cssText = style;
  parent.appendChild(e);
  return e;
}
