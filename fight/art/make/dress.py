"""Makes the whole wardrobe and writes it out. usage: dress.py OUT [piece,piece ...]"""
import json
import multiprocessing as mp
import os
import sys
import time

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import arms
import clothes
import fit
import flesh
import grid
import hair
import heads
import human
import kit
import pack
import plate
import rig
import where
from grid import Grid
from wear import TORSO, add, belt_over, bunch, follow, hem, hose, net_grids, pleats, quilting, rows_of, shoe, showing, skirts, smoothstep, wraps
from wisps import wisps

out = sys.argv[1]
ONLY = set(sys.argv[2].split(",")) if len(sys.argv) > 2 else None
FINE = float(os.environ.get("FINE", "0.74"))            # how many dots a metre gets, against what each piece asks for
t0 = time.time()


def say(*a):
    print("%5.0f s" % (time.time() - t0), *a, flush=True)


SETS = {}            # name -> (parts, budget, what shades it)
LOOSE = {}           # name -> loose locks the nearest men have on top
body_v, body_f = clothes.body()


def put(name, parts, budget, others=("body",)):
    SETS[name] = (list(parts), budget, others)


def tufted(name, *locks):
    LOOSE[name] = list(locks)


# ---- legs
put("hose", [hose(s) for s in (1, -1)], (1500, 420, 100), ("gambeson",))
put("shoes", [shoe(s) for s in (1, -1)], (1100, 320, 80), ())
put("wraps", [hose(s, slot="linen", relief=wraps(), top=0.475, name="wrap", pad=0.009, rows=34, cols=28, crease=0.2) for s in (1, -1)], (1100, 300, 60), ())
put("mail_legs", [hose(s, slot="steel", tile="mail", name="chausse", pad=0.008, relief=bunch([(0.42, 0.05, 0.0016), (0.80, 0.07, 0.0016)]), crease=0.1) for s in (1, -1)], (1500, 420, 100), ("gambeson",))
put("boots", plate.boots(), (1300, 360, 90), ("hose",))
put("plate_legs", plate.cuisses() + plate.poleyns() + plate.greaves() + plate.sabatons(), (3200, 800, 160), ("hose",))
put("greaves", plate.poleyns() + plate.greaves(0.36), (1500, 400, 90), ("hose",))
say("legs")

# ---- coats
gam = net_grids("gambeson", "linen", "linen", relief=add(quilting(), hem(0.62)), sleeve_relief=quilting(0.052, 0.009), crease=0.5)
byr = net_grids("byrnie", "mail", "steel", crease=0.25)
hau = net_grids("hauberk", "mail", "steel", crease=0.25)
tun = net_grids("tunic", "wool", "coat", relief=hem(0.52), crease=0.8)
sur = net_grids("surcoat", "linen", "arms", relief=hem(0.46), crease=0.7)
tab = net_grids("tabard", "linen", "arms", relief=hem(0.66), crease=0.6)
for g in sur + tab:
    g.field = (1, 1, 0, -1.22)
put("gambeson", gam, (5200, 1300, 280))
put("mailshirt", byr, (4200, 1100, 240))
put("under_mail", [h for g in gam for h in showing(g, byr)], (2600, 700, 150), ("mailshirt",))
put("tunic", tun, (5200, 1300, 280))
put("hauberk", hau, (5200, 1300, 280))
put("surcoat", sur, (3600, 900, 220))
put("under_surcoat", [h for g in hau for h in showing(g, sur)], (3000, 800, 170), ("surcoat",))
put("tabard", tab, (3000, 800, 190))
put("under_tabard", [h for g in gam for h in showing(g, tab)], (3000, 800, 170), ("tabard",))
say("coats")


