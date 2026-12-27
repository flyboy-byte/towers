"""Things for the head: mail hoods, cloth hoods, and helmets raised over a skull."""
import numpy as np
from mathutils import Vector
from scipy import ndimage as nd

import clothes
import limbs
import tailor
from grid import Grid

SKULL = np.array([0.0, 1.655, 0.052])          # middle of the braincase


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- hoods: rings from the face back and down
def cowl(rows=(16, 8, 16), cols=44, pad=0.010, face=(0.062, 0.082), face_y=1.626, hem=0.17, spread=1.05, tree=None, front_z=0.125, loose=0.0, soft=(1.0, 1.0)):
    """rings start round the face, swing back over the head and run down over the shoulders. Column 0 is under the chin,
    then the back of the neck: the seam never shows."""
    tree = tree or limbs.body_tree()
    fan, neck, bib = rows
    pivot = np.array([0.0, 1.515, 0.150])
    C, D, B, cone = [], [], [], []
    up = np.array([0, 1.0, 0])
    fwd = np.array([0, 0, 1.0])
    for a in np.linspace(0.0, np.pi / 2, fan):
        k = a / (np.pi / 2)
        toward = up * np.cos(a) - fwd * np.sin(a)
        r = 0.132 * (1 - k) + 0.118 * k
        C.append(pivot + toward * r)
        D.append(-fwd * np.cos(a) - up * np.sin(a))
        B.append(-toward)
        cone.append(0.0)
    for t in np.linspace(0, 1, neck + 1)[1:]:
        C.append(np.array([0, 1.515 - 0.012 * t, 0.032 - 0.014 * t]))
        D.append(-up)
        B.append(fwd)
        cone.append(0.75 * t)
    for t in np.linspace(0, 1, bib + 1)[1:]:
        C.append(np.array([0, 1.503, 0.018]))
        D.append(-up)
        B.append(fwd)
        cone.append(0.75 + (spread - 0.75) * t)
    C, D, B, cone = np.array(C), np.array(D), np.array(B), np.array(cone)
    R = len(C)
    ang = np.linspace(0, 2 * np.pi, cols + 1)
    rad = np.full((R, cols + 1), np.nan)
    dirs = np.zeros((R, cols + 1, 3))
    for r in range(R):
        u = B[r] - D[r] * (B[r] @ D[r])
        u /= np.linalg.norm(u)
        w = np.cross(D[r], u)
        for c in range(cols + 1):
            d = (u * np.cos(ang[c]) + w * np.sin(ang[c])) * np.cos(cone[r]) + D[r] * np.sin(cone[r])
            dirs[r, c] = d
            hit = tree.ray_cast(Vector(C[r]), Vector(d), 0.4)
            if hit[0] is not None:
                rad[r, c] = hit[3]
        ok = ~np.isnan(rad[r, :cols])
        i = np.arange(cols)
        rad[r, :cols] = np.interp(i, i[ok], rad[r, :cols][ok], period=cols) if ok.any() else 0.1
        rad[r, cols] = rad[r, 0]
    # over the shoulders the reach is measured along the cloth, not to the skin
    first = fan + neck
    for r in range(first, R):
        t = (r - first + 1) / bib
        rad[r] = np.minimum(rad[r], 0.09 + (hem + 0.03) * t)
    rad = limbs.soften(rad, *soft) + pad + loose * np.sin(np.linspace(0, np.pi, R))[:, None]
    P = C[:, None] + dirs * rad[..., None]
    # the opening for the face
    a = ang
    ring = np.stack([-face[0] * np.sin(a), face_y - face[1] * np.cos(a), np.zeros_like(a)], 1)
    for c in range(cols + 1):
        hit = tree.ray_cast(Vector(ring[c] + fwd * 0.3), Vector(-fwd), 0.5)
        ring[c, 2] = (hit[0][2] if hit[0] is not None else front_z) + pad * 0.6
    ring[:, 2] = nd.gaussian_filter1d(ring[:-1, 2], 1.5, mode="wrap")[np.r_[0:cols, 0]]
    P[0] = ring
    for r in range(1, 4):                                         # ease from the opening into the hood
        k = 1 - r / 4
        P[r] = P[r] * (1 - k * 0.55) + (ring - fwd * 0.012 * r) * (k * 0.55)
    # nothing may sink into the head
    for r in range(R):
        for c in range(cols + 1):
            at, n, _, dist = tree.find_nearest(Vector(P[r, c]), 0.2)
            if at is not None:
                off = (Vector(P[r, c]) - at).dot(n)
                if off < pad * 0.7:
                    P[r, c] += np.array(n) * (pad * 0.7 - off)
    core = nd.gaussian_filter(P[:, :-1], (0.7, 0.7, 0), mode=("nearest", "wrap", "nearest"))
    core[0] = P[0, :-1]
    return np.concatenate([core, core[:, :1]], 1)


