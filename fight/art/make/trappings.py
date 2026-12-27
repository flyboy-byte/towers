"""What grows on the horse and what it wears: ears, eyes, mane and tail, saddle and bridle, its cloth and its armour.
All of it is laid against the sculpted body, so everything fits."""
import numpy as np
from scipy.interpolate import PchipInterpolator

import horse as shape
import steed
from grid import Grid
from steed import B, ease, weights

VOL = None                       # the body as a block of distances, set by stable.py


def rigid(P, bone):
    W = np.zeros(P.shape[:2] + (len(steed.BONES),))
    W[..., B[bone]] = 1
    return W


def follow(P, onto=0.0):
    """moves with the hide beneath it"""
    p = P.reshape(-1, 3)
    d = VOL.at(p)
    n = VOL.slope(p, 0.012)
    return weights(p - n * np.clip(d - onto, -0.2, 0.2)[:, None]).reshape(P.shape[:2] + (-1,))


def out_of(p, off, rounds=4):
    """points pushed off the hide until they clear it by off"""
    p = np.array(p, float)
    for _ in range(rounds):
        d = VOL.at(p)
        k = d < off
        if not k.any():
            break
        p[k] += VOL.slope(p[k], 0.01) * (off - d[k])[:, None]
    return p


def onto(p, off, rounds=8):
    """points brought to a height over the hide"""
    p = np.array(p, float)
    for _ in range(rounds):
        p -= VOL.slope(p, 0.008) * (VOL.at(p) - off)[:, None]
    return p


def hang(start, way, step, rows, off, stiff=0.0):
    """threads that lie on the hide and fall. start: points; way: first direction of each; off: height over the hide, a number or by row"""
    p = np.array(start, float)
    d = np.array(way, float)
    out = [p.copy()]
    down = np.array([0, -1.0, 0])
    for k in range(rows - 1):
        o = off[min(k + 1, len(off) - 1)] if np.ndim(off) else off
        d = d * stiff + down * (1 - stiff)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        s = step[k] if np.ndim(step) == 1 else (step[k] if np.ndim(step) == 2 else step)
        q = p + d * np.asarray(s).reshape(-1, 1)
        q = out_of(q, o, 5)
        # keep the thread's length
        m = q - p
        l = np.linalg.norm(m, axis=1, keepdims=True)
        q = p + m / np.maximum(l, 1e-6) * np.asarray(s).reshape(-1, 1)
        d = m / np.maximum(l, 1e-6)
        p = q
        out.append(p.copy())
    return np.array(out)


def crest(up):
    """points along the top of the neck. up: metres from the chest towards the poll"""
    up = np.asarray(up, float)
    base = np.array([1.235, 0.400]) + up[:, None] * shape.UPWARD
    lo, hi = np.zeros(len(up)), np.full(len(up), 0.50)
    for _ in range(30):
        m = (lo + hi) / 2
        q = base + m[:, None] * shape.CREST
        inside = VOL.at(np.concatenate([np.zeros((len(up), 1)), q], 1)) < 0
        lo, hi = np.where(inside, m, lo), np.where(inside, hi, m)
    q = base + lo[:, None] * shape.CREST
    return np.concatenate([np.zeros((len(up), 1)), q], 1)


