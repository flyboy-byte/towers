"""Lords and generals with no model behind them, so a war can always be played and watched."""
from .realm import KIND_ROOM, LINKS, PLACES, SEASONS, heads, room

STYLES = ("bold", "careful", "sly", "stubborn")
SPEECH = {
    "bold": ("Straight at them, before they are ready.", "They break in the first minute."),
    "careful": ("We hold, and let them come to us.", "They tire on our shields."),
    "sly": ("Give them something to look at, and come round behind.", "They never see our horsemen until it is late."),
    "stubborn": ("Close up. Nobody moves until I say.", "They run out of men before we do."),
}


def _pledge_line(realm, lord, style, mine, foes):
    """Optionally announce one public pledge via open letter so computer lords use promises too."""
    if realm.season >= SEASONS or realm.active_pledges(lord=lord):
        return None
    # Collect border info
    borders = []
    targets = []
    for p in mine:
        adj_foe = [q for q in LINKS[p] if realm.owner[q] not in (None, lord)]
        if adj_foe:
            borders.append((p, len(adj_foe), room(realm.men[p])))
        for q in LINKS[p]:
            other = realm.owner[q]
            if other == lord:
                continue
            if other and realm.pact(lord, other):
                continue
            targets.append((other is not None, room(realm.men[q]), q, p, other))
    deadline = min(SEASONS, realm.season + 2)
    if style == "bold" and targets:
        # Swear to take the best adjacent place (prefer contested or central High Cross)
        _, _, q, _, other = min(targets, key=lambda t: (t[2] != "High Cross", not t[0], t[1]))
        say = "Our banners will fly over it." if other else "No empty hill stays unguarded."
        return f"PLEDGE: take {q} by season {deadline}. {say}"
    if style == "stubborn" and borders:
        # Swear to hold the most exposed border place
        p, _, _ = max(borders, key=lambda b: (b[1], -b[2]))
        hold_to = min(SEASONS, realm.season + 3)
        return f"PLEDGE: hold {p} through season {hold_to}. Come try us."
    if style == "careful":
        foe_places = [(t[1], t[2]) for t in targets if t[0]]
        if foe_places and len(foes) > 1:
            _, q = max(foe_places)
            return f"PLEDGE: spare {q} through season {deadline}. Keep one road quiet."
        if borders:
            p, _, _ = max(borders, key=lambda b: (b[1], b[2]))
            return f"PLEDGE: hold {p} through season {deadline}. We stand where we are."
    if style == "sly" and targets:
        # Sly lords either bluff a spare or swear a bold take on a soft target
        foe_targets = [t for t in targets if t[0]]
        if foe_targets and realm.rng.random() < 0.55:
            _, _, q, _, _ = max(foe_targets, key=lambda t: t[1])
            return f"PLEDGE: spare {q} through season {deadline}. I look elsewhere."
        _, _, q, _, _ = min(targets, key=lambda t: t[1])
        return f"PLEDGE: take {q} by season {deadline}. Watch the road."
    return None


