"use strict";

const $ = (id) => document.getElementById(id);
const token = location.hash.slice(1);
let views = ["buy", "place", "command", "parley", "spectator"];
const labels = {
  ask_quarter: "Ask quarter", demand_surrender: "Demand surrender", offer_truce: "Offer truce",
  accept: "Accept", refuse: "Refuse", talk: "Talk", yield: "Yield",
};
const words = (key) => String(key ?? "").replaceAll("_", " ");
const clamp = (value, min, max) => Math.min(max, Math.max(min, value));
const round = (value) => Math.round(value * 10) / 10;
const roundHalf = (value) => Math.round(value * 2) / 2;
const pause = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

let briefing, report, land = {}, catalog;
let view, groups = [], rules = [], company, reportWho = "";
let pieces = [], work, workButtons;
let planRevision = 0;
let orderEditor, openingEditor, connected = false, dirty = false, planReady = false;
let orderReadyAt = 0, parleyReadyAt = 0;
let orderPending = false, pendingUntil = 0, runnerSeen = false, busy = new Set();
let pendingFlag = null, moreOpen = false, wakePoll = null, battleReady = false, plannerReady = false;
let revoked = false;

function make(tag, text, cls) {
  const node = document.createElement(tag);
  if (text !== undefined) node.textContent = text;
  if (cls) node.className = cls;
  return node;
}

function button(text, handler) {
  const node = make("button", text);
  node.type = "button";
  node.addEventListener("click", handler);
  return node;
}

function notice(id, text, error = false) {
  const node = $(id);
  node.textContent = text;
  node.hidden = !text;
  node.classList.toggle("error", error);
}

async function call(action, data) {
  const headers = { Authorization: `Bearer ${token}` };
  const options = { headers, cache: "no-store", redirect: "error", referrerPolicy: "no-referrer" };
  if (data !== undefined) {
    headers["Content-Type"] = "application/json";
    options.method = "POST";
    options.body = JSON.stringify(data);
  }
  const response = await fetch(`/api/seat/${action}`, options);
  const result = await response.json();
  if (!response.ok) {
    const error = new Error(result.error);
    error.status = response.status;
    throw error;
  }
  return result;
}

function show(next) {
  if (!availableViews().includes(next)) return;
  view = next;
  for (const id of views) $(id).hidden = id !== view;
  for (const tab of $("nav").children) tab.setAttribute("aria-pressed", tab.dataset.view === view);
}

function sleepOrWake(ms) {
  return new Promise((resolve) => {
    const timer = setTimeout(() => { wakePoll = null; resolve(); }, ms);
    wakePoll = () => { clearTimeout(timer); wakePoll = null; resolve(); };
  });
}

function availableViews() {
  if (!report) return [];
  if (briefing?.role === "spectator") return ["spectator"];
  if (report.phase === "lobby") return briefing.role === "general" ? ["buy", "place"] : [];
  return briefing.role === "general" ? ["command", "parley"] : ["command"];
}

function setView() {
  const allowed = availableViews();
  $("nav").hidden = allowed.length < 2;
  $("accord").hidden = briefing?.role === "spectator" || !report?.accord || report.phase === "over";
  for (const tab of $("nav").children) tab.hidden = !allowed.includes(tab.dataset.view);
  show(allowed.includes(view) ? view : allowed[0]);
  if (!allowed.length) for (const id of views) $(id).hidden = true;
}

const army = () => briefing.your_army;
const fixed = () => army().mode === "same army";
const halfWidth = () => land.half_width ?? 30;
const halfDepth = () => land.half_depth ?? 30;
const defaultOrder = () => Object.hasOwn(briefing.orders, "hold") ? "hold" : Object.keys(briefing.orders)[0];
const tally = (kind) => groups.reduce((sum, unit) => sum + (!kind || unit.type === kind ? unit.count : 0), 0);
const worksLimits = () => army().works_limits;
const workCost = (kind, length) =>
  Math.ceil(army().works_price_per_metre[kind] * (Object.hasOwn(worksLimits().fixed_lengths, kind) ? 1 : length));
const worksSpent = () => pieces.reduce((sum, piece) => sum + workCost(piece.type, piece.length), 0);
const balance = () => army().credits - groups.reduce((sum, unit) => sum + unit.count * army().prices[unit.type], 0) - worksSpent();
const worksBalance = () => fixed() ? army().credits_for_works - worksSpent() : balance();
const mapDepthBounds = () => worksLimits()?.bounds.z ?? [3, 28];
const groupNames = () => [...new Set(groups.map((unit) => unit.group))];
const isOwnTarget = (name) => !["all", "left", "centre", "right"].includes(name) && !Object.hasOwn(briefing.types, name);

function freshGroup(kind, count, near) {
  let number = 1;
  while (groupNames().includes(`company ${number}`)) number++;
  const index = groups.length;
  return {
    type: kind, group: `company ${number}`, count, gap: near?.gap ?? 1.3,
    x: round(clamp(near ? near.x + (near.x + 5 <= halfWidth() ? 5 : -5) : (index % 3 - 1) * halfWidth() / 2, -halfWidth(), halfWidth())),
    z: near?.z ?? Math.min(28, 7 + Math.floor(index / 3) * 5),
  };
}

function adjust(kind, count) {
  const units = groups.filter((unit) => unit.type === kind);
  const current = tally(kind);
  const capacity = units.length * 40 + (24 - groups.length) * 40;
  const max = Math.min(capacity, current + Math.floor(balance() / army().prices[kind]),
    current + army().men_max - tally(), army().most_of_a_kind[kind] ?? army().men_max);
  let change = clamp(count, 0, max) - current;
  if (!change) return renderBuy();
  for (const unit of units.slice().reverse()) {
    const delta = clamp(change, -unit.count, 40 - unit.count);
    unit.count += delta;
    change -= delta;
  }
  groups = groups.filter((unit) => unit.count);
  while (change > 0) {
    const count = Math.min(40, change);
    groups.push(freshGroup(kind, count));
    change -= count;
  }
  if (!groups.includes(company)) company = groups[0];
  changed();
  renderBuy();
  renderPlace();
}

