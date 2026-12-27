"""Steel and hide shaped to the body: plates for the limbs, gloves, and what hangs off a belt or a back."""
import numpy as np
from mathutils import Vector
from scipy import ndimage as nd

import arms
import clothes
import flesh
import human
import limbs
import rig
import tailor
from forge import smoothstep
from grid import Grid, noise_at
from wear import add, follow, hem, stiff

B = rig.B
FULL = 2 * np.pi


def rolled(at, wide=0.004, high=0.0022, side=1):
    """a turned edge, and a line beside it"""
    return lambda u, v: high * np.exp(-((v - at) / wide) ** 2) - 0.0006 * np.exp(-((v - at - side * 0.010) / 0.0016) ** 2)


def lames(pitch=0.030, high=0.0032):
    """overlapping strips"""
    def h(u, v):
        s = v / pitch - np.floor(v / pitch)
        return high * s - 0.0014 * np.exp(-((s - 0.0) / 0.05) ** 2)
    return h


def studs(pitch_u, pitch_v, r=0.0042, high=0.0024, shift=0.5):
    def h(u, v):
        row = np.floor(v / pitch_v + 0.5)
        x = u / pitch_u + shift * (row % 2)
        dx = (x - np.round(x)) * pitch_u
        dy = v - row * pitch_v
        return high * np.sqrt(np.clip(1 - (dx * dx + dy * dy) / (r * r), 0, 1))
    return h


def sleeve_of(side, start, end, pad, rows=16, cols=24, name="vambrace", tile="steel", slot="steel", relief=None, bulge=None, joints=None, soft=(1.0, 1.0), density=560, steps=((1, 2), (3, 4), (6, 8)), cut=None, tone=0.5):
    """a tube round part of an arm; cut: (from, to) fraction of the way round, leaving the inside of the arm open"""
    P, _ = limbs.arm(side, start=start, end=end, rows=rows, cols=cols, pad=pad, soft=soft)
    if bulge is not None:
        mid = P[:, :-1].mean(1, keepdims=True)
        t = np.linspace(0, 1, rows)[:, None, None]
        a = np.linspace(0, FULL, cols + 1)[None, :, None]
        P = mid + (P - mid) * bulge(t, a)
    if cut:
        c = np.arange(cols + 1) / cols
        P = P[:, (c >= cut[0] - 1e-6) & (c <= cut[1] + 1e-6)]
    s = "l" if side > 0 else "r"
    W = follow(P, joints or ["upperarm_" + s, "forearm_" + s])
    return Grid("%s_%s" % (name, s), P, out=limbs.outward(P) if not cut else side_out(P, side), W=W, relief=relief, tile=tile, slot=slot, density=density, steps=steps, seams=False, tone=tone)


def side_out(P, side=1):
    """+1 when d(col) x d(row) points away from the body part's own middle"""
    du, dv = np.gradient(P, axis=1), np.gradient(P, axis=0)
    mid = P.mean((0, 1))
    return 1 if (np.cross(du, dv) * (P - mid)).sum() > 0 else -1


def leg_plate(side, top, bottom, pad, rows=16, cols=32, front=0.36, name="greave", relief=None, bulge=None, joints=None, density=560, steps=((1, 2), (3, 4), (6, 8)), soft=(1.2, 1.2), stiff_to=None):
    """part of a tube round a leg; front: how much of the way round it covers from the shin outwards, 0.5 is all of it"""
    P, _ = limbs.leg(side, top=top, bottom=bottom, rows=rows, cols=cols, pad=pad, soft=soft)
    if bulge is not None:
        mid = P[:, :-1].mean(1, keepdims=True)
        t = np.linspace(0, 1, rows)[:, None, None]
        a = np.linspace(0, FULL, cols + 1)[None, :, None]
        P = mid + (P - mid) * bulge(t, a)
    if front < 0.5:
        c = np.arange(cols + 1) / cols
        P = P[:, np.abs(c - 0.5) <= front + 1e-6]
    s = "l" if side > 0 else "r"
    W = stiff(P, stiff_to + "_" + s) if stiff_to else follow(P, joints or ["thigh_" + s, "shin_" + s])
    return Grid("%s_%s" % (name, s), P, out=side_out(P) if front < 0.5 else limbs.outward(P), W=W, relief=relief, tile="steel", slot="steel", density=density, steps=steps, seams=False)