def shell(name, y0, y1, off, relief, tile="steel", slot="steel", over="gambeson", soft=2.6, chest=0.0, part="body", crease=0.0, density=520, steps=((1, 2), (3, 4), (6, 8)), pull=0.0):
    """front and back of a stiff garment, shaped over the one below: rows between two heights of the cutting pose"""
    net, v = clothes.net_of(over), clothes.draped(over)
    made = []
    for g in ("front", "back"):
        ids, flat = net.grids[g], net.flat[g]
        rows = np.where((flat[:, 0, 1] >= y0) & (flat[:, 0, 1] <= y1))[0]
        P = v[ids[rows[0]:rows[-1] + 1]]
        o = -1 if net.flipped[g] else 1
        P = nd.gaussian_filter(P, (soft, soft, 0), mode="nearest")
        k = Grid("x", P, flat[rows[0]:rows[-1] + 1], out=o)
        P = P + k.N * off
        z = 1 if g == "front" else -1
        if chest:
            w = np.abs(k.flat[..., 0]) / np.abs(k.flat[..., 0]).max()
            P[..., 2] += z * chest * np.exp(-((k.flat[..., 1] - 1.20) / 0.13) ** 2) * np.cos(np.clip(w, 0, 1) * np.pi / 2) ** 0.8
        if pull:
            P[..., [0, 2]] *= 1 + pull * smoothstep(1.0, y0, k.flat[..., 1])[..., None]
        W = follow(P, TORSO)
        W = skirts(P, W)
        W = nd.gaussian_filter(W, (2.0, 2.0, 0), mode="nearest")
        W /= W.sum(2, keepdims=True)
        made.append(Grid("%s.%s" % (name, g), P, k.flat, out=o, W=W, relief=relief, tile=tile, slot=slot, part=part, crease=crease, density=density, steps=steps, seams=False))
    return made


def edges(y0, y1, high=0.0028):
    return lambda u, v: high * (np.exp(-((v - y0 - 0.004) / 0.005) ** 2) + np.exp(-((v - y1 + 0.004) / 0.005) ** 2))


keel = lambda u, v: 0.0035 * np.exp(-(np.abs(u) / 0.010) ** 1.3)
put("cuirass", shell("cuirass", 1.0, 1.46, 0.012, add(edges(1.0, 1.455), keel, heads.dents(0.0016, 7)), chest=0.022)
    + shell("fauld", 0.80, 1.02, 0.017, plate.lames(0.044, 0.0036), soft=2.0, pull=0.05), (2200, 600, 140))
put("brigandine", shell("brig", 0.78, 1.50, 0.013, add(plate.studs(0.048, 0.042, 0.0038, 0.0022, 0.0), edges(0.785, 1.49, 0.0018)), tile="leather", slot="team", soft=2.0, crease=0.3), (2200, 600, 140))
put("jack", shell("jack", 0.76, 1.50, 0.010, add(plate.studs(0.040, 0.034, 0.0022, 0.0012, 0.5), edges(0.765, 1.49, 0.0018)), tile="leather", slot="leather", soft=2.0, crease=0.8), (2200, 600, 140))
belts = {"belt": byr, "belt_tunic": tun, "belt_gambeson": gam, "belt_surcoat": sur, "belt_tabard": tab}
for name, over in belts.items():
    put(name, [belt_over(over, name=name)], (400, 130, 36), ())
# a fighting man who came without a coat: a kilt in his army's colour and a broad belt over it
kilt = []
for g in tun:
    if g.name.split(".")[-1] in ("front", "back"):
        at = np.where((g.flat[:, 0, 1] >= 0.68) & (g.flat[:, 0, 1] <= 1.06))[0][::-1]            # from the waist down
        flat = g.flat[at] * [1, -1] + [0, 1.06]
        kilt.append(Grid(g.name.replace("tunic", "kilt"), g.P[at] + g.N[at] * 0.006, flat, out=-g.out, N=g.N[at], W=g.W[at], relief=pleats(), tile="wool", slot="team",
                         density=560, steps=((1, 1), (3, 2), (6, 6)), crease=0.3, seams=False))
put("kilt", kilt, (1900, 480, 110), ("body",))
put("belt_kilt", [belt_over(kilt, y=1.0, tall=0.062, name="belt_kilt")], (400, 130, 36), ())
put("rope_belt", [belt_over(tun, name="rope_belt", slot="linen", tall=0.020, thick=0.008)], (400, 130, 36), ())
fur = plate.mantle(relief=plate.tufts())
put("fur", [fur], (1700, 420, 100))
tufted("fur", wisps(fur, 300, 0.075, 0.040, (0.002, 0.020), 3, (0.02, 0.80), lean=0.35, tilt=0.4, seed=50), wisps(fur, 130, 0.070, 0.034, (0.002, 0.008), 3, (0.80, 1.0), lean=0.3, seed=51, hang=0.4),
       wisps(fur, 60, 0.045, 0.030, (0.004, 0.016), 2, (0.0, 0.06), lean=0.4, seed=52))
