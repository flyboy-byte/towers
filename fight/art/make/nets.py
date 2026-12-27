"""Casting nets: one round net of tied cord, let fall over a man and over a horse and rider, spread as it flies, and gathered
in the fist. Only where the knots lie is kept; missiles.gd ties the cords.   python3 nets.py OUT.bin"""
import sys
import numpy as np
from numba import njit
import pack

R, MESH = 1.50, 0.118
rng = np.random.default_rng(4)


def net():
    n = int(R / MESH * 1.5) + 2
    u = np.arange(-n, n + 1)
    a, b = np.meshgrid(u, u, indexing="ij")
    x = (a + b) * MESH * np.sqrt(0.5)
    z = (a - b) * MESH * np.sqrt(0.5)
    keep = np.hypot(x, z) < R
    num = -np.ones(a.shape, int)
    num[keep] = np.arange(keep.sum())
    flat = np.stack([x[keep], z[keep]], 1)
    cords = []
    for da, db in ((1, 0), (0, 1)):
        p, q = num[: a.shape[0] - da, : a.shape[1] - db], num[da:, db:]
        ok = (p >= 0) & (q >= 0)
        cords.append(np.stack([p[ok], q[ok]], 1))
    cords = np.concatenate(cords)
    # the rope round its rim takes in every knot with a cord missing
    many = np.bincount(cords.ravel(), minlength=len(flat))
    rim = np.where(many < 4)[0]
    rim = rim[np.argsort(np.arctan2(flat[rim, 1], flat[rim, 0]))]
    return flat, cords, rim


@njit(cache=True)
def fall(p, cords, long, rim, pairs, rlong, caps, steps, lead):
    old = p.copy()
    n = len(p)
    heavy = np.ones(n)
    for i in rim:
        heavy[i] = lead
    for s in range(steps):
        damp = 0.985 if s < steps * 0.6 else 0.94
        for i in range(n):
            for k in range(3):
                v = (p[i, k] - old[i, k]) * damp
                old[i, k] = p[i, k]
                p[i, k] += v
            p[i, 1] -= 0.00045
        for it in range(14):
            for m, l, close in ((cords, long, 0), (pairs, rlong, 1)):
                for c in range(len(m)):
                    i, j = m[c, 0], m[c, 1]
                    d = p[j] - p[i]
                    far = np.sqrt((d * d).sum()) + 1e-9
                    if far <= l[c]:
                        continue
                    k = (far - l[c]) / far / (heavy[i] + heavy[j])
                    p[i] += d * k * heavy[j]
                    p[j] -= d * k * heavy[i]
            for i in range(n):
                for c in range(len(caps)):
                    a, b, r = caps[c, :3], caps[c, 3:6], caps[c, 6]
                    ab = b - a
                    t = ((p[i] - a) * ab).sum() / (ab * ab).sum()
                    t = min(max(t, 0.0), 1.0)
                    d = p[i] - a - ab * t
                    far = np.sqrt((d * d).sum()) + 1e-9
                    if far < r:
                        p[i] += d / far * (r - far)
                        # cloth and mail hold it
                        for k in range(3):
                            old[i, k] += (p[i, k] - old[i, k]) * 0.35
                if p[i, 1] < 0.014:
                    p[i, 1] = 0.014
                    old[i, 0] += (p[i, 0] - old[i, 0]) * 0.6
                    old[i, 2] += (p[i, 2] - old[i, 2]) * 0.6
    return p


@njit(cache=True)
def rim_pairs(rim):
    out = np.empty((len(rim), 2), np.int64)
    for i in range(len(rim)):
        out[i, 0] = rim[i]
        out[i, 1] = rim[(i + 1) % len(rim)]
    return out


def body(*parts):
    return np.array([[*a, *b, r] for a, b, r in parts], float)


def both(a, b, r):
    return [(a, b, r), ((-a[0], a[1], a[2]), (-b[0], b[1], b[2]), r)]


M = 0.030
man = body(((0, 1.66, 0.03), (0, 1.72, 0.03), 0.125 + M), ((-0.17, 1.42, -0.01), (0.17, 1.42, -0.01), 0.085 + M), ((0, 1.02, 0), (0, 1.32, 0), 0.165 + M),
           *both((0.20, 1.40, 0), (0.30, 1.13, 0.05), 0.065 + M), *both((0.30, 1.13, 0.05), (0.20, 1.05, 0.33), 0.055 + M), *both((0.10, 0.92, 0), (0.17, 0.06, 0.0), 0.085 + M))
