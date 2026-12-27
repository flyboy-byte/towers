"""Hair and beards: thick shells grown off the skull, combed by their relief."""
import numpy as np
from mathutils import Vector
from scipy import ndimage as nd

import clothes
import limbs
import rig
from forge import SKULL, smoothstep
from grid import Grid, noise_at

FULL = 2 * np.pi
_heads = {}


def head_tree(face):
    import flesh
    import tailor
    if face not in _heads:
        _, f = clothes.body()
        _heads[face] = tailor.tree(flesh.man(face), f)
    return _heads[face]


def reach(tree, a, th, far=0.4, centre=SKULL):
    d = np.array([-np.sin(a) * np.sin(th), np.cos(th), -np.cos(a) * np.sin(th)])
    # from outside in, so nothing inside the head can stop it
    hit = tree.ray_cast(Vector(centre + d * far), Vector(-d), far)
    return (far - hit[3]) if hit[0] is not None else 0.09, d


def reach_all(a, th):
    """past every face we have, so one head of hair fits them all"""
    import flesh
    got = [reach(head_tree(f), a, th) for f in flesh.FACES]
    return max(g[0] for g in got), got[0][1]


def around(a, back, ear, burn, front):
    """how far down the hair comes, as an angle from the crown, by direction (0 back, pi front)"""
    x = np.abs(np.angle(np.exp(1j * a)))             # 0 back .. pi front
    return np.interp(x, [0, 0.6, 1.25, 1.55, 1.85, 2.15, 2.5, np.pi], np.radians([back, back - 6, ear + 22, ear, burn, (burn + front) / 2 - 4, front + 3, front]))


def locks(size, high, seed, parting=0.0):
    """combed strands gathered into locks"""
    def h(u, v):
        bend = 0.05 * (noise_at(u, v, 0.5, 5, 500 + seed, 2) - 0.5)
        k = (u + bend) / size
        big = np.abs(np.sin(np.pi * k + 2.0 * noise_at(u, v * 0.3, 0.4, 6, 510 + seed, 2))) ** 0.7
        fine = noise_at(u * 6 + bend * 6, v * 0.5, 0.5, 30, 520 + seed, 3)
        return high * (big - 0.6) + high * 0.55 * (fine - 0.5)
    return h


def scalp(face="lean", pad=0.010, back=138, ear=92, burn=104, front=50, rows=18, cols=40, name="hair", fringe=0.0, messy=0.0, seed=0, tail=0.0):
    a = np.linspace(0, FULL, cols + 1)
    end = around(a, back, ear, burn, front)
    P = np.zeros((rows, cols + 1, 3))
    rng = np.random.default_rng(seed)
    tuft = nd.gaussian_filter1d(rng.normal(size=cols), 0.8, mode="wrap")
    tuft = np.r_[tuft, tuft[0]] / 0.6
    for r, t in enumerate(np.linspace(0, 1, rows)):
        for c in range(cols + 1):
            th = max(end[c] * t, 1e-3)
            d, way = reach_all(a[c], th)
            thick = pad * (0.35 + 0.65 * np.sin(np.pi * min(0.12 + t * 0.95, 1)) ** 0.5) + messy * tuft[c] * t
            P[r, c] = SKULL + way * (d + max(thick, 0.0015))
            if tail:
                k = smoothstep(0.75, 1.0, t) * (np.cos(a[c]) > -0.2)
                P[r, c] += np.array([0, -tail * k, -0.004 * k])
    P[:, :-1] = nd.gaussian_filter(P[:, :-1], (0.7, 0.8, 0), mode=("nearest", "wrap", "nearest"))
    P[:, -1] = P[:, 0]
    W = np.zeros(P.shape[:2] + (len(rig.BONES),))
    W[..., rig.B["head"]] = 1
    if tail:
        low = smoothstep(1.60, 1.50, P[..., 1])[..., None] * 0.6
        W = W * (1 - low)
        W[..., rig.B["neck"]] = low[..., 0]
    return Grid(name, P, out=limbs.outward(P), W=W, relief=locks(0.026, 0.0035 + messy, seed), tile="hair", slot="hair", part="hair", density=760, steps=((1, 2), (3, 4), (6, 8)), seams=False)