function makeCatalog() {
  const kinds = fixed() ? Object.keys(army().men) : Object.keys(army().prices);
  $("catalog").replaceChildren();
  catalog = new Map();
  for (const kind of kinds) {
    const card = make("article");
    const title = make("h2", words(kind));
    const price = make("strong", fixed() ? `${army().men[kind]} available` : `${army().prices[kind]} credits each`, "price");
    card.append(title, price, make("p", briefing.types[kind]));
    if (!fixed()) {
      const stepper = make("div", undefined, "stepper");
      const input = make("input");
      input.type = "number";
      input.min = 0;
      input.step = 1;
      input.setAttribute("aria-label", `Number of ${words(kind)}`);
      const less = button("−", () => adjust(kind, tally(kind) - 1));
      const more = button("+", () => adjust(kind, tally(kind) + 1));
      less.setAttribute("aria-label", `Remove one ${words(kind)}`);
      more.setAttribute("aria-label", `Buy one ${words(kind)}`);
      input.addEventListener("change", () => {
        adjust(kind, Number.isFinite(input.valueAsNumber) ? Math.floor(input.valueAsNumber) : tally(kind));
      });
      stepper.append(less, input, more);
      card.append(stepper);
      catalog.set(kind, {input, less, more});
    }
    $("catalog").append(card);
  }
}

function makeWorksCatalog() {
  $("works-shop").hidden = !worksLimits();
  $("works-catalog").replaceChildren();
  workButtons = new Map();
  if (!worksLimits()) return;
  for (const [kind, description] of Object.entries(army().works)) {
    const fixedLength = worksLimits().fixed_lengths[kind];
    const price = army().works_price_per_metre[kind];
    const card = make("article");
    const add = button(`Add ${words(kind)}`, () => addWork(kind));
    card.append(make("h3", words(kind)),
      make("strong", `${price} credits ${fixedLength ? "each" : "per metre"}`, "price"),
      make("p", description), add);
    $("works-catalog").append(card);
    workButtons.set(kind, add);
  }
}

function addWork(kind) {
  const {bounds, pieces: limit, fixed_lengths: fixedLengths} = worksLimits();
  const [minimum, , usual] = bounds.length;
  const length = fixedLengths[kind] ?? (workCost(kind, usual) <= worksBalance() ? usual : minimum);
  if (pieces.length >= limit || workCost(kind, length) > worksBalance()) return;
  const column = pieces.length % 4;
  const row = Math.floor(pieces.length / 4);
  work = {
    type: kind, length, turn: bounds.turn[2],
    x: round((column - 1.5) * halfWidth() / 2),
    z: Math.min(bounds.z[1], bounds.z[2] + row * usual),
  };
  pieces.push(work);
  changed();
  renderBuy();
  renderPlace();
}

function renderBuy() {
  $("muster-heading").textContent = fixed() ? "Your allotted army" : "Muster your army";
  $("buy-note").textContent = fixed() ? "Both sides have the same soldiers. Split and place them on the field." : "Choose how many of each soldier to bring.";
  $("budget").textContent = fixed() ? `${tally()} soldiers on your roster` :
    `${balance()} credits left · ${tally()} / ${army().men_max} soldiers`;
  for (const [kind, {input, less, more}] of catalog) {
    const count = tally(kind);
    input.value = count;
    less.disabled = !count;
    more.disabled = balance() < army().prices[kind] || tally() >= army().men_max ||
      count >= (army().most_of_a_kind[kind] ?? army().men_max) ||
      (groups.length >= 24 && !groups.some((unit) => unit.type === kind && unit.count < 40));
  }
  if (worksLimits()) {
    const limit = worksLimits().pieces;
    $("works-shop-title").textContent = `Field works · ${pieces.length} / ${limit} pieces`;
    $("works-budget").hidden = !fixed();
    if (fixed()) $("works-budget").textContent = `${worksBalance()} credits left for field works`;
    for (const [kind, add] of workButtons) {
      add.disabled = pieces.length >= limit || workCost(kind, worksLimits().bounds.length[0]) > worksBalance();
    }
  }
}

function optionList(select, options, preferred = select.value) {
  const signature = JSON.stringify(options);
  if (select.dataset.options !== signature) {
    select.replaceChildren(...options.map(([value, name]) => new Option(name, value)));
    select.dataset.options = signature;
  }
  if (options.some(([value]) => value === preferred)) select.value = preferred;
  else select.selectedIndex = 0;
}

function makeOrderEditor(root, onChange) {
  function field(label, tag) {
    const wrapper = make("label", label);
    const control = make(tag);
    wrapper.append(control);
    return {wrapper, control};
  }
  const action = field("Order", "select");
  const form = field("Formation", "select");
  const target = field("Target", "select");
  const side = field("Destination left / right (m)", "input");
  const ahead = field("Destination ahead (m)", "input");
  const hint = make("p", "", "order-hint");
  hint.id = `${root.id}-hint`;
  const row = make("div", undefined, "fields");
  row.append(action.wrapper, form.wrapper);
  const destination = make("div", undefined, "fields");
  destination.append(side.wrapper, ahead.wrapper);
  const wing = field("Which part of their line", "select");
  optionList(wing.control, [["", "Wherever they are"], ["left", "On our left"], ["centre", "In the centre"], ["right", "On our right"]]);
  root.append(row, hint, target.wrapper, wing.wrapper, destination);
  action.control.setAttribute("aria-describedby", hint.id);
  form.control.setAttribute("aria-describedby", hint.id);
  optionList(action.control, Object.keys(briefing.orders).map((k) => [k, words(k)]), defaultOrder());
  optionList(form.control, [["", "Keep formation"], ...Object.keys(briefing.forms).map((k) => [k, words(k)])]);
  for (const entry of [side, ahead]) {
    entry.control.type = "number";
    entry.control.step = "any";
    entry.control.value = "0";
  }

  function update(ownNames, enemyKinds = [], preferred = target.control.value) {
    const order = action.control.value;
    const own = ["guard", "relieve"].includes(order);
    const charge = order === "charge";
    const options = own ? [["", "Choose a company"], ...ownNames.map((k) => [k, k])] :
      [["", "Any enemy"], ...enemyKinds.map((k) => [k, `${words(k)} · sighted`]),
        ...Object.keys(briefing.types).filter((k) => !enemyKinds.includes(k)).map((k) => [k, words(k)])];
    target.wrapper.hidden = !own && !charge;
    target.control.disabled = target.wrapper.hidden;
    target.control.required = own;
    optionList(target.control, options, preferred);
    wing.wrapper.hidden = !charge || !target.control.value;
    wing.control.disabled = wing.wrapper.hidden;
    destination.hidden = order !== "move";
    for (const [entry, bound] of [[side, halfWidth() + 2], [ahead, halfDepth() - 2]]) {
      entry.control.disabled = destination.hidden;
      entry.control.required = !destination.hidden;
      entry.control.min = -bound;
      entry.control.max = bound;
    }
    hint.textContent = [briefing.orders[order], briefing.forms[form.control.value]].filter(Boolean).join(" · ");
  }

  function read() {
    const result = {do: action.control.value};
    if (form.control.value) result.form = form.control.value;
    if (!target.control.disabled && target.control.value) result.target = target.control.value;
    if (!wing.control.disabled && wing.control.value) result.wing = wing.control.value;
    if (!side.control.disabled) {
      result.side = side.control.valueAsNumber;
      result.ahead = ahead.control.valueAsNumber;
    }
    return result;
  }

  function load(rule, ownNames) {
    action.control.value = rule.do;
    form.control.value = rule.form ?? "";
    wing.control.value = rule.wing ?? "";
    side.control.value = rule.side ?? 0;
    ahead.control.value = rule.ahead ?? 0;
    update(ownNames, [], rule.target ?? "");
  }

  root.addEventListener("change", (event) => onChange(event.target === action.control));
  return {update, read, load};
}

