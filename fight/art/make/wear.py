"""The wardrobe: every garment as game pieces, with its stitching, its joints and what shows from under what."""
import numpy as np
from mathutils import Vector
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import clothes
import forge
import limbs
import rig
import tailor
from grid import Grid, noise_at

B = rig.B
_BODY = None


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- joints
def body_points():
    global _BODY
    if _BODY is None:
        v, f = clothes.body()
        used = np.unique(np.array(f))
        _BODY = (v[used], rig.weights()[used])
    return _BODY


_SHOULDERS = []


def shoulders():
    if not _SHOULDERS:
        b = rig.bind(clothes.body()[0])
        _SHOULDERS.extend(b["upperarm_" + s][0] for s in "lr")
    return np.array(_SHOULDERS)


def follow(P, only=None, near=14, soft=0.006, ease=0.042):
    """weights from the nearest patch of body. Round the shoulder a wide patch: everything worn there gives way together
    and gently, layer over layer, when an arm moves"""
    v, w = body_points()
    shape = P.shape[:-1]
    if only is not None:
        cols = [B[n] for n in only]
        m = w[:, cols].sum(1) > 0.5
        v, w = v[m], w[m]
        keep = np.zeros(w.shape[1])
        keep[cols] = 1
        w = w * keep
    d, i = cKDTree(v).query(P.reshape(-1, 3), k=near)
    k = 1 / (d + soft) ** 2
    out = (w[i] * k[..., None]).sum(1)
    out /= out.sum(1, keepdims=True)
    joint = shoulders()
    p = P.reshape(-1, 3)
    far = np.linalg.norm(p[:, None] - joint[None], axis=2).min(1)
    close = np.where(far < 0.31)[0]
    if len(close):
        d, i = cKDTree(v).query(p[close], k=170)
        k = np.exp(-(d ** 2 - d[:, :1] ** 2) / (2 * ease ** 2))
        wide = (w[i] * k[..., None]).sum(1)
        wide /= wide.sum(1, keepdims=True)
        t = smoothstep(0.31, 0.18, far[close])[:, None]
        out[close] = out[close] * (1 - t) + wide * t
    return out.reshape(*shape, -1)


def stiff(P, joint):
    w = np.zeros(P.shape[:-1] + (len(rig.BONES),))
    w[..., B[joint]] = 1
    return w


def spread(W, links, rounds):
    a, b = links
    for _ in range(rounds):
        s = np.zeros_like(W)
        c = np.zeros(len(W))
        np.add.at(s, a, W[b])
        np.add.at(s, b, W[a])
        np.add.at(c, a, 1)
        np.add.at(c, b, 1)
        W = W * 0.5 + s / np.maximum(c, 1)[:, None] * 0.5
    return W / W.sum(1, keepdims=True)


def skirts(P, W, top=0.95, bottom=0.56, most=0.88, mid=0.10):
    """below the belt cloth goes with the thighs, shared softly across the middle"""
    down = (1 - smoothstep(bottom, top, P[..., 1])) * most
    left = smoothstep(-mid, mid, P[..., 0])
    s = np.zeros_like(W)
    s[..., B["thigh_l"]] = left * down
    s[..., B["thigh_r"]] = (1 - left) * down
    s[..., B["pelvis"]] = 1 - down
    k = (1 - smoothstep(top, top + 0.10, P[..., 1]))[..., None]
    return W * (1 - k) + s * k


TORSO = ["pelvis", "spine", "chest", "neck", "shoulder_r", "upperarm_r", "shoulder_l", "upperarm_l"]


def arm_joints(s):
    return ["chest", "shoulder_" + s, "upperarm_" + s, "forearm_" + s]


