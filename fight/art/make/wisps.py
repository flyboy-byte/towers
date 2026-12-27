"""Loose locks of hair, tufts of pelt and ends of straw standing off a surface: ribbons the graphics card cuts into
strands. Only the nearest men carry them."""
import numpy as np

import grid


def wisps(g, many, long, wide, lift=(0.001, 0.007), segs=3, rows=(0.0, 0.85), cols=(0.0, 1.0), lean=0.25, droop=0.0, seed=0, taper=0.35, bulge=0.55, tilt=0.30, keep=None,
          hang=0.35, base=None):
    """locks that follow the rows of a grid downward. long and wide in metres; rows and cols as shares of the grid where roots may
    lie; keep(p) says whether a root may stand there"""
    rng = np.random.default_rng(900 + seed)
    P = g.P.copy()
    if g.relief is not None or g.crease:
        P = P + g.N * grid.height(g, g.flat[..., 0], g.flat[..., 1])[..., None]
    R, C = g.R, g.C
    step = np.linalg.norm(np.diff(P, axis=0), axis=2)
    run = np.concatenate([np.zeros((1, C)), np.cumsum(step, 0)], 0)
    across = np.linalg.norm(np.diff(P, axis=1), axis=2)
    wrap = g.closed()

    def at(a, r, c):
        r = np.clip(r, 0, R - 1)
        c = c % (C - 1) if wrap else np.clip(c, 0, C - 1)
        r0, c0 = min(int(r), R - 2), min(int(c), C - 2)
        fr, fc = r - r0, c - c0
        return (a[r0, c0] * (1 - fc) + a[r0, c0 + 1] * fc) * (1 - fr) + (a[r0 + 1, c0] * (1 - fc) + a[r0 + 1, c0 + 1] * fc) * fr

    V, N, T, UV, UV2, W, F = [], [], [], [], [], [], []
    made = tries = 0
    while made < many and tries < many * 6:
        tries += 1
        c = rng.uniform(*cols) * (C - 1)
        ci = int(round(c)) % C
        s0 = rng.uniform(*rows) * run[-1, ci]
        L = long * rng.uniform(0.65, 1.25)
        w = wide * rng.uniform(0.7, 1.3)
        slant, wave, ph = rng.normal(0, lean), rng.uniform(0.0, 0.10), rng.uniform(0, 6.28)
        root = at(P, np.interp(s0, run[:, ci], np.arange(R)), c)
        if keep is not None and not keep(root):
            continue
        l0, l1 = lift[0] * rng.uniform(0.3, 1.6), lift[1] * rng.uniform(0.3, 1.6)
        pts, ns, ws = [], [], []
        for t in np.linspace(0, 1, segs + 1):
            s = s0 + L * t
            r = np.interp(s, run[:, ci], np.arange(R))
            side = slant * L * t + wave * L * np.sin(ph + t * 3.5)
            j = min(int(r), R - 1)
            gauge = max(across[j, min(int(c) % C, C - 2)], 0.004)
            k = c + side / gauge
            p, n = at(P, r, k), at(g.N, r, k)
            over = s - run[-1, ci]
            if over > 0:                               # past the hem: on along the last row's fall, giving way to its weight
                d = at(P, R - 1, k) - at(P, R - 2.5, k)
                d = d / max(np.linalg.norm(d), 1e-9)
                d = d * (1 - hang) + np.array([0, -1, 0]) * hang
                p = p + d / np.linalg.norm(d) * over
            n = n / max(np.linalg.norm(n), 1e-9)
            pts.append(p + n * (l0 + l1 * t ** 1.4) + np.array([0, -droop * t * t, 0]))
            ns.append(n)
            ws.append(at(g.W, r, k))
        pts, ns, ws = np.array(pts), np.array(ns), np.array(ws)
        d = np.gradient(pts, axis=0)
        d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
        lean_ = rng.normal(0, tilt)
        side = np.cross(d, ns)
        side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-9)
        side = side * np.cos(lean_) + np.cross(side, d) * np.sin(lean_)
        up = np.cross(side, d)
        up *= np.sign((up * ns).sum(1, keepdims=True) + 1e-9)
        t = np.linspace(0, 1, segs + 1)
        half = (w * (0.75 + 0.25 * np.sin(np.pi * np.minimum(t * 1.4, 1))) * (1 - (1 - taper) * t ** 1.6) / 2)[:, None]
        first = len(V) * 2 * (segs + 1)
        V.append(np.stack([pts - side * half, pts + side * half], 1).reshape(-1, 3))
        nn = np.stack([up - side * bulge, up + side * bulge], 1).reshape(-1, 3)
        N.append(nn / np.linalg.norm(nn, axis=1, keepdims=True))
        sg = np.sign((np.cross(up, side) * d).sum())
        T.append(np.concatenate([np.repeat(side, 2, 0), np.full((2 * segs + 2, 1), sg if sg else 1.0)], 1))
        UV.append(np.stack([np.tile([0.0, 1.0], segs + 1), np.repeat(t, 2)], 1))
        o = rng.uniform(0, 1, 2)
        UV2.append(np.stack([o[0] + np.tile([0.0, 1.0], segs + 1) * w, o[1] + np.repeat(t * L, 2)], 1))
        W.append(np.repeat(ws, 2, 0))
        k = first + 2 * np.arange(segs)
        F.append(np.concatenate([np.stack([k, k + 1, k + 3], 1), np.stack([k, k + 3, k + 2], 1)], 0))
        made += 1
    return dict(v=np.concatenate(V), n=np.concatenate(N), t=np.concatenate(T), uv=np.concatenate(UV), uv2=np.concatenate(UV2), w=np.concatenate(W), sway=np.zeros(made * 2 * (segs + 1)),
                tri=np.concatenate(F), layer=0, tile=g.tile, slot=g.slot, part=g.part, tone=g.tone)