const flags = ["enemy_wavering", "arrived"];      // moments that need no number

function openingRule() {
  return rules.find((rule) => rule.who.length === 1 && rule.who[0] === company.group);
}

function writeOpening(updateWhen = false) {
  let rule = openingRule();
  if (!rule) {
    rule = {who: [company.group]};
    rules.push(rule);
  }
  for (const key of ["form", "target", "wing", "side", "ahead"]) delete rule[key];
  Object.assign(rule, openingEditor.read());
  if (updateWhen) {
    const trigger = $("when").value;
    const value = $("when-value").valueAsNumber;
    rule.when = trigger ? {[trigger]: flags.includes(trigger) ? true : trigger === "losses" ? value / 100 : value} : {};
  }
  changed();
}

function changed() {
  planRevision++;
  dirty = true;
  notice("plan-result", "");
  updatePlanStatus();
}

function updatePlanStatus() {
  $("plan-status").textContent = dirty ? "Changes to send before the host starts." :
    planReady ? "Plan sent. Waiting for the host to start." : "Send your plan before the host starts the battle.";
  updateActions();
}

function updateTrigger() {
  const trigger = $("when").value;
  $("when-label").hidden = !trigger || flags.includes(trigger);
  $("when-value").disabled = $("when-label").hidden;
  $("when-unit").textContent = {time: "Seconds", enemy_within: "Metres away", losses: "Losses (%)"}[trigger] ?? "";
  $("when-value").max = trigger === "losses" ? "100" : "3600";
  $("when-value").step = "any";
}

function renderTerrain() {
  $("map-title").textContent = land.map ? `Deployment · ${words(land.map)}` : "Deployment field";
  const front = land.your_z_0_is_ahead ?? 0;
  const width = halfWidth() * 2;
  const [near, far] = mapDepthBounds();
  const depth = far - near;
  $("deploy").style.aspectRatio = `${width} / ${depth}`;
  $("ground").replaceChildren(...(land.features ?? []).map((feature) => {
    const mark = make("span", undefined, "terrain");
    mark.dataset.kind = feature.kind;
    mark.style.left = `${(feature.side + halfWidth()) / width * 100}%`;
    mark.style.top = `${(front - feature.ahead - near) / depth * 100}%`;
    mark.style.width = `${feature.width / width * 100}%`;
    mark.style.height = `${feature.depth / depth * 100}%`;
    return mark;
  }));
}

function placeMarker(marker, item) {
  const [near, far] = mapDepthBounds();
  marker.style.left = `${clamp((item.x / halfWidth() + 1) / 2, 0, 1) * 100}%`;
  marker.style.top = `${(item.z - near) / (far - near) * 100}%`;
  if (item.length !== undefined) {
    marker.style.setProperty("--work-length", `${item.length / (halfWidth() * 2) * 100}cqw`);
    marker.style.setProperty("--work-turn", `${item.turn}deg`);
  }
}

function pickPlacement(item) {
  if (pieces.includes(item)) {
    work = item;
  } else {
    work = undefined;
    company = item;
  }
  $("company-panel").hidden = Boolean(work);
  if (work) renderWork();
  else renderCompany();
  $("work-panel").hidden = !work;
  const selected = work ?? company;
  for (const [container, items] of [
    [$("deploy"), [...groups, ...pieces]], [$("company-picker"), groups], [$("works-picker"), pieces],
  ]) {
    Array.from(container.children).forEach((node, index) => node.setAttribute("aria-pressed", items[index] === selected));
  }
}

function renderWork() {
  const index = pieces.indexOf(work);
  const fixedLength = worksLimits().fixed_lengths[work.type];
  $("work-title").textContent = `W${index + 1} · ${words(work.type)}`;
  $("work-price").textContent = `${workCost(work.type, work.length)} credits`;
  notice("work-error", "");
  for (const [key, [low, high]] of Object.entries({x: [-halfWidth(), halfWidth()], ...worksLimits().bounds})) {
    const input = $(`work-${key}`);
    input.min = low;
    input.max = high;
    input.value = work[key];
  }
  $("work-length").disabled = fixedLength !== undefined;
}

function mapMarker(item, label, title, isWork) {
  const select = () => pickPlacement(item);
  const marker = button("", select);
  marker.append(make("span", label));
  marker.className = isWork ? "marker work-marker" : "marker";
  marker.setAttribute("aria-label", title);
  placeMarker(marker, item);
  let start;
  marker.addEventListener("pointerdown", (event) => {
    if (event.button !== 0 || !event.isPrimary) return;
    select();
    start = {x: event.clientX, y: event.clientY, side: item.x, depth: item.z};
    marker.setPointerCapture(event.pointerId);
  });
  marker.addEventListener("pointermove", (event) => {
    if (!start || !marker.hasPointerCapture(event.pointerId)) return;
    const bounds = $("deploy").getBoundingClientRect();
    const [near, far] = mapDepthBounds();
    const x = round(clamp(start.side + (event.clientX - start.x) / bounds.width * halfWidth() * 2, -halfWidth(), halfWidth()));
    const z = round(clamp(start.depth + (event.clientY - start.y) / bounds.height * (far - near), isWork ? near : 3, far));
    if (x === item.x && z === item.z) return;
    Object.assign(item, {x, z});
    const prefix = isWork ? "work" : "company";
    $(`${prefix}-x`).value = x;
    $(`${prefix}-z`).value = z;
    placeMarker(marker, item);
    changed();
  });
  marker.addEventListener("lostpointercapture", () => { start = undefined; });
  return marker;
}

