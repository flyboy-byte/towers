"""Dust, smoke and flame, worked out as they really hang and burn, and laid out in pages. Puffs are lumps of haze lit from
six sides, so the game can light them from wherever its sun stands. Flames are hot gas let rise and cool on a small grid.
usage: clouds.py OUT [puffs|flames]"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import fft
from scipy import ndimage as nd

out = sys.argv[1]
only = sys.argv[2:] or ["puffs", "flames"]


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def field(n, slope, low, seed):
    """a cloud of noise, finer waves weaker"""
    r = np.random.default_rng(seed)
    f = fft.rfftn(r.standard_normal((n, n, n)).astype(np.float32), workers=4)
    k = np.sqrt(fft.fftfreq(n)[:, None, None] ** 2 + fft.fftfreq(n)[None, :, None] ** 2 + fft.rfftfreq(n)[None, None] ** 2) * n
    f *= np.where(k < low, 0, np.maximum(k, 1) ** -slope)
    a = fft.irfftn(f, (n, n, n), workers=4)
    return (a / a.std()).astype(np.float32)


# ---------------------------------------------------------------- puffs
def puff(seed, n=160, cell=256):
    r = np.random.default_rng(seed)
    g = np.linspace(-1, 1, n, dtype=np.float32)
    y, x, z = np.meshgrid(-g, g, g, indexing="ij")         # rows run down the picture, z comes toward you
    big, fine = field(n, 2.4, 2, seed * 7 + 1), field(n, 2.1, 9, seed * 7 + 2)
    # a heap of lumps, bigger in the middle
    d = np.full((n, n, n), -9.0, np.float32)
    for i in range(9):
        a = r.normal(0, 1, 3) * [0.26, 0.20, 0.24]
        s = r.uniform(0.24, 0.40) * (1 - 0.35 * np.linalg.norm(a))
        d = np.logaddexp(d * 9, (s - np.sqrt((x - a[0]) ** 2 + (y - a[1]) ** 2 + (z - a[2]) ** 2)) * 9) / 9
    d += 0.085 * big + 0.10 * (0.8 - np.abs(fine)) * step(-0.25, 0.1, d)
    body = step(-0.05, 0.42, d) * (0.45 + 0.55 * step(-1.2, 1.4, big + 0.5 * fine))
    body *= step(0.97, 0.72, np.sqrt(x * x + y * y + z * z))
    k = 8.5 * 2 / n
    see = np.exp(-np.cumsum(body[..., ::-1], 2)[..., ::-1] * k)               # what reaches the eye from there
    add = see * (np.exp(body * k) - 1) * 1.0
    alpha = 1 - np.exp(-body.sum(2) * k)
    sides = []
    # light from the right, above, behind, the left, below, in front; it goes on scattering, so it reaches deeper than sight
    for axis, back in ((1, True), (0, False), (2, False), (1, False), (0, True), (2, True)):
        b = np.flip(body, axis) if back else body
        c = np.cumsum(b, axis)
        c = np.flip(c, axis) if back else c
        lit = 0.55 * np.exp(-c * k * 0.9) + 0.45 * np.exp(-c * k * 0.22)
        sides.append((add * lit).sum(2) / np.maximum(add.sum(2), 1e-4))
    # what goes first as it thins: its rim and its hollows, never the middle alone, or a ring is left
    wave = nd.gaussian_filter(big, 3).mean(2)
    hold = 0.5 * wave / wave.std() + 0.22 * nd.gaussian_filter(fine[:, :, n // 2], 1) + 3.2 * nd.gaussian_filter(alpha, 9)
    low, high = np.percentile(hold[alpha > 0.10], (2, 98))
    hold = (hold - low) / (high - low)
    small = lambda a: np.asarray(Image.fromarray(a.astype(np.float32), "F").resize((cell, cell), Image.BICUBIC))
    # past the edge there is nothing to light, but the picture is read there too
    far = nd.distance_transform_edt(alpha < 0.02, return_distances=False, return_indices=True)
    sides = [small(s[far[0], far[1]]) for s in sides]
    return sides, small(alpha), small(hold)


def puffs():
    page = np.zeros((3, 1024, 1024, 3), np.float32)
    for i in range(16):
        s, a, h = puff(100 + i)
        at = np.s_[i // 4 * 256:i // 4 * 256 + 256, i % 4 * 256:i % 4 * 256 + 256]
        page[0][at] = np.stack(s[:3], 2)
        page[1][at] = np.stack(s[3:], 2)
        page[2][at] = np.stack([a, h, s[1] * 0 + 0.5], 2)
    for i, name in enumerate(("puff_a", "puff_b", "puff_c")):
        Image.fromarray((np.clip(page[i], 0, 1) * 255 + 0.5).astype(np.uint8)).save(out + "/%s.jpg" % name, quality=88, subsampling=0)
        print(name, os.path.getsize(out + "/%s.jpg" % name) // 1000, "kB", "mean", page[i].mean((0, 1)).round(3))


# ---------------------------------------------------------------- flames
def flames(W=192, H=320, many=36, blend=12, every=3):
    r = np.random.default_rng(3)
    y, x = np.meshgrid(np.arange(H, dtype=np.float32), np.arange(W, dtype=np.float32), indexing="ij")    # rows upward
    u, v, heat = (np.zeros((H, W), np.float32) for _ in range(3))
    ky, kx = fft.fftfreq(H)[:, None] * 2 * np.pi, fft.rfftfreq(W)[None] * 2 * np.pi
    k2 = kx * kx + ky * ky
    k2[0, 0] = 1
    soft = np.exp(-(np.sqrt(k2) / 2.2) ** 6)
    dt, frames = 1.0, []
    spots = [((i / 6 - 0.5) * 0.56 * W + r.uniform(-7, 7), r.uniform(9, 15) * (1.35 - abs(i - 3) * 0.22), r.uniform(0, 6.28), r.uniform(0.07, 0.17)) for i in range(7)]
    roll = np.random.default_rng(5)
    for n in range(260 + (many + blend) * every):
        t = n * dt
        bx, by = x - u * dt, y - (v + 1.9 + 0.006 * y) * dt                      # the fire draws its own wind
        go = lambda a, order=1: nd.map_coordinates(a, [by, bx], order=order, mode="grid-wrap", prefilter=order > 1).astype(np.float32)
        u, v, heat = go(u, 3), go(v, 3), np.clip(go(heat, 3), 0, 1.2)
        # what burns: spots along the ground that flare and sink
        fuel = np.zeros_like(heat)
        for a, wide, ph, f in spots:
            flare = 0.72 + 0.22 * np.sin(t * f + ph) + 0.10 * np.sin(t * f * 2.7 + ph * 2)
            fuel = np.maximum(fuel, step(1.0, 0.45, np.hypot((x - W / 2 - a) / (wide * (0.6 + 0.6 * flare)), (y - 14) / 9)) * np.clip(flare, 0.1, 1.1))
        heat = np.maximum(heat, fuel)
        # it cools as it goes, sooner at its edges
        heat = np.clip(heat - dt * (0.0070 + 0.034 * (1 - np.clip(heat, 0, 1)) ** 2), 0, 1.2)
        v += dt * 0.040 * np.clip(heat, 0, 1)
        # eddies too small for the grid to raise by itself
        w = np.gradient(v, axis=1) - np.gradient(u, axis=0)
        gy, gx = np.gradient(nd.gaussian_filter(np.abs(w), 1.0))
        m = np.sqrt(gx * gx + gy * gy) + 1e-5
        u += dt * 0.20 * gy / m * w
        v -= dt * 0.20 * gx / m * w
        if n % 6 == 0:
            e = nd.zoom(roll.standard_normal((H // 32 + 1, W // 32 + 1)), 32, order=3, mode="grid-wrap", grid_mode=True)[:H, :W]
            q = (np.gradient(e, axis=0), -np.gradient(e, axis=1))
        hot = step(0.02, 0.35, heat)
        u += dt * 0.55 * q[0] * hot
        v += dt * 0.55 * q[1] * hot
        calm = 1 - 0.10 * step(H * 0.80, H * 0.97, y) - 0.16 * step(6, 0, y) - 0.05 * step(W * 0.40, W * 0.5, np.abs(x - W / 2))
        u, v = u * calm * 0.996, v * calm * 0.996
        heat *= 1 - 0.3 * step(H * 0.86, H * 0.98, y)
        # gas neither piles up nor thins, but swells where it burns
        fu, fv = fft.rfft2(u, workers=4), fft.rfft2(v, workers=4)
        fd = kx * fu + ky * fv + 1j * fft.rfft2(0.020 * fuel, workers=4)
        fu, fv = (fu - kx * fd / k2) * soft, (fv - ky * fd / k2) * soft
        u, v = fft.irfft2(fu, (H, W), workers=4).astype(np.float32), fft.irfft2(fv, (H, W), workers=4).astype(np.float32)
        if n >= 260 and (n - 260) % every == 0:
            frames.append(heat.copy())
    f = np.array(frames)
    print("speeds", u.std().round(2), np.abs(v).max().round(2), "heat above half", (f > 0.5).mean().round(3), "highest", [int(np.where((a > 0.12).any(1))[0].max()) for a in f[::8]])
    for i in range(blend):                                      # the end runs into the beginning
        k = (i + 1) / (blend + 1)
        f[i] = f[i] * k + f[many + i] * (1 - k)
    f = f[:many]
    page = np.zeros((6 * 192, 6 * 128), np.float32)
    top = 296
    for i, a in enumerate(f):
        a = nd.gaussian_filter(a, 1.3) * step(0, 12, np.minimum(x, W - 1 - x)) * step(top - 1, top - 26, y)
        im = np.asarray(Image.fromarray(a[16:top][::-1].astype(np.float32).copy(), "F").resize((128, 192), Image.LANCZOS))
        page[i // 6 * 192:i // 6 * 192 + 192, i % 6 * 128:i % 6 * 128 + 128] = im
    Image.fromarray((np.clip(page, 0, 1) * 255 + 0.5).astype(np.uint8)).save(out + "/flame.jpg", quality=90)
    print("flame", os.path.getsize(out + "/flame.jpg") // 1000, "kB")


for name in only:
    globals()[name]()
