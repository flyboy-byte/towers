"""Tiling surfaces made from numbers: weaves, mail rings, hammered steel, hide, wood, fur, hair.

Each one gives colour (0..1, sRGB, around 0.73 so a tint can multiply it), height in metres, roughness and metal.
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

N = 1024


def noise(n, cells, seed, octaves=4, fade=0.5, stretch=(1, 1)):
    """tiling value noise, 0..1, cubic"""
    r = np.random.default_rng(seed)
    out = np.zeros((n, n))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        cy, cx = max(1, int(cells * 2 ** o * stretch[0])), max(1, int(cells * 2 ** o * stretch[1]))
        if cy > n or cx > n:
            break
        g = r.random((cy, cx))
        y = (np.arange(n) + 0.5) / n * cy - 0.5
        x = (np.arange(n) + 0.5) / n * cx - 0.5
        out += amp * nd.map_coordinates(g, np.meshgrid(y, x, indexing="ij"), order=3, mode="grid-wrap")
        total += amp
        amp *= fade
    return out / total


def norm01(a):
    lo, hi = np.percentile(a, 0.5), np.percentile(a, 99.5)
    return np.clip((a - lo) / (hi - lo), 0, 1)


def blur(a, s):
    return nd.gaussian_filter(a, s, mode="wrap")


def normal_of(h, size, strength=1.0):
    """tangent space normal (GL: green up the picture) of a height in metres over a tile this many metres wide"""
    px = size / h.shape[0]
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px)
    dy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) / (2 * px)       # row 0 is the top
    n = np.stack([-dx * strength, -dy * strength, np.ones_like(h)], 2)
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def occlusion(h, size, radii=(2, 5, 11, 23)):
    """how much lower than its surroundings a point lies: cheap and good enough for weave and rings"""
    px = size / h.shape[0]
    a = np.zeros_like(h)
    for r in radii:
        a += np.clip((blur(h, r) - h) / (r * px), 0, 1.5)
    return np.clip(1 - a / len(radii) * 1.3, 0.12, 1)


def weave(size, threads, seed, twill=False, slub=0.35, fuzz=0.2):
    """plain or 2/2 twill cloth. threads across the tile"""
    n = N
    y, x = np.meshgrid((np.arange(n) + 0.5) / n * threads, (np.arange(n) + 0.5) / n * threads, indexing="ij")
    # yarns wander and vary in thickness
    wx = (noise(n, 6, seed, 3) - 0.5) * 0.9
    wy = (noise(n, 6, seed + 1, 3) - 0.5) * 0.9
    x = x + wx
    y = y + wy
    iw, jw = np.floor(x).astype(int) % threads, np.floor(y).astype(int) % threads
    r = np.random.default_rng(seed + 2)
    thick_w = 1 + (r.random((threads, 24)) - 0.5) * slub
    thick_f = 1 + (r.random((threads, 24)) - 0.5) * slub
    along_w = nd.map_coordinates(thick_w, [iw, (y / threads * 24) % 24], order=1, mode="grid-wrap")
    along_f = nd.map_coordinates(thick_f, [jw, (x / threads * 24) % 24], order=1, mode="grid-wrap")
    fx, fy = x - np.floor(x) - 0.5, y - np.floor(y) - 0.5
    warp = np.sqrt(np.clip(1 - (fx * 2 / np.clip(along_w, 0.6, 1.3)) ** 2, 0, 1))
    weft = np.sqrt(np.clip(1 - (fy * 2 / np.clip(along_f, 0.6, 1.3)) ** 2, 0, 1))
    if twill:
        over = ((iw + jw) % 4) < 2
        phase_w = np.cos(np.pi * (((y + iw) / 2.0) % 2 - 0.5))
        phase_f = np.cos(np.pi * (((x + jw) / 2.0) % 2 - 0.5))
        hw = warp * (0.5 + 0.5 * np.where(over, 1, -1) * np.abs(phase_w))
        hf = weft * (0.5 - 0.5 * np.where(over, 1, -1) * np.abs(phase_f))
    else:
        s = np.where((iw + jw) % 2 == 0, 1.0, -1.0)
        hw = warp * (0.5 + 0.5 * s * np.cos(np.pi * fy))
        hf = weft * (0.5 - 0.5 * s * np.cos(np.pi * fx))
    h = np.maximum(hw, hf)
    on_warp = hw >= hf
    # fibres run along each yarn
    fib_w = noise(n, 60, seed + 3, 2, stretch=(1, 6))
    fib_f = noise(n, 60, seed + 4, 2, stretch=(6, 1))
    fib = np.where(on_warp, fib_w, fib_f)
    tone_w = r.random(threads)[iw]
    tone_f = r.random(threads)[jw]
    tone = np.where(on_warp, tone_w, tone_f)
    h = h * (1 - fuzz) + fuzz * fib
    return h, fib, tone


def linen():
    size = 0.16
    h, fib, tone = weave(size, 120, 11, slub=0.7, fuzz=0.18)
    c = 0.62 + 0.2 * h + 0.09 * (fib - 0.5) + 0.07 * (tone - 0.5) + 0.05 * (noise(N, 4, 21) - 0.5)
    return size, c, h * 0.00045, 0.88 + 0.08 * (1 - h), 0


def wool():
    size = 0.2
    h, fib, tone = weave(size, 128, 31, twill=True, slub=0.4, fuzz=0.35)
    nap = noise(N, 90, 33, 3, 0.7)
    curls = np.abs(noise(N, 50, 34, 3, 0.6) - 0.5) * 2
    h = blur(h, 1.2) * 0.55 + nap * 0.45
    c = 0.64 + 0.14 * h + 0.1 * (nap - 0.5) + 0.05 * (tone - 0.5) + 0.05 * (curls - 0.4) + 0.05 * (noise(N, 5, 36) - 0.5)
    return size, c, h * 0.0005, 0.93 + 0.05 * (1 - h), 0


def mail():
    """riveted rings, each row leaning the other way, four through one"""
    size = 0.128
    cols, rows = 16, 20
    pitch = size / cols
    step = size / rows
    ring, wire = pitch * 0.62, pitch * 0.115
    n = N * 1
    z = np.full((n, n), -1.0)
    px = size / n
    tone = np.zeros((n, n))
    rnd = np.random.default_rng(5)
    rad = int(np.ceil(wire * 1.35 / px))
    oy, ox = np.mgrid[-rad:rad + 1, -rad:rad + 1]
    turns = np.linspace(0, 2 * np.pi, 150, endpoint=False)
    for j in range(rows):
        lean = np.radians(33) * (1 if j % 2 == 0 else -1)
        for i in range(cols):
            cx = (i + 0.5 * (j % 2)) * pitch + rnd.normal(0, pitch * 0.018)
            cy = j * step + rnd.normal(0, step * 0.02)
            tilt = lean + rnd.normal(0, 0.05)
            yaw = rnd.normal(0, 0.05)
            shade = rnd.random()
            lap = 1.5 * np.pi + rnd.normal(0, 0.3)
            for a in turns:
                x3 = ring * np.cos(a)
                y3 = ring * np.sin(a)
                zz = y3 * np.sin(tilt) + x3 * np.sin(yaw)
                yy = y3 * np.cos(tilt)
                near = np.exp(-(((a - lap + np.pi) % (2 * np.pi) - np.pi) / 0.22) ** 2)
                w = wire * (1 + 0.45 * near)
                gx, gy = (cx + x3) / px, (cy + yy) / px
                ix, iy = int(np.floor(gx)), int(np.floor(gy))
                d2 = ((ox + ix - gx) ** 2 + (oy + iy - gy) ** 2) * px * px
                hit = d2 < w * w
                top = zz + np.sqrt(np.clip(w * w - d2, 0, None)) * (1 - 0.35 * near)
                yyi, xxi = (oy + iy) % n, (ox + ix) % n
                cur = z[yyi, xxi]
                win = hit & (top > cur)
                cur[win] = top[win]
                z[yyi, xxi] = cur
                t = tone[yyi, xxi]
                t[win] = shade
                tone[yyi, xxi] = t
    hole = z < -0.5
    low = z[~hole].min()
    h = np.where(hole, low - wire * 1.2, z)
    ao = occlusion(h, size, (3, 7, 14, 24))
    ao = np.where(hole, 0.1, ao)
    grime = noise(N, 8, 41, 4)
    c = 0.5 + 0.12 * (tone - 0.5) + 0.12 * (norm01(h) - 0.5) - 0.12 * np.clip(grime - 0.55, 0, 1)
    rust = np.clip((noise(N, 7, 43, 4) - 0.62) * 5, 0, 1) * (1 - norm01(h)) * 0.6
    rgb = np.stack([c * (1 - rust) + rust * 0.42, c * (1 - rust) + rust * 0.27, c * (1 - rust) + rust * 0.17], 2)
    rough = 0.42 + 0.2 * grime + 0.25 * rust
    metal = np.where(hole, 0.0, 1.0 - 0.7 * rust)
    return size, rgb * np.where(hole, 0.25, 1)[..., None], h, rough, metal, ao


def steel():
    size = 0.4
    r = np.random.default_rng(3)
    dents = np.zeros((N, N))
    y, x = np.mgrid[0:N, 0:N]
    for _ in range(420):                                  # planishing marks
        cx, cy, s = r.random() * N, r.random() * N, r.uniform(9, 26)
        rad = int(s * 2.5)
        ys, xs = np.mgrid[-rad:rad + 1, -rad:rad + 1]
        yy, xx = (ys + int(cy)) % N, (xs + int(cx)) % N
        dents[yy, xx] -= np.exp(-(ys ** 2 + xs ** 2) / (2 * s * s)) * r.uniform(0.2, 1.0)
    dents = blur(dents, 2)
    scr = np.zeros((N, N))
    for _ in range(900):                                  # scratches: whetstone, sand barrel and blows
        a = r.normal(0.6, 0.9)
        L = r.exponential(70) + 12
        cx, cy = r.random(2) * N
        t = np.arange(0, L, 0.7)
        bend = r.normal(0, 0.0012)
        xs = (cx + np.cos(a) * t - np.sin(a) * bend * t * t).astype(int) % N
        ys = (cy + np.sin(a) * t + np.cos(a) * bend * t * t).astype(int) % N
        scr[ys, xs] = np.maximum(scr[ys, xs], r.uniform(0.2, 1.0) * np.sin(np.pi * np.linspace(0.02, 0.98, len(t))))
    scr = blur(scr, 0.6)
    cloud = noise(N, 5, 51, 5, 0.55)
    pits = np.clip((noise(N, 40, 53, 3, 0.7) - 0.66) * 6, 0, 1) * np.clip((cloud - 0.45) * 4, 0, 1)
    rust = np.clip((noise(N, 6, 55, 5, 0.62) - 0.6) * 5, 0, 1)
    c = 0.70 + 0.05 * (cloud - 0.5) + 0.07 * scr - 0.12 * pits
    rgb = np.stack([c * (1 - 0.35 * rust) + 0.35 * rust * 0.46, c * (1 - 0.35 * rust) + 0.35 * rust * 0.33, c * (1 - 0.35 * rust) + 0.35 * rust * 0.24], 2)
    h = dents * 0.00016 - scr * 0.00005 - pits * 0.0002
    rough = 0.30 + 0.22 * cloud + 0.1 * scr + 0.3 * pits + 0.25 * rust
    metal = 1 - 0.55 * rust - 0.3 * pits
    return size, rgb, h, rough, metal


def _cells(cells, seed):
    """tiling Worley noise: distance to the nearest and the second nearest point"""
    r = np.random.default_rng(seed)
    pts = r.random((cells * cells, 2))
    gy, gx = np.divmod(np.arange(cells * cells), cells)
    pts = (np.stack([gy, gx], 1) + pts) / cells
    every = np.concatenate([pts + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)])
    from scipy.spatial import cKDTree
    q = (np.stack(np.mgrid[0:N, 0:N], 2).reshape(-1, 2) + 0.5) / N
    d, i = cKDTree(every).query(q, k=2)
    return d[:, 0].reshape(N, N) * cells, d[:, 1].reshape(N, N) * cells, (i[:, 0] % (cells * cells)).reshape(N, N)


def leather():
    size = 0.25
    a, b, _ = _cells(70, 61)
    c1, c2, _ = _cells(17, 62)
    grain = np.clip((b - a) * 2.2, 0, 1)
    crease = np.clip((c2 - c1) * 5, 0, 1)
    warp = noise(N, 5, 63, 4)
    crack = 1 - (1 - crease) * np.clip((warp - 0.45) * 4, 0, 1) * 0.8
    h = blur(grain, 0.8) * 0.00010 + crack * 0.00025 + noise(N, 20, 64, 3) * 0.0002
    wear = np.clip((noise(N, 6, 65, 5, 0.6) - 0.5) * 3, 0, 1)
    c = 0.52 + 0.1 * grain * 0.6 + 0.12 * (crack - 0.7) + 0.16 * wear + 0.06 * (noise(N, 3, 66) - 0.5)
    rough = 0.62 - 0.12 * grain * (1 - wear) + 0.15 * wear
    return size, c, h, rough, 0


def wood():
    """ash or oak along the picture's height"""
    size = 0.5
    y, x = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")
    wander = (noise(N, 3, 71, 3, 0.5, (1, 1)) - 0.5) * 0.09
    rings = np.sin(2 * np.pi * (x + wander) * 14 + 3 * noise(N, 4, 72, 2, 0.5, (1, 2)))
    late = np.clip(rings, 0, 1) ** 3
    pores = np.clip(noise(N, 14, 73, 2, 0.6, (1, 22)) - 0.55, 0, 1) * 3
    fine = noise(N, 10, 74, 3, 0.7, (1, 16))
    c = 0.66 - 0.16 * late - 0.16 * pores + 0.12 * (fine - 0.5) + 0.06 * (noise(N, 4, 75) - 0.5)
    rgb = np.stack([c * 1.0, c * 0.80, c * 0.56], 2)
    h = -pores * 0.0003 - late * 0.00008 + fine * 0.00012
    return size, rgb, h, 0.72 + 0.12 * pores - 0.08 * fine, 0