function renderMarkers() {
  $("deploy").replaceChildren();
  $("company-picker").replaceChildren();
  $("works-picker").replaceChildren();
  $("works-picker").hidden = !pieces.length;
  for (const [index, unit] of groups.entries()) {
    const label = `${index + 1}. ${unit.group} · ${unit.count} ${words(unit.type)}`;
    $("deploy").append(mapMarker(unit, index + 1, `Place ${unit.group} · ${words(unit.type)}`, false));
    $("company-picker").append(button(label, () => pickPlacement(unit)));
  }
  for (const [index, piece] of pieces.entries()) {
    const number = `W${index + 1}`;
    const label = `${number} · ${words(piece.type)}`;
    $("deploy").append(mapMarker(piece, number, `Place ${label}`, true));
    const choose = button(label, () => pickPlacement(piece));
    choose.className = "work-choice";
    $("works-picker").append(choose);
  }
}

function renderCompany() {
  $("empty-company").hidden = Boolean(company);
  $("company-editor").hidden = !company;
  if (!company) return;
  $("company-title").textContent = `${company.count} ${words(company.type)}`;
  $("company-name").value = company.group;
  $("company-x").min = -halfWidth();
  $("company-x").max = halfWidth();
  for (const key of ["x", "z", "gap"]) $(`company-${key}`).value = company[key];
  $("split").disabled = company.count < 2 || groups.length >= 24;
  const rule = openingRule() ?? {do: defaultOrder()};
  openingEditor.load(rule, groupNames().filter(isOwnTarget));
  const [trigger = "", value = 0] = Object.entries(rule.when ?? {})[0] ?? [];
  $("when").value = trigger;
  $("when-value").value = trigger === "losses" ? round(value * 100) : flags.includes(trigger) ? 0 : value;
  updateTrigger();
}

function renderPlace() {
  renderTerrain();
  renderMarkers();
  pickPlacement(work ?? company);
  updatePlanStatus();
}

function loadPlan() {
  const plan = briefing.your_plan;
  pieces = worksLimits() ? (plan?.works ?? []).map((piece) => ({...piece})) : [];
  work = undefined;
  $("placement-help").textContent = worksLimits()
    ? "Drag companies and field works. The enemy is ahead."
    : "Drag a company or set its position below. The enemy is ahead.";
  groups = (plan?.units ?? []).map((unit) => ({...unit}));
  rules = (plan?.rules ?? []).map((rule) => ({...rule, who: [...rule.who]}));
  if (fixed() && (!groups.length || groups.some((unit) => tally(unit.type) > (army().men[unit.type] ?? 0)))) {
    groups = [];
    rules = [];
    for (const [kind, total] of Object.entries(army().men)) {
      for (let count = total; count > 0; count -= 40) groups.push(freshGroup(kind, Math.min(count, 40)));
    }
  }
  company = groups[0];
  for (const [id, key] of [["general", "commander"], ["says", "says"], ["expects", "expects"]]) {
    $(id).value = plan?.[key] ?? "";
  }
  makeCatalog();
  makeWorksCatalog();
  renderBuy();
  renderPlace();
}

function setupPlanner() {
  openingEditor = makeOrderEditor($("opening-order"), (actionChanged) => {
    if (actionChanged) openingEditor.update(groupNames().filter(isOwnTarget), [], "");
    else openingEditor.update(groupNames().filter(isOwnTarget));
    writeOpening();
  });
  $("company-name").addEventListener("change", () => {
    const name = $("company-name").value.trim();
    if (!/^[a-z][a-z0-9_ ]{0,15}$/.test(name) ||
        ["all", "left", "centre", "right"].includes(name) || (Object.hasOwn(briefing.types, name) && name !== company.type) ||
        (name !== company.group && groupNames().includes(name))) {
      $("company-name").value = company.group;
      notice("plan-result", "Use a unique lower-case name, 1–16 characters, starting with a letter.", true);
      return;
    }
    const previous = company.group;
    company.group = name;
    if (!groupNames().includes(previous)) {
      for (const rule of rules) {
        rule.who = rule.who.map((who) => who === previous ? name : who);
        if (["guard", "relieve"].includes(rule.do) && rule.target === previous) rule.target = name;
      }
    }
    changed();
    renderPlace();
  });
  for (const key of ["x", "z", "gap"]) {
    const input = $(`company-${key}`);
    input.addEventListener("change", () => {
      if (input.validity.valid) {
        company[key] = input.valueAsNumber;
        placeMarker($("deploy").children[groups.indexOf(company)], company);
        changed();
      } else {
        input.value = company[key];
      }
    });
  }
  $("split").addEventListener("click", () => {
    const count = Math.floor(company.count / 2);
    const split = freshGroup(company.type, count, company);
    const rule = openingRule();
    if (rule) rules.push({...rule, who: [split.group]});
    company.count -= count;
    groups.push(split);
    company = split;
    changed();
    renderPlace();
  });
  $("when").addEventListener("change", () => {
    $("when-value").value = $("when").value === "losses" ? 25 : $("when").value === "enemy_within" ? 15 : 10;
    updateTrigger();
    writeOpening(true);
  });
  $("when-value").addEventListener("change", () => writeOpening(true));
  for (const id of ["general", "says", "expects"]) $(id).addEventListener("input", changed);
  for (const key of ["x", "z", "length", "turn"]) {
    const input = $(`work-${key}`);
    input.addEventListener("change", () => {
      const value = input.valueAsNumber;
      if (!input.validity.valid) {
        input.value = work[key];
        notice("work-error", `Enter a value from ${input.min} to ${input.max}.`, true);
        return;
      }
      if (key === "length" && workCost(work.type, value) - workCost(work.type, work.length) > worksBalance()) {
        input.value = work.length;
        notice("work-error", "There are too few credits for that length.", true);
        return;
      }
      work[key] = value;
      placeMarker($("deploy").children[groups.length + pieces.indexOf(work)], work);
      renderWork();
      if (key === "length") renderBuy();
      changed();
    });
  }
  $("remove-work").addEventListener("click", () => {
    const index = pieces.indexOf(work);
    pieces.splice(index, 1);
    work = pieces[index] ?? pieces[index - 1];
    changed();
    renderBuy();
    renderPlace();
    const next = $("works-picker").children[pieces.indexOf(work)] ?? $("company-picker").children[groups.indexOf(company)];
    next?.focus();
  });
  $("plan-form").addEventListener("submit", (event) => {
    event.preventDefault();
    if (!$("company-editor").hidden) {
      for (const input of $("company-editor").querySelectorAll("input, select")) {
        if (!input.reportValidity()) return;
      }
    }
    const names = groupNames();
    const currentRules = rules
      .map((rule) => ({...rule, who: rule.who.filter((name) => names.includes(name) || !isOwnTarget(name))}))
      .filter((rule) => rule.who.length);
    for (const name of names) {
      if (!currentRules.some((rule) => rule.who.includes(name))) currentRules.push({who: [name], do: defaultOrder()});
    }
    mutate("plan", {
      general: $("general").value.trim() || `${words(briefing.side)} general`,
      says: $("says").value.trim() || currentRules.map((rule) => `${rule.who.join(", ")}: ${words(rule.do)}`).join(". ").slice(0, 160),
      expects: $("expects").value.trim() || "Hold the field.",
      army: groups, rules: currentRules,
      ...(worksLimits() ? {works: pieces} : {}),
    }, (result) => {
      dirty = false;
      planReady = true;
      const reserve = result.men_left_behind;
      const left = reserve ? `${Object.values(reserve).reduce((sum, n) => sum + n, 0)} left in reserve` : `${result.credits_left} credits left`;
      updatePlanStatus();
      return `Plan received · ${result.men} soldiers · ${left}.`;
    });
  });
}