# ---------------------------------------------------------------- ears and eyes
def ear(side):
    L, R, C = 0.150, 15, 13
    base = shape.head_point(0.012, -0.030, 0.052)
    a = np.array([0.24, 0.93, 0.27])
    a /= np.linalg.norm(a)
    face = np.array([0.50, -0.25, 0.83])                                   # the way the ear is open
    face -= a * (a @ face)
    face /= np.linalg.norm(face)
    across = np.cross(a, face)
    v = np.linspace(-0.10, 1, R)
    t = np.linspace(-1, 1, C)
    half = np.interp(v, [-0.10, 0, 0.15, 0.36, 0.55, 0.75, 0.90, 1.0], [0.0215, 0.0225, 0.0275, 0.0325, 0.0300, 0.0205, 0.0100, 0.0012])
    wrap = np.radians(np.interp(v, [-0.10, 0, 0.2, 0.4, 0.7, 1.0], [172, 160, 128, 100, 82, 70]))          # how far round it closes
    P = np.zeros((R, C, 3))
    for j in range(R):
        r = half[j] / np.sin(min(wrap[j], np.pi / 2))
        ang = t * wrap[j]
        c = base + a * L * v[j] + face * (0.018 * max(v[j], 0) ** 2.2) - across * (0.016 * max(v[j], 0) ** 2) * 1.0
        P[j] = c + across[None] * (np.sin(ang) * r)[:, None] - face[None] * ((np.cos(ang) - np.cos(wrap[j]) * 0.4) * r)[:, None]
    if side < 0:
        P = P * [-1, 1, 1]
    g = Grid("ear", P, W=rigid(P, "head"), tile="hide", slot="coat", density=700, steps=((1, 1), (2, 2), (4, 4)), seams=False, out=-1 if side > 0 else 1)
    g.look = lambda u, v: np.stack([0.15 + 0.75 * ease(0.80, 1.0, v) + 0.55 * ease(0.75, 1.0, np.abs(u)), 0 * u, 0.44 + 0.10 * (1 - np.abs(u))], 2)
    return g


def eye(side):
    R, C = 7, 14
    a = np.linspace(0.02, 1.35, R)
    b = np.linspace(0, 2 * np.pi, C)
    r = shape.EYE_R
    P = np.zeros((R, C, 3))
    for j in range(R):
        P[j] = shape.EYE + r * np.stack([np.full(C, np.cos(a[j])), np.sin(a[j]) * np.cos(b), np.sin(a[j]) * np.sin(b)], 1)
    if side < 0:
        P = P * [-1, 1, 1]
    g = Grid("eye", P, W=rigid(P, "head"), tile="hide", slot="coat", density=300, steps=((1, 1), (2, 2), (6, 5)), seams=False, tone=1.0)
    c = P - shape.EYE * [side, 1, 1]
    if (g.N * c).sum() < 0:
        g.out, g.N = -g.out, -g.N
    g.look = lambda u, v: np.stack([0 * u + 1, 0 * u, 0 * u + 0.5], 2)
    return g


# ---------------------------------------------------------------- mane and tail
def _locks(n, seed, gap):
    """how a fringe of n columns falls into locks: 0 in the parting, 1 in the middle, and a chance for each lock"""
    r = np.random.default_rng(seed)
    at = [0.0]
    while at[-1] < n:
        at.append(at[-1] + gap * r.uniform(0.6, 1.5))
    at = np.array(at)
    c = np.arange(n)
    i = np.searchsorted(at, c, "right") - 1
    u = (c - at[i]) / (at[i + 1] - at[i])
    chance = r.random(len(at))
    pull = (at[i] + at[i + 1]) / 2 - c
    return np.sin(np.pi * u) ** 0.7, chance[i], pull


