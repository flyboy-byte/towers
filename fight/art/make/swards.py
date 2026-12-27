"""Tufts of grass seen from the side, for the grass some way off: four on a page, put together from scanned blades and
leaves. Writes tufts.jpg (colour) and tufts_r.jpg (slope, and what is grass and what air). usage: swards.py LEAVES OUT"""
import sys

import numpy as np
from scipy import ndimage as nd

import pack
import sprays
from land import to_screen

M = 0.62          # metres across a tuft's square


def bent(blade, r, much):
    """a blade that bows over"""
    h, w = blade.shape[:2]
    pad = int(abs(much) * h) + 4
    wide = np.pad(blade, ((0, 0), (pad, pad), (0, 0)))
    wide[..., :5] = np.pad(blade[..., :5], ((0, 0), (pad, pad), (0, 0)), mode="edge")
    v = 1 - np.arange(h) / h                     # up from the foot
    off = much * h * v ** 2.1
    yy, xx = np.mgrid[0:h, 0:wide.shape[1]]
    at = [yy, xx - off[:, None]]
    return np.stack([nd.map_coordinates(wide[..., i], at, order=1, mode="constant" if i == 5 else "nearest") for i in range(6)], -1)


def tuft(p, B, count, tall, spread, lean, green, dry, share_dry, seeds=0, broad=0.0):
    """broad: metres the feet are spread evenly over, for a sward that has no middle; else they crowd round one"""
    r = p.r
    order = np.sort(r.random(count))
    for i, z in enumerate(order):                     # the back ones first
        x = r.uniform(-broad, broad) if broad else r.normal(0, spread)
        way = r.normal(0, lean) + x * (0.3 if broad else 1.1)
        high = r.uniform(*tall) * (1 - 0.3 * min(abs(x) / 0.2, 1) if not broad else r.uniform(0.6, 1.0))
        b = B[r.integers(0, len(B))]
        # scans of long strips: take them as thin as grass is
        c = np.array(dry) if r.random() < share_dry else np.array(green)
        c = c * np.exp(r.normal(0, 0.20)) * np.exp(r.normal(0, 0.035, 3)) * (0.62 + 0.5 * z)
        own = b[..., :3] / max(b[..., 1][b[..., 5] > 0.5].mean(), 0.05)
        b = b.copy()
        b[..., :3] = own.mean(2, keepdims=True) * (c / c[1]) * c[1]
        # darker at the foot
        b[..., :3] *= (0.42 + 0.72 * np.linspace(1, 0, b.shape[0]) ** 0.75)[:, None, None]
        p.leaf(bent(b, r, r.normal(0, 0.10) + np.sign(way) * r.uniform(0.0, 0.16)), x, -0.004, way, high, 1.0, 0.0, r.normal(0, 0.4))
    for _ in range(seeds):
        x, way = r.normal(0, spread), r.normal(0, 0.16)
        high = r.uniform(0.40, 0.56)
        line = sprays.crooked(r, (x, 0), way, high, 5, 0.05)
        c = np.array((0.205, 0.180, 0.080)) * r.uniform(0.8, 1.15)
        p.stem(line, (0.0022, 0.0012), tuple(c))
        for t in np.linspace(0.72, 1.0, 13):
            at, w = sprays.along(line, t)
            b = B[r.integers(0, len(B))]
            b = b.copy()
            b[..., :3] = c
            p.leaf(b, at[0], at[1], w + r.choice([-1, 1]) * r.uniform(0.2, 0.6), r.uniform(0.018, 0.034), 1.0)


def main(leaves, out):
    B = sprays.leaves(leaves, "blade")
    # a scan's blade is a strip; narrow it to the breadth of grass
    H = sprays.leaves(leaves, "round")
    E = sprays.leaves(leaves, "elliptic")
    cells = []
    for k in range(4):
        p = sprays.Page(M, 900 + k, [np.array([[-M * 0.485, 0.0], [M * 0.485, 0.0], [0.0, M * 0.975]])])
        p.turn, p.px = 0.0, sprays.CELL / M
        g, d = (0.100, 0.150, 0.036), (0.290, 0.235, 0.098)
        if k == 0:
            tuft(p, B, 230, (0.08, 0.27), 0.105, 0.45, g, d, 0.12, 0, 0.255)
        elif k == 1:
            tuft(p, B, 135, (0.20, 0.50), 0.085, 0.30, (0.088, 0.140, 0.034), d, 0.14, 7)
        elif k == 2:
            tuft(p, B, 125, (0.12, 0.42), 0.095, 0.40, (0.20, 0.180, 0.080), d, 0.65, 9)
        else:
            tuft(p, B, 130, (0.07, 0.20), 0.11, 0.45, g, d, 0.10, 0, 0.25)
            r = p.r
            for i in range(64):
                x = r.uniform(-0.25, 0.25)
                y = min(abs(r.normal(0, 0.035)), 0.075) + 0.002
                L = E if i % 3 else H
                b = L[r.integers(0, len(L))].copy()
                c = np.array((0.070, 0.118, 0.030)) * np.exp(r.normal(0, 0.2))
                own = b[..., :3] / max(b[..., 1][b[..., 5] > 0.5].mean(), 0.05)
                b[..., :3] = own.mean(2, keepdims=True) * c
                p.leaf(b, x, y, r.normal(0, 0.9), r.uniform(0.035, 0.070), 0.7 + 0.5 * i / 64, r.normal(0, 0.6), r.normal(0, 0.6))
        cells.append(p)
    grab = lambda f: np.concatenate([np.concatenate([f(cells[0]), f(cells[1])], 1), np.concatenate([f(cells[2]), f(cells[3])], 1)], 0)
    a, light, s = grab(lambda p: p.a), grab(lambda p: p.rgb), grab(lambda p: p.slope)
    half = lambda x: (x[::2, ::2] + x[1::2, ::2] + x[::2, 1::2] + x[1::2, 1::2]) / 4
    a2 = half(a)
    w = np.maximum(a2, 1e-4)[..., None]
    light, s2 = half(light * a[..., None]) / w, half(s * a[..., None]) / w
    near = nd.distance_transform_edt(a2 < 0.3, return_distances=False, return_indices=True)
    light, s2 = light[near[0], near[1]], s2[near[0], near[1]]
    for i in (0, 512, 1024):
        a2[:, max(i - 3, 0):i + 3] = 0
        a2[i:i + 6] = 0
    n = np.dstack([s2, np.ones_like(a2)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    print("covers", [(a2[y:y + 512, x:x + 512] > 0.5).mean().round(2) for y in (0, 512) for x in (0, 512)], "mean", light[a2 > 0.5].mean(0).round(3))
    pack.picture(to_screen(light), out + "/tufts.jpg", 88)
    pack.picture(np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, a2]), out + "/tufts_r.jpg", 88)


if __name__ == "__main__":
    main(*sys.argv[1:3])