function battleTargets() {
  const own = [...new Set((report?.own ?? []).map((unit) => unit.name).filter((name) => name && isOwnTarget(name)))];
  const enemy = [...new Set((report?.enemy ?? []).map((unit) => unit.kind).filter((kind) => Object.hasOwn(briefing.types, kind)))];
  return [own, enemy];
}

function formatClock(reportObj) {
  if (!Number.isFinite(reportObj?.time)) return "Awaiting the field report";
  const base = `${Math.floor(reportObj.time / 60)}:${String(Math.floor(reportObj.time % 60)).padStart(2, "0")} elapsed`;
  if (reportObj.phase === "battle" && reportObj.paused) return `${base} · Paused`;
  if (reportObj.phase === "battle" && Number.isFinite(reportObj.speed) && reportObj.speed > 0 && reportObj.speed < 1) {
    return `${base} · ${Math.round(reportObj.speed * 10) / 10}× slow`;
  }
  return base;
}

function selectedCompany() {
  return (report?.own ?? []).find((unit) => unit.name === reportWho);
}

function syncOrder() {
  const isCaptain = briefing?.role === "captain";
  if (isCaptain) reportWho = briefing.wing;
  const select = $("order-who");
  if (select.value !== reportWho) {
    if ([...select.options].some((opt) => opt.value === reportWho)) select.value = reportWho;
    else if (!isCaptain) reportWho = "";
  }
  orderEditor.update(...battleTargets());
  for (const row of $("own").querySelectorAll("button")) {
    row.setAttribute("aria-pressed", row.dataset.company === reportWho);
  }
  for (const mark of $("battle-deploy").querySelectorAll(".own-marker")) {
    mark.setAttribute("aria-pressed", mark.dataset.company === reportWho);
  }
  $("pick-all").hidden = isCaptain;
  $("pick-all").setAttribute("aria-pressed", reportWho === "all");
  const picked = selectedCompany();
  if (!reportWho) {
    $("selected-summary").textContent = "None picked · tap a company";
  } else if (reportWho === "all") {
    $("selected-summary").textContent = "All companies selected";
  } else if (picked) {
    $("selected-summary").textContent = [
      picked.name,
      `${picked.men ?? "?"} men`,
      picked.mood,
      words(picked.order),
    ].filter(Boolean).join(" · ");
  } else {
    $("selected-summary").textContent = `${reportWho} selected`;
  }
  updateActions();
}

function pickBattleWho(name) {
  if (briefing?.role === "captain") return;
  reportWho = reportWho === name ? "" : name;
  $("order-who").value = reportWho;
  syncOrder();
}

function setMoreOpen(open) {
  moreOpen = open;
  $("more-orders").hidden = !moreOpen;
  $("quick-more").setAttribute("aria-expanded", String(moreOpen));
}

function canSendOrderNow() {
  const now = performance.now();
  const cooling = Math.max(0, Math.ceil((orderReadyAt - now) / 1000));
  return connected && report?.phase === "battle" && !report.paused &&
    !busy.has("order") && cooling === 0 && Boolean(report.orders_left) && Boolean(reportWho);
}

function sendOrderPayload(payload, okText) {
  if (!reportWho) {
    notice("order-result", "Pick a company first.", true);
    return;
  }
  if (report?.paused) {
    notice("order-result", "Battle is paused — orders wait until play resumes.", true);
    return;
  }
  const hasFlag = payload.do === "move" && Number.isFinite(payload.side) && Number.isFinite(payload.ahead);
  if (hasFlag) {
    pendingFlag = {side: payload.side, ahead: payload.ahead, until: performance.now() + 9000};
    renderBattleField();
  }
  mutate("order", {who: reportWho, say: "", ...payload}, (result) => {
    orderReadyAt = performance.now() + result.next_order_in_seconds * 1000;
    report.orders_left = result.orders_left;
    orderPending = true;
    runnerSeen = false;
    pendingUntil = orderReadyAt;
    if (pendingFlag) pendingFlag.until = orderReadyAt + 2000;
    $("battle-cry").value = "";
    $("order-when").value = "";
    return okText;
  }).finally(() => {
    if (hasFlag && !orderPending) {
      pendingFlag = null;
      renderBattleField();
    }
  });
}