def hang_cowl(name, over="gambeson", start=dict(), hold=0.9, frames=50, **cloth):
    """a hood let fall over head and shoulders; the edge round the face is held where it was sewn"""
    import os
    path = clothes.KEEP + name + ".npy"
    P = cowl(**dict(dict(pad=0.022, hem=0.19, loose=0.012), **start))
    if os.path.exists(path):
        return np.load(path)
    import show
    show.clear()
    R, C = P.shape[:2]
    net = tailor.Net()
    ids = np.arange(R * (C - 1)).reshape(R, C - 1)
    ids = np.concatenate([ids, ids[:, :1]], 1)
    net.v = P[:, :-1].reshape(-1, 3)
    net.grid("cowl", ids, Grid(name, P).flat)
    v, f = clothes.body()
    hit = [(v, f)]
    if over:
        hit.append((clothes.draped(over), clothes.net_of(over).quads))
    goal = cowl(**dict(dict(pad=0.007), **{k: x for k, x in start.items() if k in ("face", "face_y", "rows", "cols")}))
    net.v[:C - 1] = goal[0, :-1]
    links = tailor.links_of(net.quads)
    for b in hit:
        keep = net.v[:C - 1].copy()
        net.v = tailor.clear_of(net.v, tailor.tree(*b), 0.009, links=links, reach=0.08)
        net.v[:C - 1] = keep
    pin = {int(i): hold for i in ids[0, :-1]}
    pin.update({int(i): hold * 0.35 for i in ids[1, :-1]})
    how = dict(mass=1.0, bend=0.05, stretch=50, shear=2, friction=10, gap=0.003, body_gap=0.005)
    how.update(cloth)
    d = tailor.drape(net, hit, frames=frames, pin=pin, **how).reshape(R, C - 1, 3)
    d = np.concatenate([d, d[:, :1]], 1)
    np.save(path, d)
    return d


# ---------------------------------------------------------------- helmets: a bowl by angle and level
def bowl(profile, cols=40, rows=None, front=1.0, back=1.0, side=1.0, centre=SKULL, lean=0.0):
    """profile(t, a) -> (radius, height above the skull's middle) for t 0 crown .. 1 rim. a: 0 back, pi front"""
    rows = rows or 20
    t = np.linspace(0, 1, rows)
    a = np.linspace(0, 2 * np.pi, cols + 1)
    T, A = np.meshgrid(t, a, indexing="ij")
    r, y = profile(T, A)
    c, s = np.cos(A), np.sin(A)
    long = np.where(c > 0, back, front)
    P = np.stack([centre[0] - r * side * s, centre[1] + y, centre[2] - r * long * c + lean * y], 2)
    return P


def ridge(A, width=0.35):
    """1 along the middle of the front and back, falling off to the sides"""
    d = np.minimum(np.abs(np.angle(np.exp(1j * A))), np.abs(np.angle(np.exp(1j * (A - np.pi)))))
    return np.exp(-(d / width) ** 2)


def kettle():
    def shape(T, A):
        k = 0.70                                                 # where the bowl meets the brim
        b = np.clip(T / k, 0, 1)
        e = np.clip((T - k) / (1 - k), 0, 1)
        ph = b * np.pi / 2
        r = 0.106 * np.sin(ph) ** 0.92 + 0.004 * smoothstep(0.75, 1, b)
        y = 0.128 * np.cos(ph) ** 0.95 + 0.012 * ridge(A, 0.5) * np.cos(ph) ** 2
        r = r + 0.066 * e ** 0.9
        y = y - 0.030 * e ** 1.15 - 0.004 * np.cos(2 * A) * e
        return r, y + 0.012
    P = bowl(shape, 44, 34, front=1.17, back=1.17)
    return P


def kettle_under():
    def shape(T, A):
        e = 1 - T
        r = 0.110 + 0.066 * e ** 0.9
        y = -0.030 * e ** 1.15 - 0.004 * np.cos(2 * A) * e + 0.012 - 0.0022
        return r, y
    return bowl(shape, 44, 6, front=1.17, back=1.17)