def knee_cup(t, a):
    fwd = np.cos(a - np.pi) * 0.5 + 0.5                       # 1 in front
    return 1.06 + (0.16 * np.sin(np.pi * t) ** 1.4) * fwd ** 2 + 0.03 * np.sin(np.pi * t)


def poleyns():
    return [leg_plate(s, 0.575, 0.435, 0.013, rows=13, front=0.30, name="poleyn", relief=add(rolled(0.0), lames(0.046, 0.0022)), bulge=knee_cup) for s in (1, -1)]


def greaves(front=0.5):
    return [leg_plate(s, 0.455, 0.085, 0.009, rows=18, front=front, name="greave", relief=add(rolled(0.0), rolled(0.36, side=-1)), stiff_to="shin",
                      bulge=lambda t, a: 1.0 + 0.05 * np.exp(-((a - np.pi) / 0.35) ** 2)) for s in (1, -1)]


def cuisses():
    return [leg_plate(s, 0.86, 0.565, 0.014, rows=15, front=0.36, name="cuisse", relief=add(rolled(0.0), rolled(0.29, side=-1)), stiff_to="thigh") for s in (1, -1)]


def sabatons():
    out = []
    for s in (1, -1):
        P = limbs.foot(s, shaft=0.05, pad=0.011, point=0.030)
        q = "l" if s > 0 else "r"
        out.append(Grid("sabaton_" + q, P, out=1, W=follow(P, ["shin_" + q, "foot_" + q]), relief=lames(0.026, 0.0030), tile="steel", slot="steel", crease=0.0, density=520, steps=((1, 2), (2, 4), (5, 8)), seams=False))
    return out


def boots(shaft=0.30, slot="shoe"):
    out = []
    for s in (1, -1):
        P = limbs.foot(s, shaft=shaft, pad=0.009, rows=(15, 9, 20))
        q = "l" if s > 0 else "r"

        def h(u, v):
            slump = 0.0030 * np.sin(v * FULL / 0.034 + 7 * noise_at(u, v, 0.4, 4, 611)) * np.exp(-((v - (shaft - 0.03)) / 0.07) ** 2)
            return slump + 0.0018 * (1 - smoothstep(0.012, 0.016, v))
        out.append(Grid("boot_" + q, P, out=1, W=follow(P, ["shin_" + q, "foot_" + q]), relief=h, tile="leather", slot=slot, crease=0.6, density=560, steps=((1, 2), (2, 4), (6, 8)), seams=True))
    return out


def vambraces(tile="steel", slot="steel", start=0.60, end=0.97, pad=0.012, relief=None):
    flare = lambda t, a: 1.0 + 0.10 * (1 - t) ** 3 + 0.03 * t ** 6
    return [sleeve_of(s, start, end, pad, rows=14, name="vambrace", tile=tile, slot=slot, bulge=flare, relief=relief or add(rolled(0.0), rolled(0.19, side=-1)), joints=["forearm_" + ("l" if s > 0 else "r")]) for s in (1, -1)]


def bracer(side=1):
    lace = lambda u, v: -0.0016 * np.exp(-((np.abs(u) - 0.10) / 0.004) ** 2) + 0.0010 * np.sin(v * FULL / 0.02) * np.exp(-((np.abs(u) - 0.10) / 0.01) ** 2)
    return [sleeve_of(side, 0.62, 0.90, 0.012, rows=10, name="bracer", tile="leather", slot="leather", relief=lace, joints=["forearm_" + ("l" if side > 0 else "r")])]