function renderBattleField() {
  const width = halfWidth() * 2;
  const depth = halfDepth() * 2;
  const box = $("battle-deploy");
  box.style.aspectRatio = `${width} / ${depth}`;
  const ground = $("battle-ground");
  const gSig = JSON.stringify([land.map, land.features, halfWidth(), halfDepth()]);
  if (ground.dataset.sig !== gSig) {
    ground.dataset.sig = gSig;
    const midline = make("span", undefined, "midline");
    const features = (land.features ?? []).map((feature) => {
      const mark = make("span", undefined, "terrain");
      mark.dataset.kind = feature.kind;
      mark.style.left = `${(feature.side + halfWidth()) / width * 100}%`;
      mark.style.top = `${(halfDepth() - feature.ahead) / depth * 100}%`;
      mark.style.width = `${feature.width / width * 100}%`;
      mark.style.height = `${feature.depth / depth * 100}%`;
      return mark;
    });
    ground.replaceChildren(midline, ...features);
  }
  const own = report?.own ?? [];
  const enemy = report?.enemy ?? [];
  if (pendingFlag && performance.now() > pendingFlag.until) pendingFlag = null;
  const sig = JSON.stringify([own, enemy, reportWho, pendingFlag]);
  if (box.dataset.sig === sig) return;
  box.dataset.sig = sig;
  const nodes = [];
  for (const unit of own) {
    if (!Number.isFinite(unit.side) || !Number.isFinite(unit.ahead)) continue;
    const mark = button(`${unit.name} · ${unit.men ?? "?"}`, () => pickBattleWho(unit.name));
    mark.className = "battle-marker own-marker";
    mark.dataset.company = unit.name;
    mark.setAttribute("aria-pressed", String(unit.name === reportWho));
    mark.style.left = `${clamp((unit.side + halfWidth()) / width, 0.04, 0.96) * 100}%`;
    mark.style.top = `${clamp((halfDepth() - unit.ahead) / depth, 0.04, 0.96) * 100}%`;
    nodes.push(mark);
  }
  for (const foe of enemy) {
    if (!Number.isFinite(foe.side) || !Number.isFinite(foe.ahead)) continue;
    const label = `${words(foe.kind)} ${foe.men ?? "?"}`;
    const mark = button(label, () => {
      if (!reportWho) {
        notice("order-result", "Pick a company first to attack.", true);
        return;
      }
      if (!canSendOrderNow()) return;
      const scope = foe.wing ? ` (${foe.wing})` : "";
      sendOrderPayload(
        {do: "charge", target: foe.kind, ...(foe.wing ? {wing: foe.wing} : {})},
        `Charging ${words(foe.kind)}${scope}.`,
      );
    });
    mark.className = "battle-marker enemy-marker";
    mark.setAttribute("aria-label", `Attack ${words(foe.kind)} on ${foe.wing ?? "the field"} (${foe.men ?? "?"} seen)`);
    mark.style.left = `${clamp((foe.side + halfWidth()) / width, 0.04, 0.96) * 100}%`;
    mark.style.top = `${clamp((halfDepth() - foe.ahead) / depth, 0.04, 0.96) * 100}%`;
    nodes.push(mark);
  }
  if (pendingFlag) {
    const flag = make("span", undefined, "battle-marker flag-marker");
    flag.setAttribute("aria-hidden", "true");
    flag.style.left = `${clamp((pendingFlag.side + halfWidth()) / width, 0.03, 0.97) * 100}%`;
    flag.style.top = `${clamp((halfDepth() - pendingFlag.ahead) / depth, 0.03, 0.97) * 100}%`;
    nodes.push(flag);
  }
  box.replaceChildren(...nodes);
}

function reportRows(id, entries, empty, render) {
  const box = $(id);
  const signature = JSON.stringify(entries);
  if (signature === box.dataset.report) return;
  box.dataset.report = signature;
  box.replaceChildren(...(entries.length ? entries.map(render) : [make(box.matches("ul") ? "li" : "p", empty)]));
}

function renderSpectator() {
  $("watch-time").textContent = formatClock(report);
  for (const side of ["red", "blue"]) {
    const data = report.sides?.[side] ?? {men: 0, companies: []};
    $(`watch-${side}-count`).textContent = `${data.men ?? 0} men standing`;
    reportRows(`watch-${side}`, data.companies ?? [], "No companies reported.", (unit) => {
      const row = make("div", undefined, "report-row");
      row.append(make("strong", unit.name), make("small", [
        `${unit.men ?? "?"} men`, unit.mood, words(unit.order),
      ].filter(Boolean).join(" · ")));
      return row;
    });
  }
  reportRows("watch-news", [...(report.news ?? [])].reverse(), "No public dispatches yet.", (line) => make("li", line));
}

function renderBattle() {
  const isCaptain = briefing.role === "captain";
  const own = report.own ?? [];
  const seen = report.enemy ?? [];
  $("battle-time").textContent = formatClock(report);
  const targets = isCaptain
    ? [[briefing.wing, `${briefing.wing} wing`]]
    : [["", "Pick a company…"],
       ...[...new Set(own.map((unit) => unit.name).filter(Boolean))].map((name) => [name, name]),
       ["all", "All companies"]];
  optionList($("order-who"), targets, reportWho);
  if (isCaptain) reportWho = briefing.wing;
  else if (!targets.some(([v]) => v === reportWho)) reportWho = "";
  reportRows("own", own, "Awaiting reports from your companies.", (unit) => {
    const line = isCaptain ? make("div", undefined, "report-row") : button("", () => pickBattleWho(unit.name));
    line.dataset.company = unit.name;
    line.append(make("strong", unit.name), make("small", [
      `${unit.men ?? "?"} men`, unit.mood, words(unit.order), unit.form,
      unit.hurt_resting ? `${unit.hurt_resting} binding wounds` : "",
    ].filter(Boolean).join(" · ")));
    return line;
  });
  reportRows("enemy", seen, "No enemy companies reported.", (unit) => {
    const row = isCaptain ? make("div", undefined, "report-row") : button("", () => {
      if (!reportWho) {
        notice("order-result", "Pick a company first to attack.", true);
        return;
      }
      if (!canSendOrderNow()) return;
      const scope = unit.wing ? ` (${unit.wing})` : "";
      sendOrderPayload(
        {do: "charge", target: unit.kind, ...(unit.wing ? {wing: unit.wing} : {})},
        `Charging ${words(unit.kind)}${scope}.`,
      );
    });
    row.append(make("strong", words(unit.kind)), make("small", [
      unit.wing, `${unit.men ?? "?"} seen`, unit.mood,
      Number.isFinite(unit.ahead) ? `${Math.abs(unit.ahead)} m ${unit.ahead < 0 ? "on our side" : "past the middle"}` : "",
      !isCaptain ? "tap to charge" : "",
    ].filter(Boolean).join(" · ")));
    return row;
  });
  const works = report.works ?? [];
  $("battle-works-panel").hidden = !works.length;
  reportRows("battle-works", works, "No works reported.", (piece) => {
    const row = make("div", undefined, "report-row");
    const state = make("span", words(piece.state), "work-state");
    state.dataset.state = piece.state;
    const details = make("small");
    const across = piece.side === 0 ? "centre" : `${Math.abs(piece.side)} m ${piece.side < 0 ? "left" : "right"}`;
    const along = piece.ahead === 0 ? "at the middle" : `${Math.abs(piece.ahead)} m ${piece.ahead < 0 ? "on our side" : "past the middle"}`;
    details.append(state, ` · ${piece.length} m long · ${across}, ${along}`);
    row.append(make("strong", `${piece.whose === "yours" ? "Yours" : "Enemy"} · ${words(piece.type)}`), details);
    return row;
  });
  reportRows("news", [...(report.news ?? [])].reverse(), "No field news yet.", (line) => make("li", line));
  reportRows("letters", [...(report.enemy_talk?.heard ?? [])].reverse(), "No enemy dispatches yet.",
    (letter) => make("li", `${labels[letter.kind] ?? words(letter.kind)} · ${letter.words}`));
  renderBattleField();
  syncOrder();
}