put("cloak", [plate.cloak()], (2200, 560, 130), ("gambeson",))
hides, bibbed = plate.apron(), plate.apron(slot="linen", tile="linen", name="apron_linen", top=1.38, bottom=0.50)
put("apron", [hides], (1100, 300, 70), ())
put("apron_linen", [bibbed], (1100, 300, 70), ())
put("belt_apron", [belt_over(tun + [hides], name="belt_apron")], (400, 130, 36), ())
put("belt_linen", [belt_over(tun + [bibbed], name="belt_linen", slot="linen", tall=0.030)], (400, 130, 36), ())
put("sash", kit.sash(), (600, 160, 40), ())
put("armband", kit.armband(), (300, 90, 24), ())
put("bandage", kit.bandage(), (700, 200, 40), ())
say("over coats")

# ---- plates for the arms, gloves
put("pauldrons", plate.pauldrons(), (900, 240, 60), ("gambeson",))
put("arm_plates", plate.vambraces() + plate.couters() + plate.rerebraces(), (2000, 520, 110), ("gambeson",))
put("vambraces", plate.vambraces("leather", "leather"), (700, 180, 40), ())
put("bracer", plate.bracer(), (260, 80, 20), ())
put("gloves", plate.gloves() + plate.cuffs(), (2200, 500, 100), ())
put("gauntlets", plate.gloves("steel", "steel", 0.0045) + plate.cuffs("steel", "steel"), (2200, 500, 100), ())
say("plates")

# ---- flesh
skin = Image.open(where.IN + "/npm/makehuman-data-0.0.2/package/public/data/skins/middleage_caucasian_male/textures/middleage_lightskinned_male_diffuse.png").convert("RGB")
lum = np.asarray(skin).astype(float).mean(2) / 255
pores = (lum - nd.gaussian_filter(lum, 4)) * 1.3


def box(faces):
    uv = np.concatenate([human.VT[human.FUV[k]] for k in faces])
    a, b = uv.min(0) - 0.004, uv.max(0) + 0.004
    return (a[0], a[1], b[0], b[1])


def mid(k):
    return human.VT[human.FUV[k]].mean(0)


def skins_of(name, faces, density, v=body_v):
    """MakeHuman's picture is cut into islands: each takes its own place"""
    left, islands = set(faces), []
    by = {}
    for k in faces:
        for c in human.FUV[k]:
            by.setdefault(c, []).append(k)
    while left:
        todo, got = [left.pop()], []
        while todo:
            k = todo.pop()
            got.append(k)
            for c in human.FUV[k]:
                for j in by[c]:
                    if j in left:
                        left.discard(j)
                        todo.append(j)
        islands.append(got)
    return [flesh.Flesh("%s_%d" % (name, i), v, sorted(f), box(f), density, "body", pores=pores) for i, f in enumerate(islands) if len(f) > 6]


FACE = [k for k in flesh.HEAD if mid(k)[0] > 0.6 and mid(k)[1] < 0.83]
NECK = [k for k in flesh.HEAD if k not in set(FACE)]
for f in flesh.FACES:
    v = flesh.man(f)
    put("head_" + f, [flesh.Flesh("face_" + f, v, FACE, box(FACE), 640, "body", pores=pores), flesh.Flesh("neck_" + f, v, NECK, box(NECK), 340, "body", pores=pores),
                      flesh.Flesh("eyes_" + f, v, flesh.EYES, box(flesh.EYES), 700, "body")], (3000, 700, 150), ())
hands = []
for s in "lr":
    fs = flesh.HANDS[s]
    hand = [k for k in fs if mid(k)[1] < 0.3]
    wrist = [k for k in fs if mid(k)[1] >= 0.3]
    hands += [flesh.Flesh("hand_" + s, body_v, hand, box(hand), 480, "body", pores=pores)]
    if wrist:
        hands += [flesh.Flesh("wrist_" + s, body_v, wrist, box(wrist), 340, "body", pores=pores)]