def rerebraces():
    return [sleeve_of(s, 0.22, 0.44, 0.017, rows=9, name="rerebrace", relief=add(rolled(0.0), rolled(0.11, side=-1)), joints=["upperarm_" + ("l" if s > 0 else "r")]) for s in (1, -1)]


def couters():
    cup = lambda t, a: 1.05 + 0.20 * np.sin(np.pi * t) ** 1.5 * (0.5 + 0.5 * np.cos(a - np.pi * 0.55)) ** 1.5
    return [sleeve_of(s, 0.42, 0.61, 0.016, rows=11, name="couter", relief=add(rolled(0.0), lames(0.042, 0.0018)), bulge=cup) for s in (1, -1)]


def pauldrons(slot="steel", tile="steel", pad=0.022, relief=None):
    """domes over the points of the shoulders, in overlapping strips"""
    out = []
    v, f = clothes.body()
    b = rig.bind(v)
    tree = limbs.body_tree(0.012)
    for side in (1, -1):
        s = "l" if side > 0 else "r"
        sh, R = b["upperarm_" + s]
        down = -R[:, 1]
        rows, cols = 13, 20
        a = np.linspace(-1.75, 1.75, cols + 1)                # front to back over the top of the arm
        P = np.zeros((rows, cols + 1, 3))
        outer = np.cross(np.array([0, 0, 1.0]), down) * -side
        outer /= np.linalg.norm(outer)
        for r, t in enumerate(np.linspace(0, 1, rows)):
            c0 = sh - down * 0.055 + down * 0.185 * t
            for c, k in enumerate(a):
                d = outer * np.cos(k) + np.array([0, 0, 1.0]) * np.sin(k)
                hit = tree.ray_cast(Vector(c0 + d * 0.25), Vector(-d), 0.25)
                rad = 0.25 - hit[3] if hit[0] is not None else 0.05
                rad = min(rad, 0.105)
                P[r, c] = c0 + d * (rad + pad + 0.010 * np.sin(np.pi * min(t * 1.2, 1)))
        P = nd.gaussian_filter(P, (1.4, 1.4, 0), mode="nearest")
        W = follow(P, ["shoulder_" + s, "upperarm_" + s, "chest"])
        W = nd.gaussian_filter(W, (2, 3, 0), mode="nearest")
        W /= W.sum(2, keepdims=True)
        g = Grid("pauldron_" + s, P, out=1, W=W, relief=relief or add(rolled(0.0), lames(0.045, 0.0030)), tile=tile, slot=slot, density=520, steps=((1, 1), (3, 3), (6, 5)), seams=False)
        if (g.N * (P - sh)).sum() < 0:
            g.out = -1
            g.N = g.normals(P)
        out.append(g)
    return out


class Glove(flesh.Flesh):
    """a hand in leather or steel"""

    def __init__(self, name, v, faces, box, density, by=0.0035, tile="leather", slot="leather"):
        super().__init__(name, v, faces, box, density, "body", tile=tile, slot=slot)
        self.v = self.v + self.n * by

    def mesh(self):
        m = super().mesh()
        m["uv2"] = m["uv2"] * 0.45
        m["lift"] = 1.0                        # his hand still has to close round things
        return m


def gloves(tile="leather", slot="leather", by=0.0035, density=420):
    v, _ = clothes.body()
    out = []
    for s in "lr":
        fs = flesh.HANDS[s]
        hand = [k for k in fs if human.VT[human.FUV[k]][:, 1].mean() < 0.3]
        uv = np.concatenate([human.VT[human.FUV[k]] for k in hand])
        a, b = uv.min(0) - 0.004, uv.max(0) + 0.004
        out.append(Glove("glove_" + s, v, hand, (a[0], a[1], b[0], b[1]), density, by, tile, slot))
    return out