def strands(seed, locks, fine, wave):
    """hair and pelt: streaks down the picture gathered into locks"""
    y, x = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")
    shift = (noise(N, 5, seed, 3, 0.55) - 0.5) * wave
    xs = ((x + shift) * N).astype(int) % N
    ys = (y * N).astype(int)
    a = noise(N, 4, seed + 1, 3, 0.65, (1, locks))[ys, xs]
    b = noise(N, 6, seed + 2, 2, 0.7, (1, fine))[ys, xs]
    return a, b


def strokes(seed, many, long, wide, spread, flow, root=0.10, tip=1.0):
    """single hairs laid one over another, each dark at the root and light at the tip: a picture of tone, and of height"""
    from PIL import Image, ImageDraw
    r = np.random.default_rng(seed)
    m = int(long * N * 1.6) + 4
    k = 2                                        # drawn at twice the size, so thin hairs keep their edges
    im = Image.new("L", ((N + 2 * m) * k, (N + 2 * m) * k), int(root * 160))
    dr = ImageDraw.Draw(im)
    way = (noise(N, flow, seed + 1, 2, 0.5) - 0.5) * 2
    lift = noise(N, flow * 3, seed + 2, 2, 0.6)
    for i in range(many):
        x, y = r.random(2) * N
        gx, gy = int(x) % N, int(y) % N
        a = way[gy, gx] * spread * 1.6 + r.normal(0, spread * 0.45)
        L = long * N * r.uniform(0.6, 1.4)
        w = wide * N * r.uniform(0.6, 1.4)
        curl = r.normal(0, spread * 0.7)
        t = np.linspace(0, 1, 6)
        ang = a + curl * t
        px = x + np.concatenate([[0], np.cumsum(np.sin(ang[:-1]))]) * L / 5
        py = y + np.concatenate([[0], np.cumsum(np.cos(ang[:-1]))]) * L / 5
        shade = r.uniform(0.55, 1.0) * (0.55 + 0.6 * lift[gy, gx]) * tip
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if not (-m < x + ox < N + m and -m < y + oy < N + m):
                    continue
                for j in range(5):
                    q = ((px[j] + ox + m) * k, (py[j] + oy + m) * k), ((px[j + 1] + ox + m) * k, (py[j + 1] + oy + m) * k)
                    c = root + (shade - root) * ((j + 0.7) / 5) ** 0.8
                    dr.line(q, fill=int(np.clip(c, 0, 1) * 235), width=max(1, int(round(w * k * (1 - 0.6 * t[j + 1])))))
    im = im.crop((m * k, m * k, (N + m) * k, (N + m) * k)).resize((N, N), Image.BOX)
    return np.asarray(im).astype(float) / 235