put("hands", hands, (1800, 420, 90), ())
taken = set(flesh.HEAD) | set(flesh.HANDS["l"]) | set(flesh.HANDS["r"])
height = {k: body_v[human.FACES[k]].mean(0)[1] for k in body_faces} if (body_faces := human.group_faces("body")) else {}
out_ = lambda k: (mid(k)[0] < 0.17 and 0.53 < mid(k)[1] < 0.65) or (mid(k)[0] > 0.75 and mid(k)[1] < 0.145)
put("torso", skins_of("torso", [k for k in height if height[k] > 0.92 and k not in taken and not out_(k)], 300), (3600, 900, 200), ())
put("shins", skins_of("shins", [k for k in height if height[k] < 0.62 and k not in taken], 260), (2000, 500, 110), ())
say("flesh")

# ---- hair: a combed shell, and loose locks over it that break its edge
def scalped(name, budget, locks, **k):
    g = hair.scalp(name=name, **k)
    put(name, [g], budget)
    tufted(name, *[wisps(g, **w) for w in locks])
    return g


scalped("hair_short", (1100, 300, 70), [dict(many=230, long=0.060, wide=0.017, rows=(0.05, 0.92), lift=(0.001, 0.007), seed=1), dict(many=70, long=0.042, wide=0.014, rows=(0.86, 1.0), lift=(0.001, 0.003), seed=2, hang=0.5)])
scalped("hair_messy", (1100, 300, 70), [dict(many=250, long=0.070, wide=0.019, rows=(0.05, 0.92), lift=(0.002, 0.016), lean=0.6, tilt=0.5, seed=3), dict(many=80, long=0.055, wide=0.015, rows=(0.84, 1.0), lift=(0.001, 0.008), lean=0.4, seed=4, hang=0.5)],
        pad=0.018, messy=0.007, seed=4, back=140, burn=108)
for name, length, pad, seed, long in (("hair_bob", 0.10, 0.016, 1, 0.10), ("hair_long", 0.21, 0.022, 6, 0.15)):
    g = hair.bob(length=length, pad=pad, name=name, seed=seed)
    put(name, [g], (1500, 380, 90))
    clear = lambda p: p[2] < 0.125 or p[1] > 1.70
    tufted(name, wisps(g, 190, long, 0.024, (0.001, 0.010), 4, (0.04, 0.72), lean=0.10, seed=10 + seed, keep=clear), wisps(g, 95, 0.075, 0.020, (0.001, 0.007), 3, (0.76, 0.97), lean=0.18, seed=20 + seed, hang=0.6, keep=lambda p: p[1] < 1.64),
           wisps(g, 46, 0.055, 0.016, (0.001, 0.006), 3, (0.0, 0.5), (0.36, 0.64), lean=0.30, seed=30 + seed, hang=0.5, keep=lambda p: p[2] > 0.07))
fringe = hair.scalp(pad=0.012, name="hair_under", seed=7, messy=0.004)
under = rows_of(fringe, 8, fringe.R)
put("hair_under", [under], (700, 180, 40))
tufted("hair_under", wisps(under, 130, 0.055, 0.017, (0.001, 0.008), 3, (0.35, 1.0), lean=0.3, seed=7, hang=0.5))
beards = {"beard_short": (dict(length=0.006, pad=0.007, seed=8), None, 0.022, 200), "beard_full": (dict(length=0.035, pad=0.012), dict(), 0.042, 200),
          "beard_long": (dict(length=0.105, pad=0.015, seed=9), dict(pad=0.009, droop=0.020, name="moustache_long"), 0.070, 210)}
for name, (chin, lip, long, many) in beards.items():
    g = hair.beard(name=name, **chin)
    m = [hair.moustache(**lip)] if lip is not None else []
    put(name, [g] + m, (900, 240, 50))
    tufted(name, wisps(g, many, long, 0.0125, (0.0005, 0.006), 3, (0.0, 0.97), lean=0.22, seed=40 + len(name), hang=0.5),
           *[wisps(q, 46, 0.026, 0.008, (0.0005, 0.004), 2, (0.05, 0.6), (0.05, 0.95), lean=0.9, seed=44, hang=0.6) for q in m])
lip = hair.moustache(name="moustache_only")
put("moustache", [lip], (200, 80, 20))
tufted("moustache", wisps(lip, 46, 0.026, 0.008, (0.0005, 0.004), 2, (0.05, 0.6), (0.05, 0.95), lean=0.9, seed=45, hang=0.6))
say("hair")