def cuffs(tile="leather", slot="leather"):
    """the wide cuff of a glove, over the sleeve"""
    flare = lambda t, a: 1.30 - 0.26 * smoothstep(0.0, 0.8, t)
    return [sleeve_of(s, 0.80, 1.03, 0.010, rows=9, name="cuff", tile=tile, slot=slot, bulge=flare, relief=rolled(0.0, 0.005), joints=["forearm_" + ("l" if s > 0 else "r"), "hand_" + ("l" if s > 0 else "r")]) for s in (1, -1)]


# ---------------------------------------------------------------- fur, hides and mantles
def mantle(name="fur", tile="fur", slot="hood", low=0.20, pad=0.030, crease=0.0, ragged=0.030, seed=5, relief=None, over="gambeson", spread=1.02):
    """round the neck and over the shoulders"""
    inner = clothes.draped(over), clothes.net_of(over).quads
    tree = tailor.tree(*inner)
    skin = limbs.body_tree()
    rows, cols = 15, 48
    ang = np.linspace(0, FULL, cols + 1)
    rng = np.random.default_rng(seed)
    rag = nd.gaussian_filter1d(rng.normal(size=cols), 0.6, mode="wrap")
    rag = np.r_[rag, rag[0]] * ragged
    top = np.array([0, 1.560, 0.020])
    P = np.zeros((rows, cols + 1, 3))
    for c, a in enumerate(ang):
        flat = np.array([-np.sin(a), 0, np.cos(a)])            # column 0 in front
        reach = 0.068
        for r, t in enumerate(np.linspace(0, 1, rows)):
            k = 0.35 + (spread - 0.35) * smoothstep(0, 0.7, t)
            d = flat * np.cos(k) + np.array([0, -1, 0]) * np.sin(k)
            want = reach + (low + rag[c] - reach + 0.10 * abs(np.sin(a))) * t
            p = top + d * want + np.array([0, 0.012 * (1 - t), 0])
            for tr in (tree, skin):
                at, n, _, _ = tr.find_nearest(Vector(p), 0.25)
                if at is not None:
                    off = (Vector(p) - at).dot(n)
                    if off < pad:
                        p = p + np.array(n) * (pad - off)
            P[r, c] = p
    P[:, :-1] = nd.gaussian_filter(P[:, :-1], (0.9, 0.9, 0), mode=("nearest", "wrap", "nearest"))
    P[:, -1] = P[:, 0]
    W = follow(P, ["chest", "neck", "shoulder_l", "shoulder_r", "upperarm_l", "upperarm_r"])
    W = nd.gaussian_filter(W, (1.5, 2, 0), mode=("nearest", "wrap", "nearest"))
    W /= W.sum(2, keepdims=True)
    return Grid(name, P, out=limbs.outward(P), W=W, relief=relief, tile=tile, slot=slot, crease=crease, density=560, steps=((1, 1), (2, 3), (5, 6)), seams=False)


def tufts(seed=7, high=0.010, size=0.040):
    def h(u, v):
        a = noise_at(u, v, 0.45, 9, 621 + seed, 3)
        w = np.abs(np.sin(np.pi * (v + 0.05 * a) / size)) ** 0.6
        return high * (0.5 * w + a - 0.7)
    return h