def spangen():
    """four plates in a riveted frame, with a bar down the nose"""
    def shape(T, A):
        ph = T * np.pi / 2
        r = 0.104 * np.sin(ph) ** 0.85
        y = 0.146 * np.cos(ph) ** 1.12
        return r, y - 0.012 * smoothstep(0.9, 1, T) + 0.004
    return bowl(shape, 44, 24, front=1.18, back=1.18)


def bands(u_of, rows_v, rim=0.03):
    pass


def bascinet():
    """egg shaped, the point behind the middle; cheeks and neck run down, the face stays open"""
    def shape(T, A):
        f = 0.5 - 0.5 * np.cos(A)                               # 0 back, 1 front
        gap = smoothstep(0.60, 0.80, f)                         # the face
        low = -0.128 * (1 - gap) + 0.030 * gap                  # how far the rim comes down
        k = 0.62
        b = np.clip(T / k, 0, 1)
        e = np.clip((T - k) / (1 - k), 0, 1)
        ph = b * np.pi / 2
        r = 0.106 * np.sin(ph) ** 0.80
        y = 0.158 * np.cos(ph) ** 1.15
        r = r - 0.012 * e * (1 - gap) + 0.004 * e * gap
        y = np.where(e > 0, low * e, y)
        return r, y + 0.010
    P = bowl(shape, 48, 34, front=1.16, back=1.20)
    up = np.clip((P[..., 1] - SKULL[1]) / 0.17, 0, 1)
    P[..., 2] -= 0.030 * up ** 2                                # the point leans back
    return P


def greathelm():
    def shape(T, A):
        k = 0.22
        b = np.clip(T / k, 0, 1)
        e = np.clip((T - k) / (1 - k), 0, 1)
        r = 0.094 * b ** 0.8 + 0.026 * smoothstep(0, 0.45, e) - 0.004 * smoothstep(0.6, 1, e)
        y = 0.135 - 0.018 * b ** 2.4 - 0.262 * e
        f = 0.5 - 0.5 * np.cos(A)
        r = r + 0.016 * np.clip(f, 0, 1) ** 8 * smoothstep(0.15, 0.5, e)          # a keel down the front
        y = y - 0.035 * e ** 2 * f ** 6
        return r, y
    return bowl(shape, 48, 34, front=1.17, back=1.12)


def sallet():
    def shape(T, A):
        f = 0.5 - 0.5 * np.cos(A)
        tail = (1 - f) ** 5
        k = 0.58
        b = np.clip(T / k, 0, 1)
        e = np.clip((T - k) / (1 - k), 0, 1)
        ph = b * np.pi / 2
        r = 0.108 * np.sin(ph) ** 0.88
        y = 0.132 * np.cos(ph) + 0.010 * ridge(A, 0.3) * np.cos(ph)
        low = -0.048 - 0.050 * tail - 0.010 * f ** 6
        r = r + e * (0.004 + 0.075 * tail) - 0.004 * np.sin(np.pi * e)
        y = np.where(e > 0, low * e, y)
        return r, y + 0.010
    return bowl(shape, 48, 34, front=1.18, back=1.16)


def straw():
    def shape(T, A):
        k = 0.5
        b = np.clip(T / k, 0, 1)
        e = np.clip((T - k) / (1 - k), 0, 1)
        r = 0.100 * np.clip(b * 1.25, 0, 1) ** 0.7
        y = 0.122 - 0.012 * b ** 2 - 0.088 * smoothstep(0.55, 1, b)
        wave = 0.010 * np.sin(2 * A + 0.6) + 0.007 * np.sin(5 * A + 1.7)
        r = r + 0.120 * e
        y = y - 0.022 * e + wave * e ** 1.5
        return r, y + 0.018
    return bowl(shape, 44, 28, front=1.14, back=1.14)


def cap(tall=0.118, wide=0.104, down=-0.040):
    """a close cap of linen, felt or hide"""
    def shape(T, A):
        f = 0.5 - 0.5 * np.cos(A)
        ph = np.clip(T / 0.72, 0, 1) * np.pi / 2
        e = np.clip((T - 0.72) / 0.28, 0, 1)
        r = wide * np.sin(ph) ** 0.86
        y = tall * np.cos(ph)
        low = down + 0.070 * smoothstep(0.55, 0.85, f)
        return r - 0.004 * e, np.where(e > 0, low * e, y) + 0.008
    return bowl(shape, 40, 22, front=1.17, back=1.18)