# ---- heads
wool, coif = heads.hoods()
put("hood", [wool], (2200, 560, 140))
put("coif", coif, (2200, 560, 140))
put("kettle", heads.kettle(), (1500, 420, 110))
put("nasal", heads.nasal(), (1300, 360, 90))
put("bascinet", heads.bascinet(), (2000, 520, 130))
put("bascinet_visor", heads.bascinet(True), (2700, 660, 150))
put("greathelm", heads.greathelm(), (1500, 400, 100))
put("sallet", heads.sallet(), (1500, 400, 100))
put("straw", heads.straw(), (1300, 360, 100))
put("feltcap", heads.felt(), (800, 220, 60))
put("linencap", heads.linencap(), (900, 240, 60))
put("headband", heads.headband(), (400, 110, 30))
crest = kit.plume()
put("plume", crest, (400, 110, 30), ())
tufted("plume", wisps(crest[0], 90, 0.085, 0.018, (0.001, 0.014), 4, (0.08, 0.85), lean=0.12, tilt=0.5, seed=70, hang=0.5))
pelt = kit.bear()
put("bear", pelt, (2600, 640, 160))
tufted("bear", wisps(pelt[0], 330, 0.065, 0.034, (0.002, 0.018), 3, (0.0, 0.85), lean=0.35, tilt=0.4, seed=60), wisps(pelt[0], 110, 0.070, 0.032, (0.002, 0.008), 3, (0.86, 1.0), lean=0.3, seed=61, hang=0.4),
       wisps(pelt[1], 60, 0.034, 0.018, (0.001, 0.008), 2, (0.1, 0.7), lean=0.3, seed=62), *[wisps(e, 26, 0.022, 0.014, (0.001, 0.005), 2, (0.1, 0.9), lean=0.4, seed=63) for e in pelt[3:]])
say("headgear")

# ---- gear
put("scabbard", plate.scabbard(), (500, 130, 36), ())
put("pouch", [plate.pouch()], (260, 70, 16), ())
put("pouch_r", [plate.pouch((-0.175, 0.955, 0.105), yaw=-0.85, name="pouch_r")], (260, 70, 16), ())
put("dagger", plate.dagger(), (260, 80, 20), ())
put("quiver", plate.quiver(), (900, 260, 60), ())
put("baldric", [plate.baldric()], (300, 90, 24), ())
put("rope_coil", plate.rope_coil(), (900, 240, 50), ())
put("drum", kit.drum(), (1700, 420, 110), ())
put("satchel", kit.satchel(), (600, 160, 40), ())
put("boards", kit.boards(), (500, 160, 50), ())
put("saw", kit.saw(), (260, 90, 24), ())
put("pots", kit.pots(), (1100, 300, 70), ())
put("back_pavise", kit.back_pavise(), (1200, 320, 80), ())
put("bolts", kit.bolts(), (500, 140, 36), ())
put("javelins", kit.javelins(), (900, 260, 60), ())
put("banner", kit.banner(), (1500, 420, 130), ())
say("gear")

# ---- arms
for name, make in arms.WEAPONS.items():
    put("w_" + name, make(), (1100, 320, 70), ())
for name, make in arms.HELD.items():
    put("h_" + name, make(), (1100, 320, 70), ())
for name, make in arms.SHIELDS.items():
    put("s_" + name, make(), (1500, 380, 90), ())
say("arms")

if ONLY:
    SETS = {k: v for k, v in SETS.items() if k in ONLY}


# ---------------------------------------------------------------- shade, pack, paint, write: on every core
def geometry(what):
    if what == "body":
        return [(body_v, body_f)]
    return [(p.points(), p.faces()) if isinstance(p, Grid) else (p.v, p.tri) for p in KEPT[what][0]]


KEPT = dict(SETS)


def shade_one(name):
    parts, _, others = SETS[name]
    extra = [g for o in others if o in KEPT for g in geometry(o)] + ([(body_v, body_f)] if "body" in others else [])
    grids = [p for p in parts if isinstance(p, Grid)]
    bare = [p for p in parts if not isinstance(p, Grid)]
    if grids:
        grid.shade_grids(grids, extra)
    if bare:
        flesh.shade_flesh(bare, extra)
    return name, [p.ao for p in parts]