function showAccord() {
  const accord = report?.accord;
  $("accord").hidden = !accord || report.phase === "over";
  if (!accord) return;
  const names = (list) => list.length ? list.join(", ") : "nothing";
  const broken = Object.entries(accord.broken_by).map(([term, by]) => `${term} (by ${by === "you" ? "you" : "the enemy"})`);
  $("accord-state").textContent = `Sworn: ${names(accord.sworn)}. They offer: ${names(accord.enemy_offers)}. You offer: ${names(accord.you_offered)}.` +
    (broken.length ? ` Broken: ${broken.join(", ")}.` : "");
}

for (const button of $("accord").querySelectorAll("button")) {
  button.addEventListener("click", () => {
    const kind = button.dataset.terms;
    if (kind === "break_terms" && !window.confirm("Break your word?")) return;
    const terms = [...$("accord").querySelectorAll("input:checked")].map((box) => box.value);
    mutate("parley", {kind, message: button.textContent, ...(["offer_terms", "break_terms"].includes(kind) ? {terms} : {})}, (result) => {
      report.accord = result.accord;
      showAccord();
      return "";
    }, "accord-result");
  });
}

function setupBattle() {
  if (battleReady) return;
  battleReady = true;
  orderEditor = makeOrderEditor($("live-order"), (actionChanged) => {
    if (actionChanged) orderEditor.update(...battleTargets(), "");
    else syncOrder();
  });
  $("order-who").addEventListener("change", () => {
    reportWho = $("order-who").value;
    syncOrder();
  });
  $("pick-all").addEventListener("click", () => {
    if (briefing?.role === "captain") return;
    reportWho = reportWho === "all" ? "" : "all";
    $("order-who").value = reportWho;
    syncOrder();
  });
  $("quick-more").addEventListener("click", () => setMoreOpen(!moreOpen));
  for (const id of ["quick-hold", "quick-charge", "quick-fall-back"]) {
    $(id).addEventListener("click", () => {
      if (!canSendOrderNow()) {
        if (!reportWho) notice("order-result", "Pick a company first.", true);
        else if (report?.paused) notice("order-result", "Battle is paused — orders wait until play resumes.", true);
        return;
      }
      const action = $(id).dataset.quick;
      sendOrderPayload({do: action}, `Ordered ${words(action)}.`);
    });
  }
  $("battle-field").addEventListener("click", (event) => {
    if (event.target.closest("button")) return;
    if (!reportWho) {
      notice("order-result", "Pick a company first to move.", true);
      return;
    }
    if (!canSendOrderNow()) {
      if (report?.paused) notice("order-result", "Battle is paused — orders wait until play resumes.", true);
      return;
    }
    const bounds = $("battle-deploy").getBoundingClientRect();
    if (bounds.width <= 0 || bounds.height <= 0) return;
    const xFrac = clamp((event.clientX - bounds.left) / bounds.width, 0, 1);
    const yFrac = clamp((event.clientY - bounds.top) / bounds.height, 0, 1);
    const side = roundHalf(clamp(xFrac * halfWidth() * 2 - halfWidth(), -halfWidth() - 2, halfWidth() + 2));
    const ahead = roundHalf(clamp(halfDepth() - yFrac * halfDepth() * 2, -halfDepth() + 2, halfDepth() - 2));
    sendOrderPayload({do: "move", side, ahead}, `Moving to ${side} m side, ${ahead} m ahead.`);
  });
  $("order-form").addEventListener("submit", (event) => {
    event.preventDefault();
    reportWho = $("order-who").value;
    sendOrderPayload({
      say: $("battle-cry").value.trim(),
      ...orderEditor.read(),
      ...($("order-when").value ? {when: {[$("order-when").value]: $("order-when").value === "enemy_within" ? 12 : true}} : {}),
    }, "Order sent.");
  });
  $("parley-kind").addEventListener("change", updateActions);
  $("parley-form").addEventListener("submit", (event) => {
    event.preventDefault();
    if (report?.paused) {
      notice("parley-result", "Battle is paused — heralds ride when play resumes.", true);
      return;
    }
    const kind = $("parley-kind").value;
    mutate("parley", {kind, message: $("words").value.trim()}, (result) => {
      $("words").value = "";
      parleyReadyAt = performance.now() + 5000;
      if (kind === "accept" || kind === "refuse") report.open_offer = undefined;
      return result.battle_ends ? "Terms agreed. Waiting for the battle to end." : "Dispatch sent.";
    });
  });
}

function updateActions() {
  if (!briefing || briefing.role === "spectator") return;
  $("send-plan").disabled = !connected || !groups.length || busy.has("plan") || report?.phase !== "lobby";
  if (!report || report.phase === "lobby") return;
  const now = performance.now();
  const cooling = Math.max(0, Math.ceil((orderReadyAt - now) / 1000));
  const runners = report.on_the_way ?? [];
  if (runners.length) runnerSeen = true;
  else if (runnerSeen || pendingUntil <= now) {
    orderPending = false;
    pendingFlag = null;
  }
  const pausedNote = report.paused ? "Battle paused." : "";
  const runnerStatus = runners.length ? `Runner still out · ${runners.join(" · ")}.` :
    orderPending ? "Runner dispatched · awaiting confirmation from the field." : "";
  const canAct = connected && report.phase === "battle" && !report.paused;
  $("runner-status").textContent = report.phase === "over" ? "The battle has ended." :
    [pausedNote, runnerStatus, `${report.orders_left ?? 0} orders left.`,
      cooling ? `Next order in ${cooling}s.` : (report.paused ? "Orders resume when play continues." : "You may send an order.")].filter(Boolean).join(" ").trim();
  const orderBlocked = !canAct || busy.has("order") || cooling > 0 || !report.orders_left || !reportWho;
  $("send-order").disabled = orderBlocked;
  for (const id of ["quick-hold", "quick-charge", "quick-fall-back"]) {
    $(id).disabled = orderBlocked;
  }
  const offer = report.phase === "battle" ? report.open_offer : undefined;
  $("offer").textContent = offer ?
    `${offer.from === "enemy" ? "Enemy offer" : "Your offer"} · ${labels[offer.kind] ?? words(offer.kind)} · ${Math.max(0, offer.lapses_in)}s left` :
    "No open offer.";
  const kind = $("parley-kind").value;
  const hasEnemyOffer = offer?.from === "enemy";
  for (const option of $("parley-kind").options) {
    if (["accept", "refuse"].includes(option.value)) option.disabled = !hasEnemyOffer;
  }
  const heraldWait = Math.max(0, Math.ceil((parleyReadyAt - now) / 1000));
  $("send-parley").disabled = !canAct || busy.has("parley") || (heraldWait > 0 && kind !== "accept") ||
    (["accept", "refuse"].includes(kind) && !hasEnemyOffer);
  $("send-parley").textContent = canAct && heraldWait > 0 && kind !== "accept" ? `Herald returns in ${heraldWait}s` : "Send dispatch";
}

