"""Every garment that hangs: how it is cut, what it hangs over and how heavy it is. Results are kept, so a
second run costs nothing. usage: clothes.py NAME [NAME ...]"""
import os
import sys

import numpy as np

import human
import rig
import show
import tailor
import where

KEEP = where.KEEP + "/drape_"

BODY = dict(muscle=0.6, weight=0.5, age=0.6, height=0.55, proportion=0.55)


def body():
    v = rig.man(**BODY)
    f = [human.FACES[k] for k in human.group_faces("body")]
    return v, f


def fatter(v, f, by):
    """the body with this much padding on, creases filled"""
    v = np.array(v)
    n = normals(v, f)
    a, b = tailor.links_of(f)
    d = np.full(len(v), by)
    out = v + n * d[:, None]
    for _ in range(6):
        s = np.zeros_like(out)
        c = np.zeros(len(out))
        np.add.at(s, a, out[b])
        np.add.at(s, b, out[a])
        np.add.at(c, a, 1)
        np.add.at(c, b, 1)
        used = c > 0
        out[used] = out[used] * 0.5 + (s[used] / c[used, None]) * 0.5
    return out


def normals(v, f):
    n = np.zeros_like(v)
    q = np.array([list(x) if len(x) == 4 else [x[0], x[1], x[2], x[2]] for x in f])
    fn = np.cross(v[q[:, 2]] - v[q[:, 0]], v[q[:, 3]] - v[q[:, 1]])
    for k in range(4):
        np.add.at(n, q[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


# cut: tailor.coat's measurements; hang: tailor.drape's; over: garments already on, or padding in metres
WARDROBE = {
    "tunic": dict(cut=dict(hem=0.52, dx=0.0125), hang=dict(belt=(1.03, 0.02, 0.22), frames=90)),
    "gambeson": dict(cut=dict(hem=0.62, girth_chest=1.18, girth_waist=1.12, girth_hem=1.42, sleeve=0.50, cuff=0.27, neck=(0.08, 1.555), scoop=0.03, scoop_back=0.0, dx=0.0125),
                     hang=dict(belt=(1.03, 0.02, 0.12), mass=0.6, bend=25, stretch=40, shear=20, frames=60), pad=0.006),
    "hauberk": dict(cut=dict(hem=0.50, girth_chest=1.24, girth_waist=1.2, girth_hem=1.55, sleeve=0.50, cuff=0.30, scoop=0.03, scoop_back=0.0, split=0.25, dx=0.0125),
                    hang=dict(belt=(1.03, 0.02, 0.2), mass=1.4, bend=0.05, stretch=60, shear=2, frames=80, friction=20), pad=0.012),
    "byrnie": dict(cut=dict(hem=0.70, girth_chest=1.28, girth_waist=1.24, girth_hem=1.42, sleeve=0.24, cuff=0.44, scoop=0.03, scoop_back=0.0, dx=0.0125),
                   hang=dict(belt=(1.03, 0.02, 0.16), mass=1.4, bend=0.05, stretch=60, shear=2, frames=80, friction=20), over="gambeson"),
    "surcoat": dict(cut=dict(hem=0.46, armpit=1.20, tip=(0.20, 1.50), girth_chest=1.30, girth_waist=1.28, girth_hem=2.1, sleeve=0.0, split=0.36, scoop=0.05, dx=0.0125),
                    hang=dict(belt=(1.03, 0.02, 0.24), mass=0.3, bend=0.8, friction=3, frames=80), over="hauberk", ease=0.012, solid=0.022),
    "tabard": dict(cut=dict(hem=0.66, armpit=1.18, tip=(0.21, 1.50), girth_chest=1.32, girth_waist=1.30, girth_hem=1.62, sleeve=0.0, scoop=0.05, dx=0.0125),
                   hang=dict(belt=(1.03, 0.02, 0.2), mass=0.35, bend=1.0, friction=2, frames=80), over="gambeson", ease=0.02),
}


def solid(v, f, low=0.40, high=1.24, rows=60, cols=64, off=0.004):
    """a closed barrel round a hanging garment, so the next one over it has something solid to fall on"""
    from mathutils import Vector
    t = tailor.tree(v, f)
    P = np.zeros((rows, cols, 3))
    for r, y in enumerate(np.linspace(low, high, rows)):
        for c in range(cols):
            a = 2 * np.pi * c / cols
            d = np.array([np.sin(a), 0, np.cos(a)])
            hit = t.ray_cast(Vector(d * 0.8 + [0, y, 0.0]), Vector(-d), 0.8)
            P[r, c] = np.array(hit[0]) if hit[0] is not None else np.nan
    from scipy import ndimage as nd
    rad = np.linalg.norm(P[..., [0, 2]], axis=2)
    for r in range(rows - 1, -1, -1):
        bad = np.isnan(rad[r])
        if bad.any():
            rad[r][bad] = rad[r + 1][bad] if r + 1 < rows else 0.15
    rad = nd.maximum_filter(rad, (3, 3), mode=("nearest", "wrap"))
    rad = nd.gaussian_filter(rad, (1.5, 1.5), mode=("nearest", "wrap")) + off
    a = 2 * np.pi * np.arange(cols) / cols
    ys = np.linspace(low, high, rows)
    P = np.stack([rad * np.sin(a), np.repeat(ys[:, None], cols, 1), rad * np.cos(a)], 2).reshape(-1, 3)
    k = np.arange(rows * cols).reshape(rows, cols)
    q = np.stack([k[:-1], np.roll(k, -1, 1)[:-1], np.roll(k, -1, 1)[1:], k[1:]], 2).reshape(-1, 4).tolist()
    P = np.concatenate([P, [[0, low, 0], [0, high, 0]]])
    n = rows * cols
    q += [[n, k[0, (c + 1) % cols], k[0, c]] for c in range(cols)] + [[n + 1, k[-1, c], k[-1, (c + 1) % cols]] for c in range(cols)]
    return P, q


def net_of(name):
    return tailor.coat(**WARDROBE[name]["cut"])


def calm(v, links, rounds=4):
    """irons out the zigzag that a cloth solver leaves at the size of its own squares, keeping the folds"""
    a, b = links
    for k in range(rounds * 2):
        s = np.zeros_like(v)
        c = np.zeros(len(v))
        np.add.at(s, a, v[b])
        np.add.at(s, b, v[a])
        np.add.at(c, a, 1)
        np.add.at(c, b, 1)
        v = v + (s / c[:, None] - v) * (0.5 if k % 2 == 0 else -0.33)
    return v


def draped(name):
    path = KEEP + name + ".npy"
    if os.path.exists(path):
        return calm(np.load(path), tailor.links_of(net_of(name).quads))
    w = WARDROBE[name]
    v, f = body()
    hit = [(v, f)]
    if "pad" in w:
        hit = [(fatter(v, f, w["pad"]), f)]
    if "over" in w:
        inner = net_of(w["over"])
        hit = [(v, f), (draped(w["over"]), inner.quads)]
        if "solid" in w:
            hit = [(fatter(v, f, w["solid"]), f), solid(draped(w["over"]), inner.quads)]
    net = net_of(name)
    show.clear()
    links = tailor.links_of(net.quads)
    for bv, bf in hit:
        net.v = tailor.clear_of(net.v, tailor.tree(bv, bf), w.get("ease", 0.010), links=links, reach=0.12)
    out = tailor.drape(net, hit, **w["hang"])
    np.save(path, out)
    return calm(out, links)


if __name__ == "__main__":
    for name in sys.argv[1:]:
        draped(name)
        print(name, "ready", flush=True)