def cloak(hem_y=0.42, wide=1.52, slot="team", name="cloak", tile="wool", folds=7, seed=11, flare=0.11):
    """a half circle of wool from the shoulders down the back, already falling in folds"""
    rows, cols = 30, 52
    skin = tailor.tree(clothes.draped("gambeson"), clothes.net_of("gambeson").quads)
    a = np.linspace(-wide, wide, cols + 1)
    P = np.zeros((rows, cols + 1, 3))
    for r, t in enumerate(np.linspace(0, 1, rows)):
        y = 1.545 + (hem_y - 1.545) * t ** 1.05
        k = smoothstep(0, 0.16, t)
        for c, q in enumerate(a):
            d = np.array([np.sin(q), 0, -np.cos(q)])
            out = 0.085 + (0.215 - 0.085) * k
            deep = 0.085 + (0.150 - 0.085) * k
            rad = 1 / np.sqrt((d[0] / out) ** 2 + (d[2] / deep) ** 2)
            rad += flare * smoothstep(0.12, 1, t) * (0.55 + 0.45 * np.cos(q))
            f = np.cos(folds * q + 0.9 * np.sin(2.3 * q + seed) + 0.7 * t) + 0.35 * np.cos(2.7 * folds * q + 1.3)
            rad += (0.004 + 0.030 * smoothstep(0.10, 0.9, t)) * f
            yy = y - 0.030 * k * (1 - np.cos(q)) * 0 + 0.0
            P[r, c] = np.array([0, yy, 0.012]) + d * rad
        # over the shoulders it follows them
    for r in range(rows):
        for c in range(cols + 1):
            at, n, _, _ = skin.find_nearest(Vector(P[r, c]), 0.2)
            if at is not None:
                off = (Vector(P[r, c]) - at).dot(n)
                if off < 0.014:
                    P[r, c] += np.array(n) * (0.014 - off)
    P = nd.gaussian_filter(P, (0.8, 0.5, 0), mode="nearest")
    W = np.zeros(P.shape[:2] + (len(rig.BONES),))
    y = P[..., 1]
    chest = smoothstep(0.95, 1.25, y)
    leg = (1 - smoothstep(0.50, 1.0, y)) * 0.45
    left = smoothstep(-0.12, 0.12, P[..., 0])
    W[..., B["chest"]] = chest
    W[..., B["pelvis"]] = (1 - chest) * (1 - leg)
    W[..., B["thigh_l"]] = (1 - chest) * leg * left
    W[..., B["thigh_r"]] = (1 - chest) * leg * (1 - left)
    up = follow(P[:6], ["chest", "shoulder_l", "shoulder_r", "neck", "upperarm_l", "upperarm_r"])
    k = np.linspace(1, 0, 6)[:, None, None]
    W[:6] = up * k + W[:6] * (1 - k)
    g = Grid(name, P, out=1, W=W, relief=add(hem(1.12, -1)), tile=tile, slot=slot, crease=0.6, density=330, steps=((1, 1), (3, 3), (7, 6)), seams=True)
    if (g.N * (P - np.array([0, 1.0, 0.0])) * [1, 0, 1]).sum() < 0:
        g.out = -1
        g.N = g.normals(P)
    g.sway = np.repeat(np.linspace(0, 1, rows)[:, None] ** 2, cols + 1, 1) * 0.6
    return g


def apron(over="tunic", top=1.34, bottom=0.56, wide=1.05, slot="leather", tile="leather", name="apron", off=0.012):
    """a bib and skirt down the front"""
    v, q = clothes.draped(over), clothes.net_of(over).quads
    P0, Q0 = clothes.solid(v, q, low=bottom - 0.02, high=1.30, off=0.0)
    trees = [tailor.tree(P0, Q0), tailor.tree(v, q)]
    rows, cols = 30, 26
    P = np.zeros((rows, cols + 1, 3))
    for r, t in enumerate(np.linspace(0, 1, rows)):
        y = top + (bottom - top) * t
        w = wide * (0.42 + 0.58 * smoothstep(0.22, 0.42, t))
        for c, a in enumerate(np.linspace(-w, w, cols + 1)):
            d = np.array([np.sin(a), 0, np.cos(a)])
            best = 0.0
            for tr in trees:
                hit = tr.ray_cast(Vector(d * 0.7 + [0, y, 0]), Vector(-d), 0.7)
                if hit[0] is not None:
                    best = max(best, 0.7 - hit[3])
            P[r, c] = np.array([0, y, 0]) + d * (best + off)
    P = nd.gaussian_filter(P, (1.6, 1.2, 0), mode="nearest")
    from wear import skirts
    W = follow(P, ["pelvis", "spine", "chest"])
    W = skirts(P, W)
    return Grid(name, P, out=1 if np.cross(P[5, 6] - P[5, 5], P[6, 5] - P[5, 5])[2] > 0 else -1, W=W, relief=add(hem(0.76, -1)), tile=tile, slot=slot, crease=0.8, density=520, steps=((1, 1), (3, 3), (7, 6)))


