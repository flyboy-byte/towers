"""Finished headgear: the helmets of forge.py with their bands, rivets, slits, bars, visors and mail curtains."""
import numpy as np
from mathutils import Vector
from scipy import ndimage as nd

import arms
import clothes
import forge
import hair
import limbs
import rig
import tailor
import wear
from forge import SKULL, smoothstep
from grid import Grid, noise_at
from wear import add, clear_skull, follow, helmet, hood

FULL = 2 * np.pi


class Around:
    """places on a lathed grid by angle (0 back, pi front) and height, in metres"""

    def __init__(self, P):
        g = Grid("x", P)
        self.long = np.ptp(g.flat[0, :, 0])
        self.v = g.flat[:, 0, 1]
        self.circ = np.linalg.norm(np.diff(P, axis=1), axis=2).sum(1)
        self.y = P[:, :-1, 1].mean(1)
        self.P = P

    def angle(self, u):
        return (u / self.long + 0.5) * FULL

    def off(self, u, v, a):
        """metres round from the meridian at angle a"""
        d = np.angle(np.exp(1j * (self.angle(u) - a)))
        return d * np.interp(v, self.v, self.circ) / FULL

    def at(self, a, y):
        """(u, v) of a point by angle and height above the ground, down the front of the grid"""
        c = int(round(a / FULL * (self.P.shape[1] - 1)))
        ys = self.P[:, c, 1]
        r = np.interp(-y, -ys, np.arange(len(ys)))
        return (a / FULL - 0.5) * self.long, np.interp(r, np.arange(len(ys)), self.v)


def studs(k, angles, v, r=0.0042, high=0.0024):
    def h(u, w):
        out = np.zeros_like(u)
        for a in angles:
            d2 = k.off(u, w, a) ** 2 + (w - v) ** 2
            out = np.maximum(out, high * np.sqrt(np.clip(1 - d2 / (r * r), 0, 1)))
        return out
    return h


def dents(high=0.0012, seed=0):
    def h(u, v):
        a = noise_at(u, v, 0.35, 5, 701 + seed, 2)
        b = noise_at(u, v, 0.16, 9, 711 + seed, 2)
        return high * (a - 0.5) * 1.6 + high * 0.6 * (b - 0.5) - 0.0010 * smoothstep(0.72, 0.80, noise_at(u, v, 0.30, 17, 721 + seed, 2))
    return h


def kettle():
    P = forge.kettle()
    k = Around(P)
    vr = np.interp(0.70 * (len(P) - 1), np.arange(len(P)), k.v)
    band = lambda u, v: 0.0022 * (smoothstep(vr - 0.026, vr - 0.024, v) - smoothstep(vr - 0.004, vr - 0.002, v))
    edge = lambda u, v: 0.0030 * np.exp(-((v - (k.v[-1] - 0.003)) / 0.004) ** 2)
    crest = lambda u, v: 0.0040 * np.exp(-(np.minimum(np.abs(k.off(u, v, 0)), np.abs(k.off(u, v, np.pi))) / 0.006) ** 2) * (1 - smoothstep(vr - 0.03, vr - 0.02, v))
    top = helmet(P, "kettle", add(dents(), band, edge, crest, studs(k, np.linspace(0, FULL, 14, False), vr - 0.015)), density=700)
    under = helmet(forge.kettle_under(), "kettle_under", out=-1, density=300)
    return [top, under]


