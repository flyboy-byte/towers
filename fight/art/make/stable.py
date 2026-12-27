"""Makes the horse and all it wears, and writes it out. usage: stable.py OUT [first page number]"""
import os
import sys
import time

import numpy as np
from scipy import ndimage as nd

import grid
import harness
import pack
import steed
import trappings as tr
from grid import Grid
from trappings import mirrored
from wisps import wisps

out = sys.argv[1]
FIRST = int(sys.argv[2]) if len(sys.argv) > 2 else 3
t0 = time.time()


def say(*a):
    print("%5.0f s" % (time.time() - t0), *a, flush=True)


SETS, LOOSE = {}, {}


def put(name, parts, budget, *locks):
    SETS[name] = (list(parts), budget)
    if locks:
        LOOSE[name] = list(locks)


vol, skin = steed.skin_of(density=float(os.environ.get("DOTS", "560")))
tr.VOL = vol
say("skin")
ears = [tr.ear(1), tr.ear(-1), tr.eye(1), tr.eye(-1)]
put("horse", skin + ears, (11500, 3400, 900))
put("under", [skin[0]] + [s.bared() for s in skin[1:]] + ears, (7500, 2300, 640))
m, f = tr.mane(), tr.forelock()
put("mane", [m], (2400, 560, 130),
    wisps(m, 210, 0.150, 0.030, (0.002, 0.012), 4, (0.05, 0.80), lean=0.12, seed=11, hang=0.4), wisps(m, 90, 0.090, 0.024, (0.002, 0.012), 3, (0.74, 0.97), lean=0.25, seed=12, hang=0.6),
    wisps(m, 60, 0.070, 0.020, (0.004, 0.016), 3, (0.0, 0.10), lean=0.5, tilt=0.6, seed=13))
put("forelock", [f], (300, 80, 30), wisps(f, 46, 0.100, 0.018, (0.001, 0.008), 4, (0.0, 0.75), lean=0.18, seed=14, hang=0.3))
t = tr.tail()
put("tail", [t], (1400, 420, 110), wisps(t, 190, 0.240, 0.034, (0.002, 0.016), 4, (0.08, 0.80), lean=0.07, seed=21, hang=0.6), wisps(t, 70, 0.200, 0.030, (0.002, 0.012), 4, (0.70, 0.97), lean=0.10, seed=22, hang=0.8))
fl = [tr.feather("toe", 31), tr.feather("foot", 32)]
put("feather", fl + [mirrored(g) for g in fl], (400, 120, 40), *[wisps(g, 26, 0.034, 0.012, (0.0005, 0.004), 3, (0.2, 0.95), (0.12, 0.88), lean=0.2, seed=33 + i, hang=0.6) for i, g in enumerate(fl + [mirrored(g) for g in fl])])
say("hair")
put("saddle", harness.saddle(), (3600, 1000, 260))
put("bridle", harness.bridle(), (1500, 420, 120))
breast, rear = harness.straps()
put("breast", breast, (420, 120, 36))
put("rear", rear, (560, 160, 50))
say("saddle and bridle")
put("narrow", harness.saddle_cloth(False), (1300, 380, 110))
put("wide", harness.saddle_cloth(True), (3000, 800, 200))
put("trapper", harness.trapper(), (7600, 2000, 460))
say("cloths")
put("chanfron", harness.chanfron(), (900, 260, 80))
put("barding", harness.crinet() + harness.peytral(), (2400, 640, 160))
say("armour")


# ---------------------------------------------------------------- shade, pack, paint, write
def shade_one(g):
    p, n = g.P.reshape(-1, 3), g.N.reshape(-1, 3)
    s = steed.sky(vol.d, vol.lo, vol.step, p.astype(np.float32), n.astype(np.float32), 0.35, 48, 0.0)
    return s.reshape(g.R, g.C)


EVERY = [p for parts, _ in SETS.values() for p in parts]
for p in EVERY:
    if isinstance(p, Grid) and p.twin is None:
        p.ao = shade_one(p)
# folds shade each other too
for name in ("wide", "trapper", "saddle", "barding"):
    own = [p for p in SETS[name][0]]
    was = {id(p): p.ao for p in own if p.twin is None}
    grid.shade_grids(own)
    for p in own:
        if p.twin is None:
            p.ao = np.minimum(p.ao * 1.1, 1) * (0.35 + 0.65 * was[id(p)])
n = grid.pack(EVERY)
assert all(p.rect[0] == 0 for p in EVERY if not isinstance(p, Grid)), "the hide has to lie on the first page"
pages = [np.zeros((grid.PAGE, grid.PAGE, 4), np.float32) for _ in range(n)]
for p in pages:
    p[..., :2], p[..., 2] = 0.5, 1
look = np.zeros((grid.PAGE, grid.PAGE, 4), np.float32)


def paint_one(k):
    p = EVERY[k]
    layer, x0, y0, w, h = p.rect
    if isinstance(p, Grid):
        p.rect = (0, 0, 0, w, h)
        block = np.zeros((h, w, 4), np.float32)
        grid.paint(p, [block])
        seen = None
        if getattr(p, "look", None):
            u, v = np.meshgrid(np.linspace(-1, 1, w), np.linspace(0, 1, h))
            seen = np.concatenate([np.clip(p.look(u, v), 0, 1), np.ones((h, w, 1))], 2)
        return k, block.astype(np.float16), None if seen is None else seen.astype(np.float16)
    a, b = p.bake(w, h)
    return k, a.astype(np.float16), b.astype(np.float16)


for i in range(len(EVERY)):
    if EVERY[i].twin is not None:
        continue
    r = EVERY[i].rect
    k, block, seen = paint_one(i)
    EVERY[i].rect = r
    layer, x0, y0, w, h = r
    pages[layer][y0:y0 + h, x0:x0 + w] = block
    if seen is not None and layer == 0:
        look[y0:y0 + h, x0:x0 + w] = seen
say(n, "pages, filled", ["%.0f%%" % (100 * (p[..., 3] > 0.5).mean()) for p in pages])
for i in range(n):
    pack.picture(grid.bleed(pages[i]), out + "/horse%d.jpg" % i, 86)
idx = nd.distance_transform_edt(look[..., 3] < 0.5, return_distances=False, return_indices=True)
look = look[idx[0], idx[1], :3].reshape(512, 4, 512, 4, 3).mean((1, 3))
pack.picture(look ** (1 / 2.2), out + "/coats.jpg", 92)
for p in EVERY:
    p.rect = (p.rect[0] + FIRST, *p.rect[1:])
data = {"bones": steed.BONES, "turns": pack.neat(steed.turns(), 1 / 8192), "pages": n, "pieces": {}}
for name, (parts, budget) in SETS.items():
    data["pieces"]["horse_" + name if name != "horse" else name] = pack.piece(name, parts, budget, LOOSE.get(name, ()))
raw = pack.save(out + "/horse.bin", data)
say("saved", raw / 1e6, "MB raw", os.path.getsize(out + "/horse.bin") / 1e6, "MB packed")