# ---------------------------------------------------------------- hung from the belt or the back
def rigid(name, P, at, joints=(("pelvis", 1.0),), **k):
    g = arms.solid(name, P, "weapon", **k)
    g.P = g.P + np.array(at) if at is not None else g.P
    W = np.zeros(g.P.shape[:2] + (len(rig.BONES),))
    for n, x in joints:
        W[..., B[n]] = x
    g.W = W
    g.part = "gear"
    g.N = g.normals(g.P)
    return g


HIP = (("pelvis", 0.6), ("spine", 0.4))


def laid(P, frm, to, up=(0, 0, 1)):
    """takes a thing that points along +Z and lays it from one place to another"""
    frm, to = np.array(frm, float), np.array(to, float)
    d = (to - frm) / np.linalg.norm(to - frm)
    x = np.cross(np.array(up, float), d)
    x /= np.linalg.norm(x)
    y = np.cross(d, x)
    return frm + P[..., :1] * x + P[..., 1:2] * y + P[..., 2:3] * d


def scabbard(length=0.80, side=1):
    """on the left hip, hilt forward, point trailing. The sword itself is in his hand"""
    t = np.linspace(0, 1, 12)
    P = np.array([np.concatenate([arms.ring(12, 0.029 * (1 - 0.30 * k), 0.0095, 0.25), np.full((13, 1), k * length)], 1) for k in t])
    P = np.concatenate([P[:1] * [0, 0, 1], P, P[-1:] * [0, 0, 1] + [0, 0, 0.012]], 0)
    a, b = (side * 0.225, 1.005, 0.095), (side * 0.300, 0.42, -0.360)
    body = rigid("scabbard", laid(P, a, b, (1, 0, 0)), None, HIP, tile="leather", slot="leather", relief=arms.wrap(0.05, 0.0010), density=420, steps=((1, 1), (3, 3), (12, 4)))
    q = arms.turned([(length - 0.055, 0.019), (length - 0.055, 0.024), (length + 0.012, 0.018), (length + 0.028, 0.002)], "z", 10) * [1.05, 0.55, 1]
    chape = rigid("chape", laid(q, a, b, (1, 0, 0)), None, HIP, tile="steel", slot="trim", density=300, steps=((1, 1), (3, 2), (3, 5)))
    s = []
    for k, z in enumerate((0.03, 0.17)):
        lo = laid(np.array([[[0, 0, z]]]), a, b, (1, 0, 0))[0, 0]
        hi = np.array([side * 0.165, 1.035, 0.115 - 0.20 * k])
        w = np.linspace(0, 1, 5)[:, None]
        line = lo + (hi - lo) * w + np.array([side * 0.010, 0, 0]) * np.sin(np.pi * w)
        s.append(rigid("frog%d" % k, arms.along(line, [(0.0024, 0.009)] * 5, 6, up=(side, 0, 0.2)), None, HIP, tile="leather", slot="leather", density=200, steps=((1, 1), (2, 2), (4, 3))))
    return [body, chape] + s


def pouch(at=(0.165, 0.955, 0.120), size=(0.050, 0.060, 0.026), yaw=0.75, name="pouch", slot="leather"):
    t = np.linspace(-1, 1, 13)
    P = []
    for k in t:
        fat = np.sqrt(max(0, 1 - abs(k) ** 2.6))
        q = arms.ring(14, size[0] * (0.82 + 0.18 * -k) * max(fat, 0.02), size[2] * max(fat, 0.02) * (1.15 if k < 0.2 else 0.9), 0.3)
        P.append(np.stack([q[:, 0], np.full(15, k * size[1]), q[:, 1]], 1))
    P = np.array(P)[::-1]
    c, s = np.cos(yaw), np.sin(yaw)
    P = np.stack([P[..., 0] * c + P[..., 2] * s, P[..., 1], -P[..., 0] * s + P[..., 2] * c], 2)

    def h(u, v):
        flap = 0.0030 * (1 - smoothstep(0.062, 0.066, v))
        return flap + 0.002 * (noise_at(u, v, 0.2, 5, 631) - 0.5)
    return rigid(name, P, at, HIP, tile="leather", slot=slot, relief=h, density=520, steps=((1, 1), (2, 2), (6, 5)), crease=0.4)


