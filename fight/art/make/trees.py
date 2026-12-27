"""Trees, grown. A crown is a cloud of points where there is light; branches creep towards them, take them, and fork,
which is how real crowns fill (Runions and others, 2007). Every limb is as thick as what it feeds. Then twigs from
sprays.py are hung on the thin ends. usage: trees.py PAGES OUT.bin [name ...]"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.optimize import brentq
from scipy.spatial import cKDTree

import pack

PAGES = ["oak", "maple", "beech", "thorn", "hazel", "pine", "fir"]       # leaf pages; the boughs of each follow
BARKS = ["oak", "ridged", "grey", "pine"]


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# ---------------------------------------------------------------- where the light is
def clumps(r, count, inside, size, each, skin=0.55):
    """count tufts of points. inside: a list of balls (x, y, z, rx, ry, rz). skin: how much of the crown is hollow"""
    out = []
    share = np.array([b[3] * b[4] * b[5] for b in inside]) ** 0.66
    share = share / share.sum()
    for _ in range(count):
        b = inside[r.choice(len(inside), p=share)]
        d = unit(r.normal(size=3))
        if d[1] < -0.35:
            d[1] *= -0.6
            d = unit(d)
        at = np.array(b[:3]) + d * np.array(b[3:]) * (skin + (1 - skin) * r.random() ** 0.5)
        s = size * r.uniform(0.7, 1.25)
        p = r.normal(size=(each, 3)) * np.array([s, s * 0.62, s]) * 0.55 + at
        out.append(p)
    return np.concatenate(out)


def grow(r, start, parent, cloud, step, see, take, pull=(0, 0.1, 0), wander=0.12, most=4000):
    """creep from the nodes in start towards the cloud"""
    pos = [np.array(p, float) for p in start]
    par = list(parent)
    kids = np.zeros(most + 64, int)
    for p in par:
        if p >= 0:
            kids[p] += 1
    pull = np.array(pull, float)
    for _ in range(140):
        if len(cloud) == 0 or len(pos) > most:
            break
        at = np.array(pos)
        d, i = cKDTree(at).query(cloud, distance_upper_bound=see)
        ok = np.isfinite(d)
        if not ok.any():
            see *= 1.5
            if see > 9:
                break
            continue
        way = np.zeros_like(at)
        np.add.at(way, i[ok], unit(cloud[ok] - at[i[ok]]))
        who = np.unique(i[ok])
        new = 0
        near = cKDTree(at)
        for k in who:
            if kids[k] >= 3:
                continue
            w = way[k] / max(np.linalg.norm(way[k]), 1e-6) + pull + r.normal(0, wander, 3)
            if par[k] >= 0:
                w += 0.55 * unit(at[k] - at[par[k]])          # wood does not turn sharply
            q = at[k] + unit(w) * step
            if near.query(q)[0] < step * 0.45:
                continue
            kids[k] += 1
            pos.append(q)
            par.append(int(k))
            new += 1
        cloud = cloud[cKDTree(np.array(pos)).query(cloud)[0] > take]
        if new == 0:
            see *= 1.25
            if see > 9:
                break
    return np.array(pos), np.array(par)


def thickness(par, foot, tip=0.0055):
    """each limb carries what all its children carry"""
    n = len(par)
    kids = np.bincount(par[par >= 0], minlength=n)

    def radii(e):
        a = np.where(kids == 0, tip ** e, 0.0)
        for i in range(n - 1, 0, -1):
            a[par[i]] += a[i]
        return a ** (1 / e)
    e = brentq(lambda e: radii(e)[0] - foot, 1.05, 6.0) if radii(6.0)[0] < foot < radii(1.05)[0] else 2.2
    return radii(e), kids


def chains(par, rad):
    """limbs: from a fork the thickest child carries on, the others begin limbs of their own"""
    n = len(par)
    kids = [[] for _ in range(n)]
    for i in range(1, n):
        if par[i] >= 0:
            kids[par[i]].append(i)
    out = []
    todo = [i for i in range(n) if par[i] < 0]
    todo = [(None, i) for i in todo]
    while todo:
        root, i = todo.pop()
        line = [i] if root is None else [root, i]
        while kids[i]:
            k = sorted(kids[i], key=lambda x: -rad[x])
            for x in k[1:]:
                todo.append((i, x))
            i = k[0]
            line.append(i)
        out.append(line)
    return out


def calm(pos, par, times=2):
    """take the jitter out of limbs"""
    n = len(par)
    for _ in range(times):
        s = np.zeros_like(pos)
        c = np.zeros(n)
        has = par >= 0
        np.add.at(s, par[has], pos[has])
        np.add.at(c, par[has], 1)
        mid = (pos[np.maximum(par, 0)] + s / np.maximum(c, 1)[:, None]) / 2
        free = has & (c > 0)
        pos = np.where(free[:, None], pos * 0.5 + mid * 0.5, pos)
    return pos


# ---------------------------------------------------------------- wood
class Wood:
    def __init__(self):
        self.v, self.n, self.t, self.uv, self.col, self.tri = [], [], [], [], [], []
        self.count = 0

    def tube(self, pts, rad, sides, tile=0.55, flare=None, r=None, tint=None, cap=True):
        """a limb along pts. flare: how far the foot spreads. tint: a number per point, for the shader"""
        pts, rad = np.asarray(pts, float), np.asarray(rad, float)
        n = len(pts)
        d = unit(np.gradient(pts, axis=0))
        # a frame that does not twist
        a = np.cross(d[0], [0.0, 0.0, 1.0]) if abs(d[0][2]) < 0.9 else np.cross(d[0], [1.0, 0.0, 0.0])
        side = [unit(a)]
        for i in range(1, n):
            s = side[-1] - d[i] * (side[-1] @ d[i])
            side.append(unit(s))
        side = np.array(side)
        up = np.cross(d, side)
        ang = np.linspace(0, 2 * np.pi, sides + 1)
        around = max(1, int(round(2 * np.pi * np.median(rad[:max(1, n // 2)]) / tile)))
        step = np.r_[0, np.linalg.norm(np.diff(pts, axis=0), axis=1)]
        along = np.cumsum(step / (2.0 * np.maximum(2 * np.pi * rad / around, 0.05)))
        lobes = np.ones((n, sides + 1))
        if flare:
            k, ph = r.integers(4, 7), r.uniform(0, 6.28)
            high = np.maximum(pts[:, 1] - pts[0, 1] - 0.35, 0)
            spread = np.exp(-high / (rad[0] * 1.3))
            lobes = 1 + flare * spread[:, None] * (0.45 + 0.55 * np.abs(np.cos((ang * k + ph) / 2)) ** 1.6)
            lobes += 0.05 * np.sin(ang * 3 + ph)[None] + 0.04 * np.sin(ang * 5 - ph)[None]
            lobes[:, -1] = lobes[:, 0]
        ring = np.cos(ang)[None, :, None] * side[:, None] + np.sin(ang)[None, :, None] * up[:, None]
        v = pts[:, None] + ring * (rad[:, None] * lobes)[..., None]
        slope = np.gradient(rad) / np.maximum(np.gradient(np.cumsum(step)), 1e-4)
        nrm = unit(ring - d[:, None] * slope[:, None, None])
        tan = -np.sin(ang)[None, :, None] * side[:, None] + np.cos(ang)[None, :, None] * up[:, None]
        uv = np.stack(np.broadcast_arrays(ang[None] / (2 * np.pi) * around, along[:, None]), -1)
        c = sides + 1
        i, j = np.meshgrid(np.arange(n - 1), np.arange(sides), indexing="ij")
        q = (i * c + j).ravel()
        tri = np.concatenate([np.stack([q, q + 1, q + c], 1), np.stack([q + 1, q + c + 1, q + c], 1)])
        self.v.append(v.reshape(-1, 3))
        self.n.append(nrm.reshape(-1, 3))
        self.t.append(np.concatenate([np.broadcast_to(tan, v.shape).reshape(-1, 3), np.ones((n * c, 1))], 1))
        self.uv.append(uv.reshape(-1, 2))
        self.col.append(np.repeat(np.zeros(n) if tint is None else tint, c))
        self.tri.append(tri + self.count)
        self.count += n * c

    def done(self):
        return {"v": np.concatenate(self.v), "n": np.concatenate(self.n), "t": np.concatenate(self.t), "uv": np.concatenate(self.uv), "tint": np.concatenate(self.col), "tri": np.concatenate(self.tri)}


def sides_for(rad):
    return 16 if rad > 0.26 else 11 if rad > 0.12 else 7 if rad > 0.05 else 5 if rad > 0.022 else 4


def limbs(pos, par, rad, least, thrift=1, flare=0.0, r=None, tile=0.55, tint=None, sink=0.5):
    w = Wood()
    for line in chains(par, rad):
        line = [i for k, i in enumerate(line) if k < 2 or rad[i] >= least]
        if len(line) < 2 or rad[line[1]] < least:
            continue
        p, a = pos[line].copy(), rad[line].copy()
        root = par[line[0]] < 0
        if not root:
            a[0] = min(a[0], a[1] * 1.25)
        a = nd.gaussian_filter1d(a, 0.8, mode="nearest")
        # points where nothing happens are left out
        keep = [0]
        for k in range(1, len(line) - 1):
            x, y, z = p[keep[-1]], p[k], p[k + 1]
            bend = 1 - unit(y - x) @ unit(z - y)
            far = np.linalg.norm(y - x)
            if bend * far > 0.0022 * thrift or far > (3.0 + 8 * a[k]) * 0.35 * thrift:
                keep.append(k)
        keep.append(len(line) - 1)
        p, a = p[keep], a[keep]
        s = sides_for(a[0] if root else a[1])
        if thrift > 1:
            s = max(3, int(s / 1.6))
        t = None if tint is None else tint(p)
        if root and flare:
            foot = p[0]
            up = unit(p[1] - p[0])
            more = np.array([foot - up * sink] + [foot + up * k for k in (0.0, 0.14, 0.32, 0.6, 1.0) if k < np.linalg.norm(p[1] - p[0]) * 0.9])
            p = np.concatenate([more, p[1:]])
            a = np.concatenate([np.full(len(more), a[0]), a[1:]])
            t = None if tint is None else tint(p)
            w.tube(p, a, s, tile, flare, r, t)
        else:
            w.tube(p, a, s, tile, None, r, t)
    return w.done()


# ---------------------------------------------------------------- leaves
class Leaves:
    """twigs, each a bent strip with a picture on it"""
    def __init__(self, page, cells):
        self.page = PAGES.index(page)
        self.cells = cells           # for each of the four: least x, most x, top, all 0..1 in its square
        self.at, self.way, self.face, self.size, self.cell, self.droop = [], [], [], [], [], []

    def hang(self, at, way, face, size, cell, droop):
        self.at.append(at); self.way.append(way); self.face.append(face); self.size.append(size); self.cell.append(cell); self.droop.append(droop)

    def done(self, bough=False, bends=2, r=None):
        at, way, face = np.array(self.at), unit(np.array(self.way)), np.array(self.face)
        size, cell, droop = np.array(self.size), np.array(self.cell), np.array(self.droop)
        side = unit(np.cross(face, way))
        face = np.cross(way, side)
        n = len(at)
        t = np.linspace(0, 1, bends + 1)
        box = np.array(self.cells)[cell]                      # n x 3
        a = droop[:, None] * t                                 # the strip bends as it goes
        L = (size * box[:, 2])[:, None]
        run = np.concatenate([np.zeros((n, 1)), np.cumsum(np.cos((a[:, 1:] + a[:, :-1]) / 2), 1)], 1) / bends * L
        dip = np.concatenate([np.zeros((n, 1)), np.cumsum(np.sin((a[:, 1:] + a[:, :-1]) / 2), 1)], 1) / bends * L
        mid = at[:, None] + way[:, None] * run[..., None] - face[:, None] * dip[..., None]
        nrm = unit(face[:, None] * np.cos(a)[..., None] + way[:, None] * np.sin(a)[..., None])
        x0, x1 = (box[:, 0] - 0.5) * size, (box[:, 1] - 0.5) * size
        v = np.stack([mid + side[:, None] * x0[:, None, None], mid + side[:, None] * x1[:, None, None]], 2)          # n, rows, 2, 3
        cu, cv = (cell % 2) * 0.5, (cell // 2) * 0.5
        u = np.stack([cu + box[:, 0] * 0.5, cu + box[:, 1] * 0.5], 1)[:, None, :].repeat(bends + 1, 1)
        w = (cv[:, None] + 0.5 * (1 - box[:, 2:3] * t[None]))[:, :, None].repeat(2, 2)
        c = 2 * (bends + 1)
        i = np.arange(bends) * 2
        q = np.concatenate([np.stack([i, i + 1, i + 2], 1), np.stack([i + 1, i + 3, i + 2], 1)])
        tri = (np.arange(n)[:, None, None] * c + q[None]).reshape(-1, 3)
        return {"v": v.reshape(-1, 3), "n": nrm[:, :, None].repeat(2, 2).reshape(-1, 3), "t": np.concatenate([side[:, None].repeat(c, 1).reshape(-1, 3), np.ones((n * c, 1))], 1),
                "uv": np.stack([u, w], -1).reshape(-1, 2), "t01": np.tile(np.repeat(t, 2), n), "chance": np.repeat(r.random(n), c), "tri": tri, "layer": np.full(n * c, self.page + (len(PAGES) if bough else 0))}


class Shade:
    """how much leaf lies between a place in the crown and the sky, and which way is out"""
    CELL = 0.4

    def __init__(self, at, area, thick=0.55):
        pad = 6
        self.lo = at.min(0) - pad * self.CELL
        n = np.ceil((at.max(0) - self.lo) / self.CELL).astype(int) + pad
        self.d = np.zeros(n)
        i = ((at - self.lo) / self.CELL).astype(int)
        np.add.at(self.d, tuple(i.T), area)
        self.d = nd.gaussian_filter(self.d, 0.8) / self.CELL ** 3 * thick
        soft = nd.gaussian_filter(self.d, 1.9)
        self.out = [-g for g in np.gradient(soft)]
        r = np.random.default_rng(3)
        d = unit(r.normal(size=(200, 3)))
        d = d[d[:, 1] > -0.15][:26]
        self.dirs = d
        self.w = 0.35 + np.maximum(d[:, 1], 0)

    def _get(self, f, p):
        return nd.map_coordinates(f, ((p - self.lo) / self.CELL - 0.5).T, order=1, mode="constant")

    def sky(self, p, hard=1.0):
        s = np.zeros(len(p))
        for d, w in zip(self.dirs, self.w):
            depth = np.zeros(len(p))
            for k in range(1, 15):
                depth += self._get(self.d, p + d * self.CELL * (k - 0.3)) * self.CELL
            s += w * np.exp(-depth * hard)
        return s / self.w.sum()

    def outward(self, p):
        return unit(np.stack([self._get(g, p) for g in self.out], 1) + 1e-6)


def dressed(leaf, shade, round_=0.62, lift=0.25):
    """soft light: a leaf is lit as the lump it sits on is lit"""
    out = shade.outward(leaf["v"])
    n = leaf["n"]
    flip = np.sign((n * out).sum(1, keepdims=True) + 0.15)
    leaf["n"] = unit(n * flip * (1 - round_) + out * round_ + np.array([0, lift, 0]))
    leaf["ao"] = shade.sky(leaf["v"])
    return leaf


def twigs(r, pos, par, rad, L, thin, size, every, droop, flat, up, tip_only=False, crowd=1.0, spread=0.7):
    """hang twigs on every thin end"""
    n = len(par)
    kids = np.bincount(par[par >= 0], minlength=n)
    for i in range(1, n):
        if rad[i] > thin or par[i] < 0:
            continue
        d = unit(pos[i] - pos[par[i]])
        end = kids[i] == 0
        many = every * crowd * (1.6 if end else 1.0)
        many = int(many) + (r.random() < many % 1)
        for k in range(many):
            way = unit(d * (1.0 if end and k == 0 else 0.55) + r.normal(0, spread, 3) * (0.35 if end and k == 0 else 1.0) + np.array([0, up, 0]))
            # flat: twigs that hold their leaves level, as beeches do
            face = unit(np.array([0, 1.0, 0]) * flat + r.normal(0, 1, 3) * (1 - flat))
            at = pos[par[i]] + (pos[i] - pos[par[i]]) * r.random()
            L.hang(at, way, face, r.uniform(*size), r.integers(0, 4), r.normal(droop, 0.25))


def fewer(L, r, share, grow_, page_cells):
    """a lighter crown: some of the twigs, each now a whole bough"""
    m = Leaves(PAGES[L.page], page_cells)
    n = len(L.at)
    want = max(24, int(n * share))
    at = np.array(L.at)
    # spread them evenly: pick by blocks
    pick, left = [], np.arange(n)
    r.shuffle(left)
    cell = np.cbrt(np.prod(np.ptp(at, 0) + 0.5) / want) * 0.72
    while len(pick) < want and len(left):
        key = np.floor(at[left] / cell + r.random(3)).astype(int)
        _, first = np.unique(key, axis=0, return_index=True)
        pick.extend(left[first][:want - len(pick)])
        left = np.delete(left, first)
    for i in pick:
        m.hang(L.at[i] - unit(L.way[i]) * L.size[i] * 0.35, L.way[i], L.face[i], L.size[i] * grow_, r.integers(0, 4), L.droop[i])
    return m


# ---------------------------------------------------------------- the kinds
def trunk(r, high, step, lean=0.03, wander=0.05):
    pts = [np.zeros(3)]
    d = np.array([r.normal(0, lean), 1.0, r.normal(0, lean)])
    while pts[-1][1] < high:
        d = unit(d + np.array([r.normal(0, wander), 0.25, r.normal(0, wander)]))
        pts.append(pts[-1] + d * step)
    return np.array(pts), np.arange(len(pts)) - 1


def broadleaf(seed, page, bark, high, wide, clear, foot, balls, count, size=(0.7, 1.0), every=1.1, flat=0.3, up=0.25, clump=0.95, step=0.32, wander=0.14, lean=0.05, stem=0.55, thin=0.03, droop=0.35, flare=0.5):
    r = np.random.default_rng(seed)
    cloud = clumps(r, count, balls, clump, 26)
    cloud = cloud[cloud[:, 1] > clear * 0.8]
    start, par = trunk(r, clear + (high - clear) * stem, step, lean, 0.045)
    pos, par = grow(r, start, par, cloud, step, 3.2, 0.62, (0, 0.10, 0), wander)
    pos = calm(pos, par, 2)
    rad, kids = thickness(par, foot)
    return {"r": r, "pos": pos, "par": par, "rad": rad, "page": page, "bark": bark, "high": high, "thin": thin, "size": size, "every": every, "flat": flat, "up": up, "droop": droop, "flare": flare}


def shrub(seed, page, bark, high, wide, stems, count, size, every=1.3, flat=0.2, clump=0.5, step=0.16, long=1.0, foot=0.045):
    r = np.random.default_rng(seed)
    balls = [(0, high * 0.5, 0, wide * long, high * 0.5, wide)]
    for _ in range(4):
        balls.append((r.uniform(-1, 1) * wide * long * 0.6, high * r.uniform(0.4, 0.68), r.uniform(-1, 1) * wide * 0.5, wide * 0.55, high * 0.34, wide * 0.55))
    cloud = clumps(r, count, balls, clump, 20, 0.35)
    cloud = cloud[cloud[:, 1] > 0.12]
    start, par = [], []
    for i in range(stems):
        a = r.uniform(0, 6.28)
        q = r.random() ** 0.5
        first = np.array([np.cos(a) * wide * long * 0.55 * q, 0.0, np.sin(a) * wide * 0.4 * q])
        d = unit(np.array([np.cos(a) * 0.5 * q + r.normal(0, 0.15), 1.0, np.sin(a) * 0.5 * q + r.normal(0, 0.15)]))
        k = len(start)
        start += [first, first + d * step, first + d * step * 2]
        par += [-1, k, k + 1]
    pos, par = grow(r, start, par, cloud, step, 1.6, 0.30, (0, 0.05, 0), 0.2, 2600)
    pos = calm(pos, par, 1)
    n = len(par)
    kids = np.bincount(par[par >= 0], minlength=n)
    e = 2.3
    a = np.where(kids == 0, 0.004 ** e, 0.0)
    for i in range(n - 1, 0, -1):
        if par[i] >= 0:
            a[par[i]] += a[i]
    rad = a ** (1 / e)
    rad *= min(1.0, foot / rad.max())
    return {"r": r, "pos": pos, "par": par, "rad": rad, "page": page, "bark": bark, "high": high, "thin": 0.02, "size": size, "every": every, "flat": flat, "up": 0.3, "droop": 0.3, "flare": 0.0}


def scots_pine(seed, high, foot, crown=0.45, wide=3.2):
    r = np.random.default_rng(seed)
    balls = []
    for k in range(15):
        f = r.uniform(0, 1)
        a = r.uniform(0, 6.28)
        out = wide * (1 - 0.55 * f) * r.uniform(0.35, 1.0)
        balls.append((np.cos(a) * out, high * (1 - crown) + high * crown * f, np.sin(a) * out, r.uniform(0.9, 1.5), r.uniform(0.35, 0.6), r.uniform(0.9, 1.5)))
    balls.append((0, high * 0.97, 0, 1.3, 0.7, 1.3))
    cloud = clumps(r, 130, balls, 0.62, 22, 0.3)
    start, par = trunk(r, high * 0.93, 0.34, 0.035, 0.03)
    pos, par = grow(r, start, par, cloud, 0.30, 3.6, 0.52, (0, 0.03, 0), 0.16)
    pos = calm(pos, par, 2)
    rad, kids = thickness(par, foot)
    # dead stubs below the crown
    extra, ep = [], []
    n0 = len(pos)
    for _ in range(15):
        i = r.integers(int(len(start) * 0.22), int(len(start) * 0.62))
        a = r.uniform(0, 6.28)
        d = np.array([np.cos(a), r.uniform(-0.25, 0.25), np.sin(a)])
        long = r.uniform(0.25, 1.3)
        k = i
        for j in range(1, 4):
            extra.append(pos[i] + d * long * j / 3 + np.array([0, -0.10 * long * (j / 3) ** 2, 0]) + r.normal(0, 0.03, 3))
            ep.append(k)
            k = n0 + len(extra) - 1
    t = {"r": r, "pos": np.concatenate([pos, extra]), "par": np.concatenate([par, ep]), "rad": np.concatenate([rad, np.tile([0.022, 0.017, 0.013], 15)]),
         "page": "pine", "bark": "pine", "high": high, "thin": 0.024, "size": (0.60, 0.90), "every": 2.1, "flat": 0.25, "up": 0.5, "droop": 0.1, "flare": 0.28}
    t["bare"] = n0
    t["tint"] = lambda p: np.clip((p[:, 1] / high - 0.25) / 0.35, 0, 1)
    return t


def spruce(seed, high, foot, wide, first=0.05):
    r = np.random.default_rng(seed)
    start, par = trunk(r, high * 0.985, 0.35, 0.012, 0.010)
    pos, par = list(start), list(par)
    rad = list(foot * (1 - np.linspace(0, 1, len(start))) ** 0.85 + 0.008)
    hung = []
    z = high * first
    while z < high * 0.985:
        f = z / high
        n = r.integers(4, 7)
        turn = r.uniform(0, 6.28)
        long = wide * (1 - f) ** 0.82 * (0.55 + 0.45 * min(1, f / 0.16)) + 0.18
        i = int(np.argmin(np.abs(start[:, 1] - z)))
        for k in range(n):
            a = turn + k * 2 * np.pi / n + r.normal(0, 0.18)
            l = long * r.uniform(0.72, 1.12)
            if r.random() < 0.06:
                l *= 0.45
            rise = np.interp(f, [0, 0.35, 0.8, 1.0], [-0.42, -0.22, 0.18, 0.7]) + r.normal(0, 0.07)
            out = np.array([np.cos(a), 0, np.sin(a)])
            m = max(2, int(l / 0.45))
            last = i
            line = [start[i]]
            for j in range(1, m + 1):
                t = j / m
                # weighed down, then turning up at the tip
                y = rise * l * t + 0.20 * l * t ** 3
                p = start[i] + np.array([0, (z - start[i][1]), 0]) + out * l * t * np.cos(rise * 0.7) + np.array([0, y, 0]) + r.normal(0, 0.02, 3)
                pos.append(p)
                par.append(last)
                rad.append(max(0.005, 0.0075 * l * (1.12 - t) + 0.003))
                last = len(pos) - 1
                line.append(p)
            hung.append((np.array(line), l))
        z += np.interp(f, [0, 1], [0.44, 0.26]) * r.uniform(0.85, 1.15)
    return {"r": r, "pos": np.array(pos), "par": np.array(par), "rad": np.array(rad), "page": "fir", "bark": "grey", "high": high, "flare": 0.3, "hung": hung, "thin": 0, "size": (0.85, 1.15)}


def fronds(t, L):
    r = t["r"]
    for line, l in t["hung"]:
        long = np.linalg.norm(np.diff(line, axis=0), axis=1).sum()
        steps = max(1, int(np.ceil(long / 0.33)))
        for k in range(steps + 1):
            f = 1 - k * 0.33 / long
            if f < 0.10 and k > 0:
                break
            q = max(f, 0) * (len(line) - 1)
            i = min(int(q), len(line) - 2)
            at = line[i] + (line[i + 1] - line[i]) * (q - i)
            d = unit(line[i + 1] - line[i])
            flat = np.cross(d, [0, 1.0, 0])
            for side in ((0,) if k == 0 else (-1, 1)):
                # the side twigs of an old branch hang
                fall = -r.uniform(0.15, 0.75) if side else 0.02
                way = d * (1 if side == 0 else 0.62) + flat * side * 0.8 + np.array([0, fall, 0]) + r.normal(0, 0.10, 3)
                s = r.uniform(*t["size"]) * min(1.0, 0.62 + l * 0.25) * (0.85 if side else 1.0) * (0.75 + 0.35 * (1 - max(f, 0)))
                L.hang(at - unit(way) * s * 0.10, way, np.array([0, 1.0, 0]) + flat * side * 0.3 + r.normal(0, 0.30, 3), s, r.integers(0, 4), r.normal(0.42, 0.18))


def finish(name, t, cells, near=1.0, light_=0.17, mid_grow=2.05, wood_least=0.0105):
    r = t["r"]
    L = Leaves(t["page"], cells[t["page"]])
    if "hung" in t:
        fronds(t, L)
    else:
        n = t.get("bare", len(t["pos"]))
        twigs(r, t["pos"][:n], t["par"][:n], t["rad"][:n], L, t["thin"], t["size"], t["every"], t["droop"], t["flat"], t["up"], crowd=near)
    at, size = np.array(L.at), np.array(L.size)
    shade = Shade(at + unit(np.array(L.way)) * size[:, None] * 0.5, size ** 2 * 0.30)
    out = {"high": float(t["pos"][:, 1].max()), "wide": float(np.percentile(np.hypot(*(at[:, [0, 2]].T)), 97) + 0.4), "bark": BARKS.index(t["bark"])}
    heads = []
    for weight in ("near", "mid"):
        if weight == "near":
            leaf = L.done(False, 2, r)
            wood = limbs(t["pos"], t["par"], t["rad"], wood_least, 1, t["flare"], np.random.default_rng(5), tint=t.get("tint"))
        else:
            leaf = fewer(L, r, light_, mid_grow, cells[t["page"] + "+"]).done(True, 1, r)
            wood = limbs(t["pos"], t["par"], t["rad"], max(wood_least, t["rad"].max() * 0.075), 3.2, t["flare"], np.random.default_rng(5), tint=t.get("tint"))
        leaf = dressed(leaf, shade)
        ao = shade.sky(wood["v"], 0.8)
        # wood: shade, how pale-red the bark is; leaf: shade, how far along the twig, chance, the page
        out[weight] = {"wv": pack.neat(wood["v"], 1 / 512), "wn": pack.neat(wood["n"], 1 / 128), "wt": pack.neat(wood["t"], 1 / 64).reshape(-1), "wuv": pack.neat(wood["uv"], 1 / 512),
                       "wc": byte(ao, wood["tint"], np.full(len(ao), out["bark"] / 255.0), np.ones(len(ao))), "wi": pack.turned(wood["tri"]).astype(np.int32).reshape(-1),
                       "v": pack.neat(leaf["v"], 1 / 512), "n": pack.neat(leaf["n"], 1 / 128), "t": pack.neat(leaf["t"], 1 / 64).reshape(-1), "uv": pack.neat(leaf["uv"], 1 / 2048),
                       "c": byte(leaf["ao"], leaf["t01"], leaf["chance"], np.full(len(leaf["v"]), leaf["layer"][0] / 255.0)), "i": pack.turned(leaf["tri"]).astype(np.int32).reshape(-1)}
        heads.append("%s: wood %d, leaf %d" % (weight, len(wood["tri"]), len(leaf["tri"])))
    print("%-9s %.1f m high, %.1f m to the side, foot %.2f, nodes %d, twigs %d, %s, shade %.2f to %.2f" % (name, out["high"], out["wide"], t["rad"].max(), len(t["pos"]), len(L.at), "; ".join(heads),
          *np.percentile(leaf["ao"], [5, 95])), flush=True)
    return out


def byte(*c):
    return (np.clip(np.stack(c, 1), 0, 1) * 255 + 0.5).astype(np.uint8).reshape(-1)


KINDS = {
    # name: how it is grown
    "oak0": lambda: broadleaf(11, "oak", "oak", 13.5, 6.6, 1.9, 0.47, [(0, 7.6, 0, 6.4, 5.3, 6.2), (4.3, 4.3, 1.4, 3.0, 2.0, 2.8), (-4.0, 4.0, -2.0, 3.1, 1.9, 3.0), (0.8, 3.9, 4.4, 2.8, 1.7, 2.6), (-0.8, 4.5, -4.4, 2.8, 1.9, 2.6), (-1.0, 11.0, 0.8, 3.6, 2.4, 3.4)], 165, stem=0.10, wander=0.18, droop=0.5),
    "oak1": lambda: broadleaf(12, "oak", "oak", 11.0, 5.4, 1.6, 0.36, [(0.4, 6.2, 0, 5.2, 4.4, 4.9), (-3.2, 3.6, 1.8, 2.6, 1.7, 2.6), (3.3, 3.4, -1.2, 2.5, 1.6, 2.4), (0.2, 3.5, -3.4, 2.4, 1.5, 2.2), (1.4, 9.2, -0.8, 2.8, 1.9, 2.6)], 126, lean=0.10, stem=0.09, wander=0.19, droop=0.5),
    "oak2": lambda: broadleaf(13, "oak", "oak", 8.2, 3.4, 2.3, 0.17, [(0, 5.3, 0, 3.1, 3.0, 3.0), (0.6, 7.2, 0.3, 1.8, 1.2, 1.8)], 64, step=0.27, stem=0.4),
    "maple0": lambda: broadleaf(21, "maple", "ridged", 14.5, 4.6, 3.2, 0.34, [(0, 9.0, 0, 4.4, 5.2, 4.4), (0.5, 12.2, 0.3, 2.6, 2.3, 2.6)], 108, (0.75, 1.05), up=0.35, wander=0.08, stem=0.75),
    "maple1": lambda: broadleaf(22, "maple", "ridged", 8.6, 2.6, 2.7, 0.13, [(0, 6.0, 0, 2.4, 2.8, 2.4)], 46, (0.7, 0.95), up=0.35, wander=0.08, stem=0.8, step=0.27),
    "beech0": lambda: broadleaf(31, "beech", "grey", 16.5, 5.6, 3.4, 0.42, [(0, 10.4, 0, 5.2, 6.0, 5.2), (0, 7.2, 0, 5.4, 3.2, 5.4)], 132, (0.75, 1.05), flat=0.66, up=0.05, wander=0.07, stem=0.8, clump=1.0),
    "beech1": lambda: broadleaf(32, "beech", "grey", 9.4, 2.7, 2.8, 0.13, [(0, 6.4, 0, 2.5, 3.1, 2.5)], 50, (0.7, 0.95), flat=0.66, up=0.05, wander=0.07, stem=0.85, step=0.27),
    "pine0": lambda: scots_pine(41, 17.0, 0.30),
    "pine1": lambda: scots_pine(42, 14.0, 0.24, 0.52, 2.8),
    "pine2": lambda: scots_pine(43, 9.5, 0.14, 0.62, 2.1),
    "fir0": lambda: spruce(51, 18.0, 0.27, 3.9),
    "fir1": lambda: spruce(52, 13.0, 0.20, 3.1),
    "fir2": lambda: spruce(53, 6.5, 0.10, 2.0, 0.03),
    "thorn0": lambda: shrub(61, "thorn", "ridged", 2.7, 1.5, 6, 62, (0.40, 0.58)),
    "thorn1": lambda: shrub(62, "thorn", "ridged", 1.8, 1.15, 7, 46, (0.38, 0.55)),
    "thorn2": lambda: shrub(63, "thorn", "ridged", 2.0, 0.95, 9, 66, (0.38, 0.55), long=1.75),
    "hazel0": lambda: shrub(71, "hazel", "grey", 3.4, 1.7, 8, 58, (0.65, 0.92), 1.1, 0.4, 0.6, 0.2),
    "hazel1": lambda: shrub(72, "hazel", "grey", 1.5, 1.0, 7, 30, (0.55, 0.75), 1.1, 0.4, 0.45, 0.18),
}


def cells_of(folder, name):
    a = np.asarray(Image.open("%s/%s_r.jpg" % (folder, name)))[..., 2] > 100
    out = []
    for k in range(4):
        c = a[(k // 2) * 512:(k // 2) * 512 + 512, (k % 2) * 512:(k % 2) * 512 + 512]
        x = np.nonzero(c.any(0))[0]
        y = np.nonzero(c.any(1))[0]
        out.append((max(x[0] - 3, 0) / 512, min(x[-1] + 4, 512) / 512, 1 - max(y[0] - 3, 0) / 512))
    return out


if __name__ == "__main__":
    folder, to = sys.argv[1:3]
    names = sys.argv[3:] or list(KINDS)
    cells = {}
    for p in PAGES:
        cells[p] = cells_of(folder, p)
        cells[p + "+"] = cells_of(folder, p + "_bough")
    made = {}
    for name in names:
        made[name] = finish(name, KINDS[name](), cells, **({"light_": 0.22, "wood_least": 0.006} if name[:-1] in ("thorn", "hazel") else {}))
    print("packed", pack.save(to, made) // 1024, "kB raw")