def season(realm, lord, style):
    """One council turn: (letters, pact offers, moves, muster)."""
    mine = realm.holds(lord)
    daring = {"bold": 0.95, "careful": 1.35, "sly": 1.1, "stubborn": 1.2}[style]
    foes = [n for n in realm.alive() if n != lord]
    offers, letters, moves = [], [], []
    # Lords remember who broke oaths and who spared their men
    spared_by = {s["spared_by"] for s in realm.spared if s["owner"] == lord and s["spared_by"] in foes}
    trustworthy = [n for n in foes if realm.lords[n].get("oaths_broken", 0) == 0]
    pact_pool = trustworthy if (style in ("careful", "stubborn") and trustworthy) else foes
    strongest = max(pact_pool, key=lambda n: len(realm.holds(n)), default=None)
    for n in foes:
        if (n, lord) in realm.offers:
            untrust = realm.lords[n].get("oaths_broken", 0) > 0
            if style == "bold" and realm.rng.random() < 0.5:
                continue
            if untrust and style in ("careful", "stubborn"):
                continue
            offers.append(n)
    if strongest and style in ("careful", "sly") and len(foes) > 1 and not realm.sworn_to(lord) and realm.season % 3 == 1:
        offers.append(strongest)
        letters.append((strongest, "Let us not waste men on each other. Peace, for three seasons?"))

    # Optionally announce one public pledge via open letter
    my_pledge = _pledge_line(realm, lord, style, mine, foes)
    if my_pledge:
        letters.append(("all", my_pledge))

    # Active pledges shape decisions for both promiser and rivals
    my_takes = {p["place"]: p["by_season"] for p in realm.active_pledges(lord=lord) if p["kind"] == "take"}
    my_holds = {p["place"]: p["by_season"] for p in realm.active_pledges(lord=lord) if p["kind"] == "hold"}
    my_spares = {p["place"]: p["by_season"] for p in realm.active_pledges(lord=lord) if p["kind"] == "spare"}
    foe_threat = {p["place"] for p in realm.active_pledges() if p["lord"] != lord and p["kind"] == "take" and realm.owner[p["place"]] == lord}
    spared_homes = {s["location"] for s in realm.spared if s["owner"] == lord and s["status"] == "home" and s.get("where")}

    claimed = set()
    for p in sorted(mine, key=lambda q: -room(realm.men[q])):
        men = realm.men[p]
        if not men:
            continue
        # Hold pledged places and places enemies swore to take, unless strongly outnumbering or safe
        must_hold = p in my_holds or p in foe_threat
        options = []
        for q in LINKS[p]:
            other = realm.owner[q]
            if other == lord or q in claimed:
                continue
            if other and realm.pact(lord, other) and not (style == "sly" and realm.rng.random() < 0.15):
                continue
            if q in my_spares and not (style == "sly" and room(realm.men[q]) < 6 and realm.rng.random() < 0.25):
                continue
            guard = room(realm.men[q])
            # More eager to press toward own 'take' pledge as deadline nears
            need = daring * (0.85 if q in my_takes else 1.0)
            if room(men) > guard * need + 2:
                # Score: prefer take-pledge target, empty ground, non-benefactors, weaker guards
                avoid_benefactor = 1 if (style == "careful" and other in spared_by and len(foes) > 1) else 0
                is_take = 0 if q in my_takes else 1
                options.append((is_take, avoid_benefactor, guard > 0, guard, q))
        if options:
            _, _, _, _, q = min(options)
            # If this place is sworn to be held or threatened, leave at least half behind
            if must_hold and q not in my_takes:
                if heads(men) < 16:
                    continue
                stay = {k: (n + 1) // 2 for k, n in men.items()}
            elif realm.owner[q] is None and heads(men) > 14:      # empty land: half is plenty
                stay = {k: n // 2 for k, n in men.items()}
            else:
                stay = {}
            go = {k: n - stay.get(k, 0) for k, n in men.items() if n - stay.get(k, 0) > 0}
            if go:
                claimed.add(q)
                moves.append({"from": p, "to": q, "men": go})
        elif must_hold or (p in spared_homes and style in ("careful", "stubborn") and any(realm.owner[q] not in (None, lord) for q in LINKS[p])):
            continue
        elif all(realm.owner[q] == lord for q in LINKS[p]):
            # nothing to guard here: walk toward a threatened/pledged place or the nearest border
            seen, todo = {p}, [(q, q) for q in LINKS[p]]
            goal = None
            while todo:
                q, first = todo.pop(0)
                if q in foe_threat or q in my_holds:
                    goal = first
                    break
                if realm.owner[q] != lord:
                    goal = goal or first
                    if not foe_threat and not my_holds:
                        break
                if q not in seen:
                    seen.add(q)
                    todo += [(r, first) for r in LINKS[q]]
            if goal:
                moves.append({"from": p, "to": goal})
    muster = {p: realm.rng.choice(PLACES[p][3]) for p in mine}
    return letters, offers, moves, muster


def battle_plan(name, men, style, most=None, dug_in=False):
    """Place whatever soldiers there are, and rules to match the general's temper."""
    units, rules = [], []
    says, expects = SPEECH[style]
    row = 8.0
    front = {k: men[k] for k in ("shield", "heavy_spear", "spearman", "pike") if men.get(k)}
    foot = {k: men[k] for k in ("knight", "halberd", "berserker", "axe", "sword", "netman", "levy") if men.get(k)}
    shot = {k: men[k] for k in ("archer", "crossbow", "javelin", "firepot", "ballista") if men.get(k)}
    riders = {k: men[k] for k in ("lancer", "horse") if men.get(k)}

    def put(kind, group, x, z, n, gap):
        while n > 0:
            units.append({"type": kind, "group": group, "x": x, "z": min(28, z), "count": min(n, 24), "gap": gap})
            n -= 24
            z += 1.4

    for kind, n in front.items():
        put(kind, "wall", 0, row, n, 1.05)
        row += 1.4
    if foot:
        if style == "sly" and len(foot) > 1 and front:
            first, *rest = foot.items()
            put(first[0], "hook", -14, row + 2, first[1], 1.3)
            foot = dict(rest)
        for kind, n in foot.items():
            put(kind, "foot", 0, row + 0.6, n, 1.2)
            row += 1.5
    for kind, n in shot.items():
        put(kind, "shot", 0, row + 2.5, n, 1.6)
        row += 1.6
    for kind, n in riders.items():
        put(kind, "riders", 18, 12, n, 1.9)
    if men.get("standard"):
        put("standard", "foot" if foot else "wall", 0, row, men["standard"], 3)
    for kind in ("sergeant", "drummer"):
        if men.get(kind):
            put(kind, "wall" if front else "foot", 0, 9.4 if kind == "sergeant" else row + 1, men[kind], 6)

    def add(who, do, **extra):
        if any(u["group"] == who for u in units):
            rules.append({"who": who, "do": do, **extra})

    if style == "bold":
        add("riders", "charge", form="wedge", why="Hit them while they are still thinking.")
        add("wall", "advance")
        add("foot", "charge", when={"enemy_within": 14}, say="Into them!", why="Momentum wins this.")
    elif style == "sly":
        add("wall", "hold", form="wall", why="The centre only has to stand there.")
        add("foot", "guard" if front else "hold", **({"target": "wall"} if front else {}))
        add("riders", "move", side=27, ahead=6, why="Wide, where they are not looking.")
        add("riders", "charge", target="archer", when={"time": 14}, say="Now! Behind them!", why="A blow from behind is worth two.")
        add("hook", "charge", when={"time": 16}, why="Both sides at once.")
        add("foot", "charge", when={"time": 24})
    else:
        add("wall", "hold", form="ring" if style == "stubborn" and riders == {} else "wall", why="They must come to us.")
        add("foot", "hold", why="Kept back until they are tired.")
        add("riders", "guard", target="shot" if shot else "foot" if foot else "wall", why="Keep their horse off our backs.")
        add("foot", "charge", when={"enemy_within": 6}, say="Now!")
        add("riders", "charge", when={"enemy_wavering": True}, say="Run them down!", why="They are breaking.")
    add("shot", "skirmish" if style != "stubborn" else "hold", why="Every step costs them.")
    for g in ("wall", "foot"):
        add(g, "charge", when={"enemy_wavering": True}, say="Forward! Finish it!")
        add(g, "rally", when={"losses": 0.45}, say="Stand! To me!")
    rules[:] = [r for r in rules if r["do"] != "guard" or any(u["group"] == r["target"] for u in units)]
    built = []
    if dug_in and style in ("careful", "stubborn"):
        built = [{"type": "stakes", "x": x, "z": 5.5, "length": 12} for x in (-10, 10)]
    elif dug_in and style == "sly":
        built = [{"type": "caltrops", "x": 0, "z": 1, "length": 20}]
    return {"works": built, "general": name, "says": says, "expects": expects, "army": units[:most or 24], "rules": rules[:24]}
