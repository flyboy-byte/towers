"""Tubes measured straight off the body: hose, wraps, shoes, tight sleeves, armour for the limbs."""
import numpy as np
from mathutils import Vector
from scipy import ndimage as nd

import clothes
import rig
import tailor

_T = {}


def body_tree(pad=0.0):
    if pad not in _T:
        v, f = clothes.body()
        if pad:
            v = clothes.fatter(v, f, pad)
        _T[pad] = tailor.tree(v, f)
    return _T[pad]


def smooth_path(pts, n, soft=0.02):
    """n points evenly spaced along a rounded polyline, with directions"""
    pts = np.asarray(pts, float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    t = np.linspace(0, s[-1], 400)
    p = np.stack([np.interp(t, s, pts[:, k]) for k in range(3)], 1)
    k = soft / (t[1] - t[0])
    q = nd.gaussian_filter1d(p, k, axis=0, mode="nearest")
    e = np.clip(np.minimum(t, t[-1] - t) / (3 * soft), 0, 1)[:, None]
    p = p * (1 - e) + q * e
    d = np.gradient(p, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    at = np.linspace(0, len(t) - 1, n)
    return (np.stack([np.interp(at, np.arange(len(t)), p[:, k]) for k in range(3)], 1),
            np.stack([np.interp(at, np.arange(len(t)), d[:, k]) for k in range(3)], 1), np.interp(at, np.arange(len(t)), t))


def rings(centres, along, back, cols, tree, reach=0.22, wall=None, fill=0.05):
    """radius of the body seen from the middle of each ring. Column 0 points to `back` and is repeated at the end."""
    R = len(centres)
    ang = np.linspace(0, 2 * np.pi, cols + 1)
    back = np.broadcast_to(np.asarray(back, float), (R, 3))
    rad = np.full((R, cols + 1), np.nan)
    U = np.zeros((R, 3))
    W = np.zeros((R, 3))
    for r in range(R):
        a = along[r]
        u = back[r] - a * (back[r] @ a)
        u /= np.linalg.norm(u)
        w = np.cross(a, u)
        U[r], W[r] = u, w
        for c in range(cols):
            d = u * np.cos(ang[c]) + w * np.sin(ang[c])
            hit = tree.ray_cast(Vector(centres[r]), Vector(d), reach)
            x = hit[3] if hit[0] is not None else np.nan
            if wall is not None:
                n, off = wall
                k = d @ n
                if k < -1e-6:
                    lim = (off - centres[r] @ n) / k
                    if lim > 0:
                        x = min(x, lim) if x == x else lim
            rad[r, c] = x
        ok = ~np.isnan(rad[r, :cols])
        if ok.any():
            i = np.arange(cols)
            rad[r, :cols] = np.interp(i, i[ok], rad[r, :cols][ok], period=cols)
        else:
            rad[r, :cols] = fill
        rad[r, cols] = rad[r, 0]
    return rad, U, W, ang


def soften(rad, along=1.0, round_=1.0):
    core = rad[:, :-1]
    core = nd.gaussian_filter(core, (along, round_), mode=("nearest", "wrap"))
    return np.concatenate([core, core[:, :1]], 1)


def hull(rad, ang):
    """rings with their hollows bridged, the way cloth or leather spans them"""
    from scipy.spatial import ConvexHull
    out = rad.copy()
    a = ang[:-1]
    for r in range(len(rad)):
        p = np.stack([rad[r, :-1] * np.cos(a), rad[r, :-1] * np.sin(a)], 1)
        h = p[ConvexHull(p).vertices]
        e = np.roll(h, -1, 0) - h
        for c in range(len(a)):
            d = np.array([np.cos(a[c]), np.sin(a[c])])
            den = d[0] * e[:, 1] - d[1] * e[:, 0]
            with np.errstate(divide="ignore", invalid="ignore"):
                t = (h[:, 0] * e[:, 1] - h[:, 1] * e[:, 0]) / den
                s = (h[:, 0] * d[1] - h[:, 1] * d[0]) / den
            ok = (t > 0) & (s >= -1e-6) & (s <= 1 + 1e-6)
            if ok.any():
                out[r, c] = t[ok].min()
        out[r, -1] = out[r, 0]
    return out


def tube(centres, U, W, ang, rad):
    return centres[:, None] + rad[..., None] * (np.cos(ang)[None, :, None] * U[:, None] + np.sin(ang)[None, :, None] * W[:, None])


def leg(side, top=0.90, bottom=0.075, rows=52, cols=32, pad=0.004, soft=(1.2, 1.0), tree=None, hull_=False):
    """hip to ankle, open at both ends; the seam runs down the back"""
    v, _ = clothes.body()
    b = rig.bind(v)
    s = "_l" if side > 0 else "_r"
    hip, knee, ank = b["thigh" + s][0], b["shin" + s][0], b["foot" + s][0]
    hip = hip + np.array([0.0, 0.0, 0.0])
    # keep the middle of the ring in the middle of the flesh
    pts = [hip + np.array([-0.005 * side, 0, 0.0]), knee + np.array([0, 0, -0.012]), knee * 0.55 + ank * 0.45 + np.array([0, 0, -0.022]), ank + np.array([0, 0, -0.012])]
    c, d, t = smooth_path(pts, 200, 0.03)
    y = c[:, 1]
    want = np.linspace(min(top, y[0]), max(bottom, y[-1]), rows)
    at = np.interp(-want, -y, np.arange(len(y)))
    c = np.stack([np.interp(at, np.arange(len(y)), c[:, k]) for k in range(3)], 1)
    d = np.stack([np.interp(at, np.arange(len(y)), d[:, k]) for k in range(3)], 1)
    rad, U, W, ang = rings(c, d, (0, 0, -1), cols, tree or body_tree(), wall=(np.array([side, 0, 0.0]), 0.004))
    if hull_:
        rad = hull(rad, ang)
    rad = soften(rad, *soft) + pad
    return tube(c, U, W, ang, rad), rad


def foot(side, shaft=0.16, rows=(8, 9, 20), cols=32, pad=0.005, sole=0.006, soft=(0.8, 1.1), point=0.012):
    """a shoe: down the shaft, fanned round the heel and out to the toe. point: how far it runs past the toes"""
    v, f = clothes.body()
    b = rig.bind(v)
    s = "_l" if side > 0 else "_r"
    ank, knee = b["foot" + s][0], b["shin" + s][0]
    w = rig.weights()
    ids = np.unique(np.array(f)[w[np.array(f)][:, :, rig.B["foot" + s]].mean(1) > 0.35])
    p = v[ids]
    tip = p[p[:, 2] > p[:, 2].max() - 0.02].mean(0)
    heel = p[p[:, 2] < p[:, 2].min() + 0.02].mean(0)
    fwd = tip - heel
    fwd[1] = 0
    fwd /= np.linalg.norm(fwd)
    up = np.array([0, 1.0, 0])
    side_dir = np.cross(up, fwd)
    ground = p[:, 1].min()
    up_dir = knee - ank
    up_dir /= np.linalg.norm(up_dir)
    # rings swing about the bend of the instep, just outside the skin
    d = fwd * 0.86 + up * 0.51
    hit = body_tree().ray_cast(Vector(ank), Vector(d), 0.2)
    pivot = ank + d * (hit[3] + 0.006)
    shaft_n, fan_n, foot_n = rows
    C, D, B = [], [], []
    for t in np.linspace(shaft, (pivot - ank) @ up_dir + 0.006, shaft_n):
        C.append(ank + up_dir * t + fwd * -0.010 * min(1, t / 0.08))
        D.append(-up_dir)
        B.append(-fwd)
    for a in np.linspace(0, np.pi / 2, fan_n + 1)[:-1]:
        inplane = -fwd * np.cos(a) - up * np.sin(a)
        r = 0.055 + 0.012 * np.sin(2 * a) - 0.012 * np.sin(a)
        C.append(pivot + inplane * r)
        D.append(-up * np.cos(a) + fwd * np.sin(a))
        B.append(inplane)
    C, D, B = np.array(C), np.array(D), np.array(B)
    rad, U, W, ang = rings(C, D, B, cols, body_tree(), reach=0.16, fill=0.012)
    # the last: hulls of thin slices of the foot
    z = (p - pivot) @ fwd
    x = (p - pivot) @ side_dir
    y = p[:, 1] - ground
    zmax = z.max()
    C2, R2 = [], []
    for t in np.linspace(0, 1, foot_n):
        at = 0.004 + (zmax - 0.012) * t
        m = np.abs(z - at) < 0.011
        q = np.stack([x[m], y[m]], 1)
        # toes: the row is as wide as the foot just behind, drawn in to a soft point
        cen = np.array([(q[:, 0].min() + q[:, 0].max()) / 2, q[:, 1].max() * 0.45])
        C2.append(pivot + fwd * at + side_dir * cen[0] + up * (ground + cen[1] - pivot[1]))
        R2.append(_slice(q - cen, ang))
    C = np.concatenate([C, C2])
    U = np.concatenate([U, np.repeat(-up[None], foot_n, 0)])
    W = np.concatenate([W, np.repeat(np.cross(fwd, -up)[None], foot_n, 0)])
    rad = np.concatenate([rad, R2])
    rad = soften(rad, *soft) + pad
    P = tube(C, U, W, ang, rad)
    last = P[-1]
    mid = last[:-1].mean(0)
    mid[1] = ground + (mid[1] - ground) * 0.8
    for t in (0.8, 0.5, 0.0):
        P = np.concatenate([P, (mid + fwd * (point + pad) * np.sqrt(max(0, 1 - t * t)) + (last - mid) * t)[None]], 0)
    k = shaft_n
    low = P[..., 1] < ground + 0.006
    low[:k] = False
    P[..., 1] = np.where(low, ground - sole, P[..., 1])
    P[..., 1] += sole
    return P


def _slice(q, ang):
    """distance to the hull of 2D points (x across, y up) along each column's angle; column 0 looks down"""
    from scipy.spatial import ConvexHull
    h = q[ConvexHull(q).vertices]
    e = np.roll(h, -1, 0) - h
    out = np.zeros(len(ang))
    for c, a in enumerate(ang):
        d = np.array([-np.sin(a), -np.cos(a)])
        den = d[0] * e[:, 1] - d[1] * e[:, 0]
        with np.errstate(divide="ignore", invalid="ignore"):
            t = (h[:, 0] * e[:, 1] - h[:, 1] * e[:, 0]) / den
            s = (h[:, 0] * d[1] - h[:, 1] * d[0]) / den
        ok = (t > 0) & (s >= -1e-6) & (s <= 1 + 1e-6)
        out[c] = t[ok].min() if ok.any() else 0.01
    return out


def arm(side, start=0.02, end=0.99, rows=40, cols=26, pad=0.004, soft=(1.2, 1.0), tree=None):
    """shoulder to wrist; the seam runs along the underside"""
    v, _ = clothes.body()
    b = rig.bind(v)
    s = "_l" if side > 0 else "_r"
    a, e, w = b["upperarm" + s][0], b["forearm" + s][0], b["hand" + s][0]
    c, d, t = smooth_path([a, e, w], 200, 0.03)
    at = np.linspace(start, end, rows) * 199
    c = np.stack([np.interp(at, np.arange(200), c[:, k]) for k in range(3)], 1)
    d = np.stack([np.interp(at, np.arange(200), d[:, k]) for k in range(3)], 1)
    under = np.array([-side * 0.669, -0.743, 0.0])
    rad, U, W, ang = rings(c, d, under, cols, tree or body_tree(), reach=0.13)
    rad = soften(rad, *soft) + pad
    return tube(c, U, W, ang, rad), rad


def outward(P):
    """+1 when d(col) x d(row) points away from the middle of the tube"""
    du = np.gradient(P, axis=1)
    dv = np.gradient(P, axis=0)
    mid = P[:, :-1].mean(1, keepdims=True)
    return 1 if ((np.cross(du, dv) * (P - mid)).sum(2)[1:-1]).mean() > 0 else -1