def nasal():
    P = forge.spangen()
    k = Around(P)
    end = k.v[-1]
    fourth = [0, FULL / 4, FULL / 2, FULL * 3 / 4]

    def frame(u, v):
        d = np.min([np.abs(k.off(u, v, a)) for a in fourth], 0)
        up = 1 - smoothstep(0.0125, 0.0140, d)
        rim = smoothstep(end - 0.030, end - 0.0285, v)
        return 0.0028 * np.maximum(up, rim)
    rows = [studs(k, [a + o for a in fourth for o in ()] or fourth, v, 0.0036, 0.0020) for v in np.linspace(0.045, end - 0.045, 4)]
    top = helmet(P, "nasal", add(dents(seed=1), frame, *rows, studs(k, np.linspace(0, FULL, 16, False) + 0.1, end - 0.015, 0.0036, 0.0020)), density=700)
    # the bar down the nose
    tree = hair.head_tree("lean")
    ys = np.linspace(P[-1, P.shape[1] // 2, 1] + 0.020, 1.592, 9)
    B = np.zeros((9, 9, 3))
    rim_z = P[-1, P.shape[1] // 2, 2]
    for r, y in enumerate(ys):
        hit = tree.ray_cast(Vector((0, y, 0.5)), Vector((0, 0, -1)), 0.6)
        z = max((hit[0][2] if hit[0] is not None else 0.13) + 0.007, rim_z + 0.0015 - 0.10 * max(0, P[-1, P.shape[1] // 2, 1] - y))
        w = np.interp(r, [0, 2, 5, 8], [0.017, 0.012, 0.011, 0.015])
        q = np.linspace(-1, 1, 9)
        B[r] = np.stack([q * w, np.full(9, y), z - 0.004 * np.abs(q) ** 2.5], 1)
    bar = helmet(B, "nosebar", dents(0.0006), out=1 if np.cross(B[4, 5] - B[4, 4], B[5, 4] - B[4, 4])[2] > 0 else -1, density=700, steps=((1, 1), (2, 2), (4, 8)))
    return [top, bar]


def curtain(rim, hem=0.13, name="aventail", tile="mail", slot="steel", spread=0.98, rows=15, over="gambeson"):
    """mail hung from a helmet's rim, over neck and shoulders, open at the face. rim: points from one temple round the back to the other"""
    trees = [tailor.tree(clothes.draped(over), clothes.net_of(over).quads), limbs.body_tree()]
    C = len(rim)
    P = np.zeros((rows, C, 3))
    base = np.array([0, 1.500, 0.015])
    for c in range(C):
        top = rim[c]
        d = top - base
        d[1] = 0
        d /= np.linalg.norm(d)
        front = max(0.0, d[2])
        # the two front edges close under the chin
        side = d.copy()
        low = base + side * 0.105 + np.array([0, 0.0, 0.030 * front])
        far = base + (side * np.cos(spread) + np.array([0, -1.0, 0]) * np.sin(spread)) * (0.10 + hem + 0.05 * abs(d[0]))
        for r, t in enumerate(np.linspace(0, 1, rows)):
            k = np.clip(t / 0.45, 0, 1)
            m = np.clip((t - 0.45) / 0.55, 0, 1)
            p = top + (low - top) * k if t <= 0.45 else low + (far - low) * m
            for tr in trees:
                at, n, _, _ = tr.find_nearest(Vector(p), 0.2)
                if at is not None:
                    o = (Vector(p) - at).dot(n)
                    if o < 0.010:
                        p = p + np.array(n) * (0.010 - o)
            P[r, c] = p
    keep = P[0].copy()
    P = nd.gaussian_filter(P, (1.0, 0.9, 0), mode="nearest")
    P[0] = keep
    if np.linalg.norm(rim[0] - rim[-1]) < 0.05:                  # closed under the chin and down the chest
        P[:, 0] = P[:, -1] = (P[:, 0] + P[:, -1]) / 2 * [0, 1, 1]
    W = follow(P, ["chest", "neck", "head", "shoulder_l", "shoulder_r", "upperarm_l", "upperarm_r"])
    t = np.linspace(0, 1, rows)[:, None, None]
    H = np.zeros_like(W)
    H[..., rig.B["head"]] = 1
    k = 1 - smoothstep(0.0, 0.5, t)
    W = W * (1 - k) + H * k
    du, dv = np.gradient(P, axis=1), np.gradient(P, axis=0)
    o = 1 if (np.cross(du, dv) * (P - np.array([0, 1.5, 0]))).sum() > 0 else -1
    g = Grid(name, P, out=o, W=W, tile=tile, slot=slot, part="hood", crease=0.25, density=520, steps=((1, 1), (3, 3), (5, 6)), seams=False)
    if tile == "mail":
        g.flat, g.turn = wear.unrolled(P), True
    return g


def bascinet(visor=False):
    P = forge.bascinet()
    k = Around(P)
    c = P.shape[1]
    f = 0.5 - 0.5 * np.cos(np.linspace(0, FULL, c))
    # its lower edge: the last row, with a turned rim and staples for the mail
    edge = lambda u, v: 0.0024 * np.exp(-((v - (k.v[-1] - 0.003)) / 0.004) ** 2)
    a = np.linspace(-2.0, 2.0, 15)
    parts = [helmet(P, "bascinet", add(dents(seed=2), edge, studs(k, a, k.v[-1] - 0.013, 0.0034, 0.0022)), density=700)]
    mid = c // 2
    # temple to temple round the back, then on under the chin
    left = [i for i in range(mid + 1, c - 1) if f[i] < 0.80]
    right = [i for i in range(1, mid) if f[i] < 0.80]
    rim = np.concatenate([P[-1, left], P[-1, [0]], P[-1, right]]) + np.array([0, 0.006, 0])
    # carried forward so the mail closes round the face
    first, last = rim[0], rim[-1]
    jaw = lambda p, s: np.array([[p[0] * 0.98, p[1] - 0.030, p[2] + 0.016], [p[0] * 0.80, 1.560, p[2] + 0.040], [p[0] * 0.42, 1.533, 0.118], [p[0] * 0.10, 1.528, 0.128]])
    A, B_ = jaw(first, 1), jaw(last, -1)
    rim = np.concatenate([A[::-1], rim, B_])
    parts.append(curtain(rim))
    if visor:
        parts += pigface(P)
    return parts


def pigface(P):
    """a pointed visor over the opening, with slits for the eyes and holes to breathe by"""
    R, C = 17, 25
    a = np.linspace(-1.18, 1.18, C)
    y = np.linspace(1.700, 1.540, R)
    V = np.zeros((R, C, 3))
    for r in range(R):
        t = r / (R - 1)
        for c in range(C):
            snout = 0.050 * np.exp(-((y[r] - 1.603) / 0.040) ** 2) * np.cos(np.clip(a[c] * 1.25, -np.pi / 2, np.pi / 2)) ** 3
            rad = 0.113 + 0.012 * np.sin(np.pi * min(1, t * 1.1)) + snout
            V[r, c] = [np.sin(a[c]) * rad * 0.93, y[r], 0.045 + np.cos(a[c]) * rad * 1.06]
    g = helmet(V, "visor", None, out=1 if np.cross(V[8, 13] - V[8, 12], V[9, 12] - V[8, 12])[2] > 0 else -1, part="visor", density=700, steps=((1, 1), (2, 2), (4, 6)))
    u0 = g.flat[..., 0]
    eye = g.flat[4, 0, 1]
    ridge = lambda u, v: 0.0040 * np.exp(-((v - (eye - 0.009)) / 0.0035) ** 2) + 0.0040 * np.exp(-((v - (eye + 0.009)) / 0.0035) ** 2)
    edge = lambda u, v: 0.0022 * (np.exp(-((v - 0.004) / 0.004) ** 2) + np.exp(-((v - g.flat[-1, 0, 1] + 0.004) / 0.004) ** 2) + np.exp(-((np.abs(u) - u0.max() + 0.004) / 0.004) ** 2))

    def dark(u, v):
        slit = (np.abs(v - eye) < 0.0045) & (np.abs(u) > 0.012) & (np.abs(u) < 0.062)
        q = np.zeros_like(u)
        for i in range(-3, 4):
            for j in range(3):
                q = np.maximum(q, ((u - i * 0.013 - 0.0065 * (j % 2)) ** 2 + (v - (eye + 0.062 + 0.012 * j)) ** 2 < 0.0032 ** 2).astype(float))
        return 1 - np.maximum(slit, q)
    g.relief = add(ridge, edge, dents(0.0010, 3))
    g.dark = dark
    return [g]


def greathelm():
    P = forge.greathelm()
    k = Around(P)
    front = np.pi
    u, eye = k.at(front, 1.652)
    _, brow = k.at(front, 1.735)
    end = k.v[-1]
    band = lambda u, v: 0.0024 * (np.exp(-(np.maximum(np.abs(v - eye) - 0.016, 0) / 0.003) ** 2) + np.exp(-(np.maximum(np.abs(v - brow) - 0.007, 0) / 0.003) ** 2) + np.exp(-((v - end + 0.005) / 0.006) ** 2))
    down = lambda u, v: 0.0026 * (1 - smoothstep(0.011, 0.0125, np.abs(k.off(u, v, front)))) * smoothstep(eye - 0.07, eye - 0.065, v)

    def dark(u, v):
        x = np.abs(k.off(u, v, front))
        slit = (np.abs(v - eye) < 0.0050) & (x > 0.013) & (x < 0.090)
        q = np.zeros_like(u)
        s = k.off(u, v, front)
        for i in range(5):
            for j in range(4):
                if (i + j) % 2 == 0:
                    for m in (-1, 1):
                        q = np.maximum(q, ((s - m * (0.026 + i * 0.011)) ** 2 + (v - (eye + 0.050 + 0.014 * j)) ** 2 < 0.0030 ** 2).astype(float))
        return 1 - np.maximum(slit, q)
    riv = [studs(k, np.linspace(0, FULL, 20, False), brow, 0.0034, 0.0022), studs(k, np.linspace(0, FULL, 18, False) + 0.1, end - 0.014, 0.0034, 0.0020), studs(k, [front - 1.05, front + 1.05, front - 1.25, front + 1.25], eye, 0.004, 0.0024)]
    g = helmet(P, "greathelm", add(dents(0.0016, 4), band, down, *riv), density=700)
    g.dark = dark
    return [g]


def sallet():
    P = forge.sallet()
    k = Around(P)
    u, eye = k.at(np.pi, 1.662)
    end = k.v[-1]
    ridge = lambda u, v: 0.0042 * np.exp(-(np.minimum(np.abs(k.off(u, v, 0)), np.abs(k.off(u, v, np.pi))) / 0.005) ** 2) * (1 - smoothstep(end - 0.05, end - 0.03, v))
    edge = lambda u, v: 0.0030 * np.exp(-((v - end + 0.004) / 0.0045) ** 2)
    lip = lambda u, v: 0.0040 * np.exp(-((v - eye - 0.010) / 0.004) ** 2) * (1 - smoothstep(0.085, 0.10, np.abs(k.off(u, v, np.pi)))) + 0.0030 * np.exp(-((v - eye + 0.009) / 0.003) ** 2) * (1 - smoothstep(0.085, 0.10, np.abs(k.off(u, v, np.pi))))
    g = helmet(P, "sallet", add(dents(0.0012, 5), ridge, edge, lip, studs(k, np.linspace(0, FULL, 12, False) + 0.26, eye - 0.035, 0.0036, 0.0022)), density=700)
    g.dark = lambda u, v: 1 - ((np.abs(v - eye) < 0.0050) & (np.abs(k.off(u, v, np.pi)) < 0.082)).astype(float)
    return [g]


def straw():
    P = forge.straw()
    k = Around(P)

    def plait(u, v):
        s = v / 0.011
        return 0.0022 * np.abs(np.sin(np.pi * s)) ** 0.5 + 0.0010 * np.sin(k.angle(u) * 90 + np.floor(s) * 1.9)
    top = helmet(P, "straw", plait, tile="straw", slot="straw", density=520)
    n = P.shape[0] // 2 + 1
    under = P[n:][::-1] - np.array([0, 0.003, 0])
    return [top, helmet(under, "straw_under", None, tile="straw", slot="straw", density=260, out=-limbs.outward(P) if False else None)]


def felt(tall=0.165, slot="hood", name="feltcap"):
    """a soft felt cap, its edge turned up and its crown fallen to one side"""
    P = forge.cap(tall, 0.104, -0.026)
    y = np.clip((P[..., 1] - 1.715) / 0.115, 0, 1)
    mid = np.array([SKULL[0], 0, SKULL[2]])
    P[..., [0, 2]] = mid[[0, 2]] + (P[..., [0, 2]] - mid[[0, 2]]) * (1 - 0.30 * y[..., None] ** 1.6)
    P[..., 0] += 0.052 * y ** 1.9
    P[..., 2] -= 0.030 * y ** 1.7
    P[..., 1] -= 0.030 * y ** 2.2
    k = Around(P)
    end = k.v[-1]

    def h(u, v):
        slump = 0.014 * (noise_at(u, v, 0.40, 6, 731, 3) - 0.5) + 0.005 * np.sin(v * 95 + 5 * noise_at(u, v, 0.5, 3, 733, 2)) * smoothstep(0.02, 0.05, v) * (1 - smoothstep(end - 0.09, end - 0.05, v))
        turn = 0.0085 * smoothstep(end - 0.046, end - 0.040, v) + 0.004 * np.exp(-((v - end + 0.041) / 0.005) ** 2) + 0.003 * (noise_at(u, v, 0.3, 7, 735, 2) - 0.5) * smoothstep(end - 0.05, end - 0.04, v)
        return slump * (1 - smoothstep(end - 0.05, end - 0.03, v)) + turn
    return [helmet(P, name, h, tile="wool", slot=slot, part="helmet", density=520)]


def linencap(name="linencap", slot="linen"):
    """the close cap tied under the chin that nearly everyone wore"""
    P = forge.cap(0.112, 0.1005, -0.062)
    P = clear_skull(P, 0.004)
    k = Around(P)
    seam = lambda u, v: 0.0016 * np.exp(-(np.abs(k.off(u, v, np.pi)) / 0.003) ** 2) + 0.0014 * np.exp(-((v - k.v[-1] + 0.006) / 0.003) ** 2)
    g = helmet(P, name, add(seam), tile="linen", slot=slot, part="hood", density=520)
    g.crease = 0.35
    # two tapes to a knot under the jaw
    out = [g]
    tree = hair.head_tree("lean")
    for s in (-1, 1):
        a = np.array([s * 0.080, 1.612, 0.052])
        b = np.array([s * 0.004, 1.520, 0.098])
        pts = []
        for t in np.linspace(0, 1, 9):
            p = a + (b - a) * t
            at, n, _, _ = tree.find_nearest(Vector(p), 0.2)
            q = np.array(at) + np.array(n) * 0.004
            pts.append(q)
        T = arms.along(np.array(pts), [(0.0045, 0.0012)] * 9, 6, up=(0, 1, 0.3))
        W = follow(T, ["head", "neck"])
        out.append(Grid("tape%d" % s, T, out=limbs.outward(T), W=W, tile="linen", slot=slot, part="hood", density=300, steps=((1, 1), (4, 2), (8, 6)), seams=False))
    return out


def headband(slot="team"):
    a = np.linspace(0, FULL, 41)
    th = np.radians(np.interp(np.abs(np.angle(np.exp(1j * a))), [0, 1.5, np.pi], [96, 86, 70]))
    rows = [(-0.10, 0.004), (-0.085, 0.016), (0.0, 0.018), (0.085, 0.016), (0.10, 0.004)]
    P = np.zeros((5, 41, 3))
    for r, (d, o) in enumerate(rows):
        for c in range(41):
            x, w = hair.reach_all(a[c], th[c] + d)
            P[r, c] = SKULL + w * (x + o)
    P[:, :-1] = nd.gaussian_filter1d(P[:, :-1], 1.0, axis=1, mode="wrap")
    P[:, -1] = P[:, 0]
    g = helmet(P, "headband", None, tile="linen", slot=slot, part="hood", density=420, steps=((1, 1), (2, 3), (4, 8)))
    g.crease = 0.4
    return [g]


def hoods():
    """wool hood, and a mail one with a shorter bib"""
    h = hood("hood", tile="wool", slot="hood", crease=0.7)
    m = hood("coif", tile="mail", slot="steel", crease=0.2, start=dict(rows=(16, 8, 18), cols=48))
    # the bibs fall to the collar bones and no further, so the coat with his lord's arms shows
    wool, neck = cut_rows(h, 0, h.R - 3), m.neck
    top, bib = cut_rows(m, 0, neck + 1), cut_rows(m, neck, m.R - 8)
    # rings do not stretch: the bib is mail that would lie flat
    bib.flat, bib.turn, bib.seams, top.seams = wear.unrolled(bib.P), True, False, False
    for g in (wool, bib):
        end = smoothstep(g.R - 7, g.R - 1, np.arange(g.R))[:, None, None]
        g.P = g.P + g.N * end * 0.004
    return wool, [top, bib]


def cut_rows(g, a, b):
    from wear import rows_of
    return rows_of(g, a, b)