def bob(face="lean", length=0.10, pad=0.016, cols=44, name="bob", seed=1):
    """to the jaw or the shoulder: the shell leaves the skull at the ears and hangs"""
    tree = head_tree(face)
    a = np.linspace(0, FULL, cols + 1)
    end = around(a, 98, 92, 88, 46)
    rows, down = 14, 9
    P = np.zeros((rows + down, cols + 1, 3))
    x = np.abs(np.angle(np.exp(1j * a)))
    open_ = smoothstep(2.02, 2.35, x)                  # the face stays clear
    rng = np.random.default_rng(seed)
    tuft = nd.gaussian_filter1d(rng.normal(size=cols), 0.7, mode="wrap")
    tuft = np.r_[tuft, tuft[0]]
    for r, t in enumerate(np.linspace(0, 1, rows)):
        for c in range(cols + 1):
            d, way = reach_all(a[c], max(end[c] * t, 1e-3))
            P[r, c] = SKULL + way * (d + pad * (0.4 + 0.6 * min(1, t * 1.6)))
    base = P[rows - 1].copy()
    for k in range(1, down + 1):
        t = k / down
        fall = (length + 0.010 * tuft) * t * (1 - open_)
        out = base - [SKULL[0], 0, SKULL[2]]
        out[:, 1] = 0
        curl = 0.010 * np.sin(np.pi * t) - 0.016 * t * t
        P[rows - 1 + k] = base + np.stack([0 * fall, -fall, 0 * fall], 1) + out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-6) * curl
        P[rows - 1 + k] += -np.array([0, 1, 0]) * (open_ * 0.002 * k)[:, None]
    # clear of the neck and shoulders
    for r in range(rows, rows + down):
        for c in range(cols + 1):
            at, n, _, _ = tree.find_nearest(Vector(P[r, c]), 0.08)
            if at is not None:
                off = (Vector(P[r, c]) - at).dot(n)
                if off < pad * 0.8:
                    P[r, c] += np.array(n) * (pad * 0.8 - off)
    P[:, :-1] = nd.gaussian_filter(P[:, :-1], (0.8, 0.9, 0), mode=("nearest", "wrap", "nearest"))
    P[:, -1] = P[:, 0]
    W = np.zeros(P.shape[:2] + (len(rig.BONES),))
    low = smoothstep(1.62, 1.50, P[..., 1]) * 0.7
    W[..., rig.B["head"]] = 1 - low
    W[..., rig.B["neck"]] = low
    return Grid(name, P, out=limbs.outward(P), W=W, relief=locks(0.030, 0.0045, seed), tile="hair", slot="hair", part="hair", density=760, steps=((1, 2), (3, 4), (7, 8)), seams=False)


def beard(face="lean", length=0.03, pad=0.009, high=0.022, name="beard", cols=30, rows=16, seed=2, lip=True):
    """from ear to ear under the mouth; length is how far it hangs past the chin"""
    import flesh
    trees = [head_tree(f) for f in flesh.FACES]
    c0 = np.array([0, 1.590, 0.070])
    ang = np.linspace(np.radians(-98), np.radians(98), cols + 1)
    P = np.zeros((rows, cols + 1, 3))
    for c, a in enumerate(ang):
        k = abs(a) / np.radians(98)
        # its upper edge: under the lip, dipping to the corner of the mouth, then up to the ear
        top_y = np.interp(k, [0, 0.16, 0.24, 0.45, 0.75, 1.0], [1.578, 1.580, 1.592 + high * 0.3, 1.585 + high * 0.6, 1.600 + high, 1.640])
        for r in range(rows):
            t = r / (rows - 1)
            y = top_y - t * (top_y - 1.530 - 0.030 * k)
            d = np.array([np.sin(a), 0, np.cos(a)])
            at = np.array([0, y, c0[2] - 0.02])
            hits = [t.ray_cast(Vector(at + d * 0.3), Vector(-d), 0.3) for t in trees]
            rad = max([0.3 - h[3] for h in hits if h[0] is not None] or [0.05])
            grow = np.sin(np.pi * min(0.10 + 0.9 * t, 1.0)) ** 0.5
            P[r, c] = at + d * (rad + pad * (0.15 + grow) * (1 - 0.55 * k ** 3))
        # the hanging part leaves the jaw
        hang = length * (1 - k ** 1.6)
        for r in range(rows):
            t = r / (rows - 1)
            s = smoothstep(0.35, 1.0, t)
            P[r, c] += np.array([0, -hang * s, 0.35 * hang * s * (1 - t) - 0.010 * s])
    P = nd.gaussian_filter(P, (0.8, 0.9, 0), mode="nearest")
    W = np.zeros(P.shape[:2] + (len(rig.BONES),))
    W[..., rig.B["head"]] = 1
    g = Grid(name, P, out=1, W=W, relief=locks(0.016, 0.0028, seed), tile="hair", slot="hair", part="hair", density=900, steps=((1, 1), (3, 3), (5, 6)), seams=False)
    n = g.N[rows // 2, cols // 2]
    if n[2] < 0:
        g.out = -1
        g.N = g.normals(g.P)
    return g


def moustache(face="lean", pad=0.006, name="moustache", droop=0.012, seed=3):
    import flesh
    trees = [head_tree(f) for f in flesh.FACES]
    cols, rows = 18, 6
    P = np.zeros((rows, cols + 1, 3))
    for c, x in enumerate(np.linspace(-0.034, 0.034, cols + 1)):
        k = abs(x) / 0.034
        mid = 1.6035 - droop * k ** 1.7
        for r, t in enumerate(np.linspace(0, 1, rows)):
            y = mid + (0.0075 * (1 - 0.6 * k)) * (1 - 2 * t)
            hits = [t.ray_cast(Vector((x, y, 0.4)), Vector((0, 0, -1)), 0.5) for t in trees]
            z = max([h[0][2] for h in hits if h[0] is not None] or [0.12])
            P[r, c] = [x, y, z + pad * np.sin(np.pi * t) ** 0.6 * (1 - 0.7 * k ** 2) + 0.0012]
    W = np.zeros(P.shape[:2] + (len(rig.BONES),))
    W[..., rig.B["head"]] = 1
    g = Grid(name, P, out=1, W=W, relief=None, tile="hair", slot="hair", part="hair", density=900, steps=((1, 1), (5, 3), (5, 9)), seams=False)
    if g.N[rows // 2, cols // 2][2] < 0:
        g.out = -1
        g.N = g.normals(g.P)
    # strands run away from the middle
    g.flat = g.flat[..., ::-1].copy()
    return g