def dagger(side=-1):
    a, b = (side * 0.180, 1.00, 0.120), (side * 0.215, 0.72, 0.085)
    t = np.linspace(0, 1, 7)
    P = np.array([np.stack([arms.ring(8, 0.009, 0.017 * (1 - 0.6 * k))[:, 0], arms.ring(8, 0.009, 0.017 * (1 - 0.6 * k))[:, 1], np.full(9, k * 0.25)], 1) for k in t])
    P = np.concatenate([P, P[-1:] * [0, 0, 1]], 0)
    sheath = rigid("sheath", laid(P, a, b, (1, 0, 0)), None, HIP, tile="leather", slot="leather", density=360, steps=((1, 1), (3, 2), (7, 4)))
    r = [(-0.125, 0.002), (-0.122, 0.016), (-0.108, 0.016), (-0.10, 0.010), (-0.05, 0.012), (-0.012, 0.010), (-0.010, 0.020), (0.0, 0.020), (0.0, 0.004)]
    hilt = rigid("hilt", laid(arms.turned(r, "z", 8), a, b, (1, 0, 0)), None, HIP, tile="wood", slot="wood", density=300, steps=((1, 1), (2, 2), (8, 4)))
    return [sheath, hilt]


def arrow(name, foot, tip, joints, bolt=False):
    """only the end that shows: a shaft with three feathers"""
    foot, tip = np.array(foot, float), np.array(tip, float)
    L = np.linalg.norm(tip - foot)
    out = [rigid(name, laid(arms.along_z([(0, 0.0036, 0.0036), (L, 0.0036, 0.0036), (L, 0.0004, 0.0004)], 5), foot, tip, (1, 0, 0.3)), None, joints, tile="wood", slot="wood", density=120, steps=((1, 1), (2, 1), (2, 2)))]
    for k in range(3):
        a = k * FULL / 3 + 0.4
        z = np.linspace(L - 0.115, L - 0.012, 6)
        high = 0.013 * np.sin(np.pi * np.linspace(0.12, 0.92, 6)) ** 0.7
        d = np.array([np.cos(a), np.sin(a), 0])
        P = np.stack([np.stack([d * 0.003 + [0, 0, q] for q in z]), np.stack([d * (0.003 + h) + [0, 0, q - 0.006] for q, h in zip(z, high)])], 1)
        out.append(rigid("%s_f%d" % (name, k), laid(P, foot, tip, (1, 0, 0.3)), None, joints, tile="hair", slot="linen", density=300, steps=((1, 1), (5, 1), (5, 1)), out=1))
    return out