# ---------------------------------------------------------------- stitching and relief
def quilting(width=0.048, high=0.011):
    def h(u, v):
        k = u / width
        across = np.abs(np.sin(np.pi * k))
        n = np.floor(k)
        pucker = np.sin(v * 2 * np.pi / 0.019 + 3 * np.sin(k * 2.1 + n * 1.7)) * np.exp(-across / 0.25)
        lump = np.sin(v * 2 * np.pi / 0.13 + n * 2.4) * 0.5 + 0.5
        return high * (across ** 0.6 * (0.88 + 0.12 * lump) - 0.75) + 0.0010 * pucker
    return h


def hem(at, side=1, wide=0.018, high=0.0016):
    """a turned and stitched edge at v = at"""
    def h(u, v):
        d = (v - at) * side
        stitch = 0.0006 * np.sin(u * 2 * np.pi / 0.007) * np.exp(-((d - wide * 0.85) / 0.0015) ** 2)
        return high * (1 - smoothstep(wide * 0.8, wide, d)) - stitch * -1 - 0.0008 * np.exp(-((d - wide) / 0.002) ** 2)
    return h


def add(*fs):
    fs = [f for f in fs if f is not None]
    return lambda u, v: sum(f(u, v) for f in fs)


def bunch(places):
    """tight folds round a limb: [(where along it, how far they reach, how deep)]"""
    def h(u, v):
        out = np.zeros_like(u)
        for k, (at, reach, deep) in enumerate(places):
            e = np.exp(-((v - at) / reach) ** 2)
            ph = noise_at(u + 0.31 * k, v * 0.4, 0.5, 4, 311 + k, 3) * 16
            w = np.sin(v * 2 * np.pi / 0.032 + ph)
            out += deep * e * (np.abs(w) ** 0.7 * np.sign(w))
        return out
    return h


def pleats(width=0.050, high=0.012):
    """cloth laid in folds that all lie the same way"""
    def h(u, v):
        k = u / width + 0.05 * np.sin(v * 9 + np.floor(u / width) * 1.9)
        s = k - np.floor(k)
        return high * np.minimum(s, (1 - s) * 7) * (0.35 + 0.65 * smoothstep(0.02, 0.16, v))
    return h


def wraps(width=0.055, girth=0.33, high=0.0035):
    """a strip of wool wound up the shin"""
    def h(u, v):
        k = (v + u / girth * width * 0.96 + 0.006 * (noise_at(u, v, 0.6, 5, 321) - 0.5)) / width
        s = k - np.floor(k)
        return high * (0.35 + 0.65 * smoothstep(0.0, 0.09, s)) * (1 - 0.6 * s) + 0.0006 * np.sin(s * 40)
    return h


# ---------------------------------------------------------------- nets to grids
_net = {}


def net_grids(name, tile, slot, part="body", relief=None, sleeve_relief=None, crease=0.6, density=700, skirt=True, tone=0.5, prefix=None, puff=0.0):
    """a draped garment as grids whose edges agree with each other"""
    net = clothes.net_of(name)
    v = clothes.draped(name)
    links = tailor.links_of(net.quads)
    if name not in _net:
        n = clothes.normals(v, net.quads)
        W = np.zeros((len(v), len(rig.BONES)))
        for g in ("front", "back"):
            ids = net.grids[g]
            W[ids] = follow(v[ids], TORSO)
        for g, s in (("sleeve_l", "l"), ("sleeve_r", "r")):
            if g in net.grids:
                ids = net.grids[g][1:]
                W[ids] = follow(v[ids], arm_joints(s))
        if skirt:
            for g in ("front", "back"):
                ids = net.grids[g]
                W[ids] = skirts(v[ids], W[ids])
        _net[name] = (n, spread(W, links, 5))
    n, W = _net[name]
    out = []
    for g, ids in net.grids.items():
        r = sleeve_relief if g.startswith("sleeve") else relief
        out.append(Grid((prefix or name) + "." + g, v[ids], net.flat[g], out=-1 if net.flipped[g] else 1, N=n[ids], W=W[ids], relief=r, tile=tile, slot=slot,
                        part=part, density=density, crease=crease, tone=tone))
    return out