up = 0.86
rider = body(((0, 1.62 + up, 0.0), (0, 1.70 + up, 0.0), 0.125 + M), ((-0.17, 1.40 + up, -0.03), (0.17, 1.40 + up, -0.03), 0.085 + M), ((0, 1.0 + up, -0.05), (0, 1.30 + up, -0.03), 0.165 + M),
             *both((0.20, 1.38 + up, -0.03), (0.30, 1.12 + up, 0.05), 0.065 + M), *both((0.30, 1.12 + up, 0.05), (0.16, 1.05 + up, 0.35), 0.055 + M),
             *both((0.14, 1.72, -0.02), (0.36, 1.32, 0.33), 0.09 + M), *both((0.36, 1.32, 0.33), (0.36, 0.86, 0.2), 0.07 + M),
             ((0, 1.28, -0.62), (0, 1.26, 0.55), 0.31 + M), ((0, 1.35, 0.62), (0, 1.86, 1.05), 0.14 + M), ((0, 1.90, 1.08), (0, 1.55, 1.50), 0.11 + M))

flat, cords, rim = net()
n = len(flat)
long = np.hypot(*(flat[cords[:, 0]] - flat[cords[:, 1]]).T)
pairs = rim_pairs(rim)
rlong = np.hypot(*(flat[pairs[:, 0]] - flat[pairs[:, 1]]).T) * 1.02
print(n, "knots", len(cords), "cords", len(rim), "on the rim")
rho, phi = np.hypot(*flat.T), np.arctan2(flat[:, 1], flat[:, 0])


def dropped(caps, over, shift, lean):
    c, s = np.cos(0.37), np.sin(0.37)
    p = np.stack([flat[:, 0] * c - flat[:, 1] * s + shift[0], over - 0.10 * rho ** 2 + lean * flat[:, 0] + rng.normal(0, 0.012, n), flat[:, 0] * s + flat[:, 1] * c + shift[1]], 1)
    return fall(p.copy(), cords, long, rim, pairs, rlong, caps, 700, 3.0)


out = {"cords": cords.astype(np.int32).ravel(), "rim": rim.astype(np.int32)}
out["man"] = dropped(man, 2.02, (0.13, 0.10), 0.10)
out["rider"] = dropped(rider, 2.92, (0.10, 0.22), 0.08)
u = rho / R
out["flying"] = np.stack([flat[:, 0] * (0.94 - 0.05 * np.cos(3 * phi + 0.6)), 0.16 - 0.30 * u ** 2 + 0.07 * np.sin(3 * phi) * u + 0.035 * np.sin(5 * phi + flat[:, 0] * 4) * u + rng.normal(0, 0.008, n), flat[:, 1] * (0.94 + 0.05 * np.sin(2 * phi))], 1)
# in the fist: taken up by its middle and again by its half, so that it hangs in two bights and its leads knock together below
loop = np.interp(u, [0, 0.06, 0.40, 0.66, 1.0], [0.03, -0.02, -0.46, -0.06, -0.60])
wide = np.interp(u, [0, 0.06, 0.40, 0.66, 1.0], [0.0, 0.015, 0.085, 0.040, 0.150]) * (1 + 0.55 * np.sin(phi * 5 + 1.0) * u + 0.25 * np.sin(phi * 9)) + rng.normal(0, 0.006, n) * u
out["held"] = np.stack([np.sin(phi) * wide, loop + rng.normal(0, 0.014, n) * u + 0.045 * np.sin(phi * 3) * u, np.cos(phi) * wide * 0.8], 1)
for k in ("man", "rider", "flying", "held"):
    p = out[k]
    print(k, "from", p.min(0).round(2), "to", p.max(0).round(2), "longest", (np.linalg.norm(p[cords[:, 0]] - p[cords[:, 1]], axis=1) / long).max().round(2))
    out[k] = p.astype(np.float32)
if len(sys.argv) > 2:                                       # a look at them
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (1600, 900), (150, 158, 150))
    d = ImageDraw.Draw(im)
    for c, k in enumerate(("man", "rider", "flying", "held")):
        for row in range(2):
            t = 0.5 + row * 1.4
            p = out[k]
            x, y = p[:, 0] * np.cos(t) + p[:, 2] * np.sin(t), p[:, 1]
            z = p[:, 2] * np.cos(t) - p[:, 0] * np.sin(t)
            q = np.stack([200 + c * 400 + x * 140, (420 if c < 2 else 200) + row * 440 - y * 140], 1)
            for a, b in sorted([*cords.tolist(), *pairs.tolist()], key=lambda e: z[e[0]]):
                s = int(np.clip(70 - z[a] * 50, 0, 160))
                d.line([*q[a], *q[b]], fill=(s, s, s), width=1)
    im.save(sys.argv[2])
print(pack.save(sys.argv[1], out), "bytes raw")