async function mutate(action, data, finish, where = `${action}-result`) {
  if (busy.has(action) || !connected) return;
  busy.add(action);
  updateActions();
  const submittedRevision = planRevision;
  try {
    const result = await call(action, data);
    // A plan can be edited while its request is in flight.
    const edited = submittedRevision !== planRevision;
    const message = finish(result);
    if (action === "plan" && edited) changed();
    notice(where, message);
  } catch (error) {
    notice(where, error.message, true);
    if (error.status === 401) {
      revoked = true;
      showConnection("This join link was revoked or replaced. Ask the host for a new link.", true);
    }
  } finally {
    busy.delete(action);
    updateActions();
  }
}

function showConnection(message, error = false) {
  connected = !message;
  notice("connection", message, error);
  updateActions();
}

function applyIdentity() {
  if (briefing.role === "spectator") {
    document.body.dataset.side = "watch";
    $("seat-name").textContent = "Spectator · filtered view";
    return;
  }
  document.body.dataset.side = briefing.side;
  $("seat-name").textContent = `${briefing.side.toUpperCase()} · ${briefing.wing ? `${briefing.wing} captain` : "general"}`;
}

function resetBattleUi() {
  orderReadyAt = parleyReadyAt = pendingUntil = 0;
  orderPending = runnerSeen = false;
  pendingFlag = null;
  reportWho = briefing?.role === "captain" ? briefing.wing : "";
  setMoreOpen(false);
  for (const id of ["order-result", "parley-result", "plan-result"]) notice(id, "");
}

async function consume(next) {
  const previous = report?.phase;
  const seatChanged = briefing && (
    next.seat !== briefing.seat || next.side !== briefing.side ||
    next.role !== briefing.role || next.wing !== briefing.wing
  );
  const seqReset = report && Number.isFinite(next.seq) && Number.isFinite(report.seq) && next.seq < report.seq;
  report = next;
  if (seatChanged || seqReset) {
    const oldSide = briefing.side;
    briefing = await call("briefing");
    land = briefing.land ?? {};
    applyIdentity();
    resetBattleUi();
    if (briefing.role === "general") {
      planReady = Boolean(briefing.your_plan);
      dirty = false;
      if (!plannerReady) {
        setupPlanner();
        plannerReady = true;
      }
      loadPlan();
    }
    if (seatChanged && oldSide && briefing.side && oldSide !== briefing.side) {
      notice("connection", `Swapped to ${briefing.side.toUpperCase()} side for the rematch.`);
    }
  }
  if (briefing.role === "spectator") {
    $("phase").textContent = next.phase === "lobby" ? "Waiting to begin" :
      next.phase === "over" ? "Battle ended" : "Watching live";
    renderSpectator();
    setView();
    return;
  }
  showAccord();
  if (next.phase === "lobby") {
    $("phase").textContent = briefing.role === "captain" ? "Waiting for the host to start" : "Preparing for battle";
    if (previous && previous !== "lobby") {
      resetBattleUi();
      if (briefing.role === "general") {
        briefing = await call("briefing");
        land = briefing.land;
        planReady = Boolean(briefing.your_plan);
        dirty = false;
        loadPlan();
      }
    }
    if (next.land && JSON.stringify(next.land) !== JSON.stringify(land)) {
      land = next.land;
      if (briefing.role === "general") {
        for (const item of [...groups, ...pieces]) {
          if (Math.abs(item.x) > halfWidth()) {
            item.x = clamp(item.x, -halfWidth(), halfWidth());
            changed();
          }
        }
        renderPlace();
      }
    }
  } else {
    if (next.next_order_in_seconds) {
      orderReadyAt = Math.max(orderReadyAt, performance.now() + next.next_order_in_seconds * 1000);
    }
    $("phase").textContent = next.phase === "over" ? "Battle ended" : (next.paused ? "Battle paused" : "Battle underway");
    renderBattle();
  }
  setView();
  updateActions();
}

async function start() {
  if (!/^[A-Za-z0-9_-]+$/.test(token)) {
    $("phase").textContent = "Seat link needed";
    showConnection("Open the complete join link from your host.", true);
    return;
  }
  let ready = false;
  while (!revoked) {
    const began = performance.now();
    try {
      if (!ready) {
        briefing = await call("briefing");
        if (briefing.role !== "spectator" && !briefing.your_army) {
          throw new Error("This link is for a different game room.");
        }
        land = briefing.land ?? {};
        applyIdentity();
        if (briefing.role !== "spectator") {
          setupBattle();
          if (briefing.role === "general" && !plannerReady) {
            planReady = Boolean(briefing.your_plan);
            setupPlanner();
            plannerReady = true;
            loadPlan();
          }
        }
        ready = true;
      }
      const next = report
        ? await call("wait", {since_seq: report.seq, timeout_seconds: report.phase === "battle" ? 2 : 5})
        : await call("observe");
      showConnection("");
      await consume(next);
      await sleepOrWake(Math.max(0, 750 - (performance.now() - began)));
    } catch (error) {
      if (error.status === 401) {
        revoked = true;
        $("phase").textContent = "Join link rejected";
        showConnection("This join link was revoked or replaced. Ask the host for a new link.", true);
        return;
      }
      showConnection(`Connection lost — reconnecting… ${error.message}`, true);
      await sleepOrWake(error.status === 429 ? 5000 : 2500);
    }
  }
}

document.querySelectorAll("[data-view]").forEach((node) => node.addEventListener("click", () => show(node.dataset.view)));
document.addEventListener("visibilitychange", () => { if (!document.hidden && wakePoll) wakePoll(); });
window.addEventListener("online", () => { if (wakePoll) wakePoll(); });
window.addEventListener("orientationchange", () => {
  if (view === "command" && report && briefing?.role !== "spectator") renderBattleField();
});
window.addEventListener("resize", () => {
  if (view === "command" && report && briefing?.role !== "spectator") renderBattleField();
});
setInterval(updateActions, 250);
start();