def fur():
    size = 0.3
    a = strokes(81, 5200, 0.085, 0.0052, 0.34, 7, 0.10)
    return size, 0.10 + 0.62 * a, a * 0.010, 0.9 - 0.1 * a, 0


def hair():
    size = 0.2
    a = strokes(91, 5200, 0.26, 0.0042, 0.10, 5, 0.16)
    return size, 0.16 + 0.56 * a, a * 0.0030, 0.55 + 0.15 * (1 - a), 0


def hide():
    """a short coat, every hair lying the same way"""
    size = 0.25
    a = strokes(95, 26000, 0.045, 0.0024, 0.16, 6, 0.30)
    soft = noise(N, 5, 96, 4, 0.6, (1, 2.5))
    return size, 0.34 + 0.40 * a + 0.16 * (soft - 0.5), a * 0.00035, 0.5, 0


KINDS = [linen, wool, mail, steel, leather, wood, fur, hair, hide]


def make(fn, out):
    got = fn()
    size, c, h, rough, metal = got[:5]
    ao = got[5] if len(got) > 5 else occlusion(h, size)
    if c.ndim == 2:
        c = np.repeat(c[..., None], 3, 2)
    n = normal_of(h, size)
    metal = np.broadcast_to(metal, (N, N))
    rough = np.broadcast_to(np.clip(rough, 0.05, 1), (N, N))
    name = fn.__name__
    Image.fromarray((np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8)).save(out + "/" + name + "_c.png")
    Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(out + "/" + name + "_n.png")
    Image.fromarray((np.stack([ao, rough, metal], 2) * 255 + 0.5).astype(np.uint8)).save(out + "/" + name + "_orm.png")
    print(name, "tile", size, "colour", np.round(c.mean((0, 1)), 2), "steepest", round(float(np.degrees(np.arccos(n[..., 2].min())))), flush=True)


if __name__ == "__main__":
    out = sys.argv[1]
    want = sys.argv[2:]
    for k in KINDS:
        if not want or k.__name__ in want:
            make(k, out)