def mane(seed=3, long=0.285, side=-1, name="mane", C=66, R=17, first=0.045, last=0.775, off=0.010, thick=0.012):
    """over the crest and down one side of the neck"""
    up = np.linspace(last, first, C)
    top = crest(up)
    hump, chance, pull = _locks(C, seed, 5.0)
    L = long * (0.62 + 0.30 * hump + 0.34 * chance) * (0.72 + 0.28 * np.clip((up - first) / 0.22, 0, 1)) * (0.80 + 0.20 * np.clip((last - up) / 0.12, 0, 1))
    head = np.stack([top + [-side * 0.020, -0.010, 0], top + [-side * 0.010, 0.012, 0], top + [side * 0.010, 0.017, 0]])
    rows = R - 3
    step = np.repeat((L / rows)[None], rows, 0)
    P = hang(head[-1], np.tile([side * 0.9, 0.1, 0.0], (C, 1)), step, rows + 1, np.linspace(off, off + thick, 6), 0.35)
    P = np.concatenate([head[:2], P], 0)
    t = np.linspace(0, 1, R)[:, None]
    # hairs of a lock lean together towards its tip, and each lock swings its own way
    gauge = np.abs(np.gradient(top[:, 2])).mean()
    P[..., 2] += pull * gauge * 0.75 * t ** 1.6 + (chance - 0.5) * 0.050 * t ** 1.5 + 0.010 * np.sin(t * 6 + chance * 20) * t
    q = P[2:].reshape(-1, 3)
    P[2:] = out_of(q, off * 0.8).reshape(P[2:].shape)
    N = VOL.slope(P.reshape(-1, 3), 0.02).reshape(P.shape)
    P += N * (hump * 0.011 * ease(0.05, 0.5, t))[..., None]
    g = Grid(name, P, W=soft_weights(P, t, 0.30), tile="hair", slot="hair", density=560, steps=((1, 1), (2, 2), (4, 6)), seams=False,
             relief=hair_relief(seed), sway=np.repeat(0.55 * t ** 1.5, C, 1), out=1 if side < 0 else -1, tone=0.5)
    _face_out(g, N)
    return g


def _face_out(g, N):
    if (g.N * N).sum() < 0:
        g.out, g.N = -g.out, -g.N


def hair_relief(seed):
    from grid import noise_at
    return lambda u, v: (noise_at(u, v, 0.30, 6, 611 + seed, 2, 0.6, (0.25, 5.0)) - 0.5) * 0.010


def soft_weights(P, t, most):
    """like the hide at the root, trailing it further down"""
    W = follow(P)
    return W


def forelock(seed=5):
    C, R = 13, 11
    x = np.linspace(-0.034, 0.034, C)
    hump, chance, pull = _locks(C, seed, 4.5)
    L = 0.215 * (0.70 + 0.35 * hump * (0.6 + 0.8 * chance)) * (1 - 0.35 * (np.abs(x) / 0.034) ** 2)
    P = np.zeros((R, C, 3))
    for j, t in enumerate(np.linspace(0, 1, R)):
        lift = 0.010 + 0.012 * np.sin(np.pi * min(t * 1.6, 1))
        k = x * (1 - 0.30 * t) + 0.012 * t * np.sin(3 * t + 1)
        P[j] = np.stack([shape.head_point(0.012 + L[i] * t, 0.02, 0) + [k[i], 0, 0] for i in range(C)])
        P[j] = onto(P[j], 0.007) + shape_out() * (lift - 0.007) * (0.6 + 0.5 * hump)[:, None]
    g = Grid("forelock", P, W=rigid(P, "head"), tile="hair", slot="hair", density=560, steps=((1, 1), (2, 2), (5, 4)), seams=False, relief=hair_relief(seed),
             sway=np.repeat(0.35 * np.linspace(0, 1, R)[:, None] ** 1.5, C, 1))
    _face_out(g, np.tile(shape_out(), (R, C, 1)))
    return g


def shape_out():
    return np.array([0, *shape.BROW])


TAIL = [(1.398, -0.790), (1.392, -0.850), (1.330, -0.905), (1.200, -0.935), (1.000, -0.945), (0.780, -0.935), (0.560, -0.915), (0.400, -0.900)]