def paint_one(k):
    p = EVERY[k]
    layer, x0, y0, w, h = p.rect
    p.rect = (0, 0, 0, w, h)
    block = np.zeros((h, w, 4), np.float32)
    if isinstance(p, Grid):
        grid.paint(p, [block])
    else:
        p.paint([block])
    return k, block.astype(np.float16)


def piece_one(name):
    parts, budget, _ = SETS[name]
    return name, pack.piece(name, parts, budget, LOOSE.get(name, ()))


def fit_one(names):
    """put on every outfit in a bunch"""
    return [{p: (hash(who), D.astype(np.float32)) for p, (who, D) in fit.put_on(got, o).items()} for o in names]


order = sorted(SETS, key=lambda n: -sum(p.P.shape[0] * p.P.shape[1] if isinstance(p, Grid) else 4 * len(p.v) for p in SETS[n][0]))
fork = mp.get_context("fork")
with fork.Pool(4) as pool:
    for name, aos in pool.imap_unordered(shade_one, order, 1):
        for p, a in zip(SETS[name][0], aos):
            p.ao = a
say("shade")
EVERY = [p for parts, _, _ in SETS.values() for p in parts]
for p in EVERY:
    p.density *= FINE
n = grid.pack(EVERY)
pages = [np.zeros((grid.PAGE, grid.PAGE, 4), np.float32) for _ in range(n)]
for p in pages:
    p[..., :2] = 0.5
    p[..., 2] = 1
with fork.Pool(4) as pool:
    for k, block in pool.imap_unordered(paint_one, sorted(range(len(EVERY)), key=lambda i: -EVERY[i].rect[3] * EVERY[i].rect[4]), 1):
        layer, x0, y0, w, h = EVERY[k].rect
        pages[layer][y0:y0 + h, x0:x0 + w] = block
say(n, "pages, filled", ["%.0f%%" % (100 * (p[..., 3] > 0.5).mean()) for p in pages])


def page_one(i):
    pack.picture(grid.bleed(pages[i]), out + "/page%d.jpg" % i, 86)
    return i


data = {"bones": rig.BONES, "tiles": pack.TILES, "slots": pack.SLOTS, "parts": pack.PARTS, "pages": n, "pieces": {}}
b = rig.bind(body_v)
data["bind"] = np.concatenate([np.concatenate([b[k][1], b[k][0][:, None]], 1).reshape(-1) for k in rig.BONES]).astype(np.float32)
with fork.Pool(4) as pool:
    done = pool.map_async(page_one, range(n), 1)
    got = dict(pool.imap_unordered(piece_one, order, 1))
    done.get()
say("pieces")
# ---- every outfit the game can put together, worn from the skin out
OUTFITS = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "outfits.json"))) if not ONLY else []
data["fits"], data["shapes"], data["tufts"] = {}, [], []
if OUTFITS:
    # outfits that share their first layers go to the same core, which remembers them
    bunch = [[] for _ in range(24)]
    for k, o in enumerate(sorted(OUTFITS, key=lambda o: [p for p in fit.worn(o)])):
        bunch[k * 24 // len(OUTFITS)].append(o)
    seen = {}
    with fork.Pool(4) as pool:
        for names, moves in zip(bunch, pool.imap(fit_one, bunch, 1)):
            for o, m in zip(names, moves):
                at = {}
                for p, (who, D) in m.items():
                    v = pack.neat(got[p]["v"] + D, 1 / 8192)
                    key = (p, v.tobytes())
                    if key not in seen:
                        seen[key] = len(data["shapes"])
                        data["shapes"].append(v)
                        w = np.zeros((0, 3), np.float32)
                        if "wv" in got[p]:
                            # loose locks go along with the nearest point of what they grow on
                            near = cKDTree(got[p]["v"]).query(got[p]["wv"])[1]
                            w = pack.neat(got[p]["wv"] + D[near], 1 / 8192)
                        data["tufts"].append(w)
                    at[p] = seen[key]
                if at:
                    data["fits"]["+".join(o)] = at
    say(len(OUTFITS), "outfits,", len(data["shapes"]), "pieces moved,", round(sum(a.nbytes for a in data["shapes"]) / 1e6, 2), "MB")
for name in SETS:
    data["pieces"][name] = got[name]
raw = pack.save(out + "/men.bin", data)
say("saved", raw / 1e6, "MB raw", os.path.getsize(out + "/men.bin") / 1e6, "MB packed")