def unrolled(P, rounds=260):
    """a flaring sheet laid flat without stretching it, cut where its first and last columns meet"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.linalg import splu
    R, C = P.shape[:2]
    k = np.arange(R * C).reshape(R, C)
    pairs = [(k[:, :-1], k[:, 1:]), (k[:-1], k[1:]), (k[:-1, :-1], k[1:, 1:]), (k[:-1, 1:], k[1:, :-1])]
    i, j = (np.concatenate([p[n].ravel() for p in pairs]) for n in (0, 1))
    X = P.reshape(-1, 3)
    ln = np.maximum(np.linalg.norm(X[i] - X[j], axis=1), 1e-4)
    # it begins as a fan as wide as the sheet grows
    girth = np.linalg.norm(np.diff(P, axis=1), axis=2).sum(1)
    down = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))]
    angle = np.clip((girth[-1] - girth[0]) / down[-1], 0.4, 5.6)
    t = (np.arange(C) / (C - 1) - 0.5) * angle
    r = girth[0] / angle + down
    q = np.stack([r[:, None] * np.sin(t), r[:, None] * np.cos(t)], 2).reshape(-1, 2)
    w = 1 / ln ** 2
    n = R * C
    L = coo_matrix((np.r_[-w, -w, w, w], (np.r_[i, j, i, j], np.r_[j, i, i, j])), shape=(n, n)).tocsc()
    L = L + coo_matrix(([w.max()], ([0], [0])), shape=(n, n)).tocsc()
    go = splu(L)
    for _ in range(rounds):
        d = q[i] - q[j]
        d *= (ln / np.maximum(np.linalg.norm(d, axis=1), 1e-9) * w)[:, None]
        b = np.zeros((n, 2))
        np.add.at(b, i, d)
        np.add.at(b, j, -d)
        b[0] += w.max() * q[0]
        q = go.solve(b)
    off = np.abs(np.linalg.norm(q[i] - q[j], axis=1) / ln - 1)
    print("laid flat: stretched %.2f at most, %.3f on the whole" % (off.max(), off.mean()))
    return q.reshape(R, C, 2)


def rows_of(g, a, b):
    """the rows a..b of a grid as a grid of its own"""
    h = Grid(g.name + "[%d:%d]" % (a, b), g.P[a:b], g.flat[a:b], out=g.out, N=g.N[a:b], W=g.W[a:b], relief=g.relief, tile=g.tile, slot=g.slot, part=g.part,
             density=g.density, steps=g.steps, crease=g.crease, seams=g.seams, tone=g.tone, sway=g.sway[a:b], geo=g.geo)
    h.dark, h.field, h.turn, h.lift = g.dark, g.field, g.turn, g.lift
    return h


def showing(g, covers, reach=0.05, margin=3, tuck=0.010):
    """only the rows of an under layer that stick out of what is worn over it, tucked well in where it is covered"""
    trees = [tailor.tree(c.points(), c.faces()) for c in covers]
    seen = np.zeros(g.R, bool)
    under = np.zeros((g.R, g.C))
    for r in range(g.R):
        for c in range(g.C):
            n = g.N[r, c]
            p = g.P[r, c] - n * 0.012
            hidden = 0
            tilt = [n, n + np.array([0, 0.35, 0]), n + np.array([0, -0.35, 0])]
            for d in tilt:
                d = d / np.linalg.norm(d)
                if any(t.ray_cast(Vector(p), Vector(d), reach)[0] is not None for t in trees):
                    hidden += 1
            under[r, c] = hidden / len(tilt)
            if hidden < len(tilt):
                seen[r] = True
    # well inside the edge of the cover it sinks; at the edge it stays where it lay
    deep = nd.uniform_filter(nd.minimum_filter((under > 0.99).astype(float), (3, 1), mode="nearest"), (5, 1), mode="nearest")
    g = rows_of(g, 0, g.R)
    g.P = g.P - g.N * (deep * tuck)[..., None]
    seen = nd.binary_dilation(seen, iterations=margin)
    seen = nd.binary_closing(np.pad(seen, 3), iterations=2)[3:-3] | seen
    lab, n = nd.label(seen)
    out = []
    for k in range(1, n + 1):
        i = np.where(lab == k)[0]
        if len(i) >= 3:
            out.append(rows_of(g, i[0], i[-1] + 1))
    return out


# ---------------------------------------------------------------- limbs
def hose(side, slot="hose", tile="wool", relief=None, top=0.90, tone=0.5, name="hose", pad=0.004, tree=None, soft=(1.2, 1.0), crease=0.35, cols=32, rows=52):
    s = "l" if side > 0 else "r"
    P, _ = limbs.leg(side, top=top, pad=pad, tree=tree, soft=soft, cols=cols, rows=rows)
    W = follow(P, ["pelvis", "thigh_" + s, "shin_" + s, "foot_" + s])
    if relief is None:
        relief = bunch([(0.42, 0.05, 0.0022), (0.80, 0.07, 0.0026), (0.05, 0.08, 0.0016)])
    return Grid("%s_%s" % (name, s), P, out=1, W=W, relief=relief, tile=tile, slot=slot, crease=crease, density=560, steps=((2, 2), (4, 4), (10, 6)), tone=tone)


def shoe(side, slot="shoe", shaft=0.13, tone=0.5):
    s = "l" if side > 0 else "r"
    P = limbs.foot(side, shaft=shaft, pad=0.007)
    W = follow(P, ["shin_" + s, "foot_" + s])

    def h(u, v):
        fold = 0.0016 * np.exp(-((v - shaft) / 0.03) ** 2) * np.sin(v * 2 * np.pi / 0.014 + 5 * noise_at(u, v, 0.3, 4, 331))
        top = 0.0016 * (1 - smoothstep(0.010, 0.013, v))
        welt = -0.0012 * np.exp(-((np.abs(u) - 0.095) / 0.003) ** 2) * smoothstep(shaft + 0.04, shaft + 0.07, v)
        return fold + top + welt
    return Grid("shoe_" + s, P, out=1, W=W, relief=h, tile="leather", slot=slot, crease=0.5, density=620, steps=((1, 2), (2, 4), (5, 8)), tone=tone, seams=True)


def belt_over(covers, y=1.03, tall=0.040, thick=0.0035, name="belt", slot="leather", cols=56, dip=0.0, joint=("spine", "pelvis")):
    """a strap round whatever is already worn"""
    trees = [tailor.tree(c.points(), c.faces()) for c in covers]
    rows = np.array([-0.5, -0.5, -0.36, 0.0, 0.36, 0.5, 0.5])
    out = np.array([-0.002, thick * 0.6, thick, thick, thick, thick * 0.6, -0.002])
    a = np.linspace(0, 2 * np.pi, cols + 1)
    rad = np.zeros((len(rows), cols + 1))
    dirs = np.stack([-np.sin(a), np.zeros_like(a), -np.cos(a)], 1)
    P = np.zeros((len(rows), cols + 1, 3))
    for r, k in enumerate(rows):
        for c in range(cols + 1):
            yy = y + k * tall + dip * np.cos(a[c] * 1.0 + 2.2)
            best = 0.0
            for t in trees:
                hit = t.ray_cast(Vector(dirs[c] * 0.30 + [0, yy, 0.0]), Vector(-dirs[c]), 0.30)
                if hit[0] is not None:
                    best = max(best, 0.30 - hit[3])
            rad[r, c] = best
            P[r, c] = [0, yy, 0]
    core = rad[:, :-1].max(0)
    core = np.maximum(core * 0.4, nd.gaussian_filter1d(nd.maximum_filter1d(core, 3, mode="wrap"), 1.6, mode="wrap"))
    core = np.concatenate([core, core[:1]])
    P = P + dirs[None] * (core[None, :, None] + out[:, None, None])
    W = np.zeros(P.shape[:2] + (len(rig.BONES),))
    W[..., B[joint[0]]] = 0.6
    W[..., B[joint[1]]] = 0.4

    def h(u, v):
        d = np.minimum(np.abs(v - v.min()), np.abs(v.max() - v))
        return -0.0005 * np.exp(-((d - 0.012) / 0.0012) ** 2)
    g = Grid(name, P, out=limbs.outward(P), W=W, relief=h, tile="leather", slot=slot, density=700, steps=((1, 2), (2, 4), (3, 8)), seams=False, crease=0.15)
    return g


# ---------------------------------------------------------------- heads
def clear_skull(P, pad=0.005):
    t = limbs.body_tree()
    P = P.copy()
    R, C = P.shape[:2]
    for _ in range(3):
        for r in range(R):
            for c in range(C):
                at, n, _, _ = t.find_nearest(Vector(P[r, c]), 0.06)
                if at is not None:
                    off = (Vector(P[r, c]) - at).dot(n)
                    if off < pad:
                        P[r, c] += np.array(n) * (pad - off)
    return P


def plump(P, least=0.074):
    """cloth that fell into a pocket behind the crown is drawn out again, level with what lies round it"""
    Q = P[:, :-1] - forge.SKULL
    r = np.linalg.norm(Q, axis=2)
    way = Q / r[..., None]
    sunk = nd.binary_dilation(r < least, np.ones((3, 3))) & (r < 0.104)
    sunk[0] = False
    r[sunk], way[sunk] = 0.1, 0.0
    for _ in range(600):
        for f in (r, way):
            level = (np.roll(f, 1, 1) + np.roll(f, -1, 1) + np.concatenate([f[1:], f[-1:]]) + np.concatenate([f[:1], f[:-1]])) / 4
            f[sunk] = level[sunk]
    way /= np.linalg.norm(way, axis=2, keepdims=True)
    P = P.copy()
    P[:, :-1][sunk] = (forge.SKULL + way * r[..., None])[sunk]
    P[:, -1] = P[:, 0]
    return P


def hood(name="hood", tile="wool", slot="hood", part="hood", relief=None, crease=0.6, **kw):
    P = clear_skull(plump(forge.hang_cowl(name, **kw)))
    P = np.concatenate([calm_grid(P[:, :-1]), P[:, :1]], 1)
    P[:, -1] = P[:, 0]
    W = follow(P, ["chest", "neck", "head", "shoulder_l", "shoulder_r", "upperarm_l", "upperarm_r"])
    girth = np.linalg.norm(np.diff(P, axis=1), axis=2).sum(1)
    neck = len(P) // 3 + int(np.argmin(girth[len(P) // 3:-6]))
    g = Grid(name, P, out=limbs.outward(P), W=W, relief=relief, tile=tile, slot=slot, part=part, crease=crease, density=700, steps=((1, 2), (3, 4), (6, 8)))
    g.neck = neck
    return g


def helmet(P, name, relief=None, tile="steel", slot="steel", part="helmet", density=900, steps=((1, 2), (3, 4), (8, 6)), seams=False, out=None, tone=0.5):
    W = stiff(P, "head")
    return Grid(name, P, out=out or limbs.outward(P), W=W, relief=relief, tile=tile, slot=slot, part=part, density=density, steps=steps, seams=seams, tone=tone)


def rivets(us, v, r=0.0045, high=0.0022):
    def h(u, w):
        out = np.zeros_like(u)
        for x in us:
            d2 = (u - x) ** 2 + (w - v) ** 2
            out = np.maximum(out, high * np.sqrt(np.clip(1 - d2 / (r * r), 0, 1)))
        return out
    return h


def calm_grid(P, rounds=3):
    for k in range(rounds * 2):
        s = (np.roll(P, 1, 1) + np.roll(P, -1, 1)) / 2
        t = P.copy()
        t[1:-1] = (P[2:] + P[:-2]) / 2
        m = (s + t) / 2
        m[0] = P[0]
        P = P + (m - P) * (0.5 if k % 2 == 0 else -0.33)
    return P