def tail(seed=9):
    R, C = 30, 25
    p = np.array(TAIL)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    f = PchipInterpolator(run, p, axis=0)
    t = np.linspace(0, 1, R)
    c = f(t * run[-1])
    d = np.gradient(c, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    back = np.stack([d[:, 1], -d[:, 0]], 1)                                 # to the rear of the falling tail
    back *= np.sign(-back[:, 1:2] + 1e-9) if False else 1
    side = np.interp(t, [0, 0.05, 0.16, 0.32, 0.55, 0.8, 0.94, 1], [0.026, 0.032, 0.042, 0.060, 0.074, 0.066, 0.040, 0.016])
    deep = np.interp(t, [0, 0.05, 0.16, 0.32, 0.55, 0.8, 0.94, 1], [0.022, 0.028, 0.034, 0.044, 0.052, 0.046, 0.030, 0.012])
    a = np.linspace(0, 2 * np.pi, C)
    hump, chance, pull = _locks(C - 1, seed, 3.6)
    hump, chance = np.append(hump, hump[0]), np.append(chance, chance[0])
    P = np.zeros((R, C, 3))
    for j in range(R):
        k = 1 + 0.22 * (hump - 0.5) * ease(0.05, 0.4, t[j])
        slack = (chance - 0.5) * 0.10 * ease(0.75, 1, t[j])                 # locks end at different lengths
        y, z = c[j]
        q = np.stack([np.sin(a) * side[j] * k, y + slack + np.cos(a) * deep[j] * k * back[j, 0], z + np.cos(a) * deep[j] * k * back[j, 1]], 1)
        P[j] = q
    P[:, -1] = P[:, 0]
    W = np.zeros((R, C, len(steed.BONES)))
    y = P[..., 1]
    low = ease(1.30, 1.12, y) * (np.arange(R)[:, None] > 4)
    tip = ease(1.06, 0.86, y)
    W[..., B["tail0"]] = 1 - low
    W[..., B["tail1"]] = low * (1 - tip)
    W[..., B["tail2"]] = low * tip
    W[0] = 0
    W[0, :, B["croup"]] = 1
    g = Grid("tail", P, W=W, tile="hair", slot="hair", density=520, steps=((1, 1), (2, 2), (5, 4)), seams=False, relief=hair_relief(seed), sway=np.repeat(0.6 * t[:, None] ** 1.6, C, 1))
    mid = np.concatenate([np.zeros((R, 1)), c], 1)[:, None]
    _face_out(g, P - mid)
    return g


LEG = {"foot": 8, "toe": 9}          # the part numbers of the right legs; the left ones follow


def feather(end, seed):
    """the longer hair at the back of a fetlock, lying close"""
    n = steed.TURNS[end]
    R, C = 6, 9
    a = np.linspace(-1.15, 1.15, C)
    t = np.linspace(0, 1, R)
    P = np.zeros((R, C, 3))
    for j in range(R):
        P[j] = np.stack([n[0] + np.sin(a) * 0.036, n[1] + 0.022 - (0.030 + 0.045 * np.cos(a)) * t[j], n[2] - np.cos(a) * 0.055], 1)
    P = onto(P.reshape(-1, 3), 0.0015).reshape(P.shape)
    # it leaves the leg only at its tip
    out = VOL.slope(P.reshape(-1, 3), 0.008).reshape(P.shape)
    P += out * (t[:, None] ** 2 * (0.004 + 0.010 * np.cos(a)[None]))[..., None]
    # hide, so that it takes the colour of its own leg
    g = Grid("feather", P, W=rigid(P, end + "_l"), tile="hide", slot="coat", part=LEG[end] + 2, density=400, steps=((1, 1), (2, 2), (5, 4)), seams=False, relief=hair_relief(seed), sway=np.repeat(0.05 * t[:, None], C, 1))
    g.look = lambda u, v: np.stack([np.ones_like(u), np.zeros_like(u), np.full_like(u, 0.46)], -1)
    _face_out(g, out)
    return g


def mirrored(g, name=None):
    """the same thing on the other side"""
    P = g.P * [-1, 1, 1]
    W = g.W.copy()
    for k, b in enumerate(steed.BONES):
        if b.endswith("_l"):
            W[..., B[b[:-2] + "_r"]] = g.W[..., k]
            W[..., k] = g.W[..., B[b[:-2] + "_r"]]
    m = Grid(name or g.name, P, flat=g.flat, W=W, tile=g.tile, slot=g.slot, part=g.part, density=g.density, steps=g.steps, seams=g.seams, relief=g.relief, crease=g.crease, sway=g.sway, tone=g.tone, out=-g.out, twin=g, edge=g.edge)
    m.look = getattr(g, "look", None)
    if not isinstance(g.part, str):
        m.part = g.part - 2
    return m