def quiver(back=False):
    """a bag of arrows on the right hip, or a case on the back"""
    if back:
        foot, mouth, joints = np.array([0.13, 1.02, -0.215]), np.array([-0.16, 1.50, -0.225]), (("chest", 1.0),)
    else:
        foot, mouth, joints = np.array([-0.255, 0.50, -0.115]), np.array([-0.215, 1.02, 0.030]), HIP
    L = np.linalg.norm(mouth - foot)
    t = np.linspace(0, 1, 12)
    r = 0.040 + 0.016 * t
    P = arms.along_z([(0, 0.001, 0.001)] + [(k * L, a, a * 0.8) for k, a in zip(t, r)] + [(L - 0.002, r[-1] - 0.004, (r[-1] - 0.004) * 0.8), (L - 0.10, r[-1] - 0.006, (r[-1] - 0.006) * 0.8)], 14)
    bag = rigid("quiver", laid(P, foot, mouth, (1, 0, 0)), None, joints, tile="leather", slot="leather", relief=add(arms.wrap(0.14, 0.003), lambda u, v: 0.003 * (noise_at(u, v, 0.3, 5, 641) - 0.5)), crease=0.8, density=420, steps=((1, 1), (3, 2), (13, 3)))
    d = (mouth - foot) / L
    x = np.cross([0, 0, 1.0], d)
    x /= np.linalg.norm(x)
    y = np.cross(d, x)
    out = [bag]
    rng = np.random.default_rng(3)
    for k in range(8):
        a, q = rng.uniform(0, FULL), 0.030 * np.sqrt(rng.uniform(0, 1))
        o = x * np.cos(a) * q + y * np.sin(a) * q * 0.8
        lean = (x * np.cos(a) + y * np.sin(a)) * 0.018
        out += arrow("arrow%d" % k, mouth + o - d * 0.08, mouth + o + lean + d * (0.17 + 0.02 * rng.uniform(-1, 1)), joints)
    return out


def baldric(over="gambeson", side=1, name="baldric", slot="leather", wide=0.030, off=0.006):
    """a strap from one shoulder to the other hip"""
    tree = tailor.tree(clothes.draped(over), clothes.net_of(over).quads)
    n = 60
    a = np.linspace(0, FULL, n + 1)
    mid = np.array([0, 1.27, 0.0])
    ax = np.array([side * 0.165, 0.215, 0.0])                     # from the middle up to the shoulder
    P = np.zeros((4, n + 1, 3))
    for c, q in enumerate(a):
        d = ax / np.linalg.norm(ax) * np.cos(q) + np.array([0, 0, 1.0]) * np.sin(q)
        o = mid + d * 0.5
        hit = tree.ray_cast(Vector(o), Vector(-d), 0.5)
        P[:, c] = (np.array(hit[0]) if hit[0] is not None else mid + d * 0.14) + d * off
    line = P[0].copy()
    line[:-1] = nd.gaussian_filter1d(line[:-1], 1.2, axis=0, mode="wrap")
    line[-1] = line[0]
    across = np.cross(np.gradient(line, axis=0), line - mid)
    across /= np.linalg.norm(across, axis=1, keepdims=True)
    outw = np.cross(across, np.gradient(line, axis=0))
    outw /= np.linalg.norm(outw, axis=1, keepdims=True)
    if (outw * (line - mid)).sum() < 0:
        outw = -outw
    for r, (w, h) in enumerate(((-0.5, -0.004), (-0.42, 0.0), (0.42, 0.0), (0.5, -0.004))):
        P[r] = line + across * w * wide + outw * h
    W = follow(P, ["pelvis", "spine", "chest"])
    g = Grid(name, P, out=1, W=W, relief=None, tile="leather", slot=slot, density=420, steps=((1, 1), (1, 3), (3, 6)), seams=False)
    if (g.N * (P - mid)).sum() < 0:
        g.out = -1
        g.N = g.normals(P)
    return g


def rope_coil(at=(-0.215, 0.93, 0.02), r=0.085, turns=4):
    out = []
    for k in range(turns):
        a = np.linspace(0, FULL, 21)
        line = np.stack([np.full(21, -0.010 * k) + 0.004 * np.sin(3 * a + k), np.cos(a) * (r * 1.25 + 0.006 * (k % 2)) - 0.04, np.sin(a) * (r + 0.004 * k)], 1)
        line[-1] = line[0]
        P = arms.along(line, [(0.0068, 0.0068)] * 21, 6, up=(1, 0, 0))
        P[-1] = P[0]
        out.append(rigid("coil%d" % k, P, at, HIP, tile="linen", slot="linen", relief=arms.wrap(0.012, 0.0014), density=300, steps=((1, 1), (2, 2), (4, 3))))
    return out
