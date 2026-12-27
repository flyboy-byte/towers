"""Lords and generals with no model behind them, so a war can always be played and watched."""
from .realm import KIND_ROOM, LINKS, PLACES, heads, room

STYLES = ("bold", "careful", "sly", "stubborn")
SPEECH = {
    "bold": ("Straight at them, before they are ready.", "They break in the first minute."),
    "careful": ("We hold, and let them come to us.", "They tire on our shields."),
    "sly": ("Give them something to look at, and come round behind.", "They never see our horsemen until it is late."),
    "stubborn": ("Close up. Nobody moves until I say.", "They run out of men before we do."),
}


def season(realm, lord, style):
    """One council turn: (letters, pact offers, moves, muster)."""
    mine = realm.holds(lord)
    daring = {"bold": 0.95, "careful": 1.35, "sly": 1.1, "stubborn": 1.2}[style]
    foes = [n for n in realm.alive() if n != lord]
    offers, letters, moves = [], [], []
    strongest = max(foes, key=lambda n: len(realm.holds(n)), default=None)
    for n in foes:
        if (n, lord) in realm.offers and not (style == "bold" and realm.rng.random() < 0.5):
            offers.append(n)
    if strongest and style in ("careful", "sly") and len(foes) > 1 and not realm.sworn_to(lord) and realm.season % 3 == 1:
        offers.append(strongest)
        letters.append((strongest, "Let us not waste men on each other. Peace, for three seasons?"))
    claimed = set()
    for p in sorted(mine, key=lambda q: -room(realm.men[q])):
        men = realm.men[p]
        if not men:
            continue
        options = []
        for q in LINKS[p]:
            other = realm.owner[q]
            if other == lord or q in claimed:
                continue
            if other and realm.pact(lord, other) and not (style == "sly" and realm.rng.random() < 0.15):
                continue
            guard = room(realm.men[q])
            if room(men) > guard * daring + 2:
                options.append((guard > 0, guard, q))
        if options:
            _, _, q = min(options)
            claimed.add(q)
            stay = {}
            if realm.owner[q] is None and heads(men) > 14:      # empty land: half is plenty
                stay = {k: n // 2 for k, n in men.items()}
            go = {k: n - stay.get(k, 0) for k, n in men.items() if n - stay.get(k, 0) > 0}
            moves.append({"from": p, "to": q, "men": go})
        elif all(realm.owner[q] == lord for q in LINKS[p]):
            # nothing to guard here: walk toward the nearest border
            seen, todo = {p}, [(q, q) for q in LINKS[p]]
            while todo:
                q, first = todo.pop(0)
                if realm.owner[q] != lord:
                    moves.append({"from": p, "to": first})
                    break
                if q not in seen:
                    seen.add(q)
                    todo += [(r, first) for r in LINKS[q]]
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
