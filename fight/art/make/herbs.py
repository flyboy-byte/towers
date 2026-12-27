"""Plants of the water's edge, the meadow and the wood from the side, sixteen on a page, put together from scanned leaves;
only flowers, stalks and seed heads are drawn. Writes herbs.jpg (colour) and herbs_r.jpg (slope, and what is plant and what
air). usage: herbs.py LEAVES OUT [PREVIEW]"""
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import pack
import sprays
from land import to_screen
from sprays import along, crooked
from swards import bent

CELL = sprays.CELL
TAU = 2 * np.pi
SCANS = {}


def of(name):
    if name not in SCANS:
        SCANS[name] = sprays.leaves(sys.argv[1], name)
    return SCANS[name]


SMALL = {}


def one(p, name, size, most=6):
    """any of a scan's soundest leaves, no finer than a leaf of that size needs"""
    i = int(p.r.integers(0, min(most, len(of(name)))))
    whole = of(name)[i]
    step = max(1, int(whole.shape[0] / (size * p.px) / 2.2))
    if (name, i, step) not in SMALL:
        SMALL[name, i, step] = whole if step == 1 else np.dstack([nd.uniform_filter(whole[..., k], step)[step // 2::step, step // 2::step] for k in range(6)])
    return SMALL[name, i, step]


def thin(leaf, k):
    return np.stack([nd.zoom(leaf[..., i], (1, k), order=1) for i in range(6)], -1)


def tinted(leaf, color, veins=1.0):
    """a scanned leaf in another colour: what it has of light and dark stays"""
    own = leaf[..., :3] / max(leaf[..., 1][leaf[..., 5] > 0.5].mean(), 0.05)
    out = leaf.copy()
    out[..., :3] = own.mean(2, keepdims=True) ** veins * np.asarray(color)
    return out


def some(r, color, spread=0.16):
    return np.asarray(color) * np.exp(r.normal(0, spread)) * np.exp(r.normal(0, 0.04, 3))


def footed(leaf, much=0.5):
    """darker at the foot, where the plant shades itself"""
    out = leaf.copy()
    out[..., :3] *= (1 - much + much * 1.25 * np.linspace(1, 0, leaf.shape[0]) ** 0.7)[:, None, None]
    return out


def strap(p, x, y, way, long, color, wide=0.012, much=0.0, light=1.0, foot=0.5):
    """a blade so long and so wide, bowed over"""
    r = p.r
    b = one(p, "blade", long, 99)
    h, w = b.shape[:2]
    kept = (b[..., 5] > 0.5).sum(1).max()
    k = wide / long * h / kept                            # how much wider than the scan
    b = np.stack([nd.zoom(b[..., i], (1, k), order=1) for i in range(6)], -1) if abs(k - 1) > 0.1 else b
    p.leaf(footed(bent(tinted(b, color), r, much), foot), x, y, way, long, light, 0.0, r.normal(0, 0.3))


def blot(p, x, y, reach, draw, turn=0.0, squash=1.0):
    """paints draw(u, v) -> covers, colour, slope around a place; u and v in metres"""
    if p.dry:
        return
    cx, cy = CELL / 2 + x * p.px, CELL - 1 - y * p.px
    k = reach * p.px + 2
    lo = np.maximum([int(cx - k), int(cy - k)], 0)
    hi = np.minimum([int(cx + k + 1), int(cy + k + 1)], CELL)
    if (hi - lo).min() <= 0:
        return
    yy, xx = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
    dx, dy = (xx - cx) / p.px, (cy - yy) / p.px
    ca, sa = np.cos(turn), np.sin(turn)
    u, v = dx * ca - dy * sa, (dx * sa + dy * ca) / squash
    a, c, s = draw(u, v)
    a = np.clip(a, 0, 1)
    box = (slice(lo[1], hi[1]), slice(lo[0], hi[0]))
    p.rgb[box] = p.rgb[box] * (1 - a[..., None]) + c * a[..., None]
    p.slope[box] = p.slope[box] * (1 - a[..., None]) + s * a[..., None]
    p.a[box] = np.maximum(p.a[box], a)


def flat(u, color):
    return np.broadcast_to(np.asarray(color, float), u.shape + (3,)).copy()


def rayed(p, size, petals, color, heart, heart_size, deep=0.25, notch=0.35):
    """a flower seen from above: petals round a heart"""
    px, turn = p.px, p.r.random() * 6
    def draw(u, v):
        d, th = np.hypot(u, v), np.arctan2(u, v) + turn
        lobe = np.abs(np.cos(th * petals / 2))
        a = (size * (1 - notch + notch * lobe ** 0.6) - d) * px + 0.5
        c = flat(u, color) * (1 - deep * (1 - lobe) ** 3 - 0.18 * (1 - d / size))[..., None]
        inner = np.clip((heart_size - d) * px + 0.5, 0, 1)[..., None]
        c = c * (1 - inner) + np.asarray(heart) * (0.75 + 0.5 * p.r.random(u.shape))[..., None] * inner
        return a, c, np.dstack([u, -v]) / size * 0.4
    return draw


def oval(p, wide, high, color, grain=0.15, light=0.5):
    px = p.px
    def draw(u, v):
        k = np.maximum(np.abs(v) - (high - wide) / 2, 0)
        d = np.hypot(u, k)
        a = (wide / 2 - d) * px + 0.5
        n = u / (wide / 2)
        c = flat(u, color) * (1 + grain * (p.r.random(u.shape) * 2 - 1))[..., None] * (1 - light * np.clip(np.abs(n), 0, 1) ** 2)[..., None]
        return a, c, np.dstack([n * 0.8, np.zeros_like(u)])
    return draw


def new(m, seed):
    p = sprays.Page(m, seed, [np.array([[-m * 0.485, 0.0], [m * 0.485, 0.0], [0.0, m * 0.975]])])
    p.turn, p.px = 0.0, CELL / m
    return p


GREEN = (0.085, 0.130, 0.036)


def reed():
    p = new(2.3, 1)
    r = p.r
    order = np.sort(r.random(30))
    for z in order:
        x = r.normal(0, 0.30)
        tall = r.uniform(1.35, 2.05) * (1 - 0.25 * min(abs(x) / 0.6, 1))
        line = crooked(r, (x, -0.02), x * 0.10 + r.normal(0.02, 0.045), tall, 6, 0.020, 0.05)
        old = r.random() < 0.08
        c = some(r, (0.27, 0.205, 0.100) if old else (0.130, 0.160, 0.058), 0.12) * (0.55 + 0.5 * z)
        p.stem(line, (0.0075, 0.0035), tuple(c))
        side = r.choice([-1, 1])
        for t in np.linspace(0.16, 0.93, 11):
            at, way = along(line, t + r.uniform(-0.02, 0.02))
            side = -side
            if t < 0.3 and r.random() < 0.6:
                continue
            c = some(r, (0.30, 0.225, 0.105) if old or t < 0.28 and r.random() < 0.4 else (0.084, 0.132, 0.044), 0.14) * (0.62 + 0.5 * z)
            strap(p, at[0], at[1], way + side * r.uniform(0.38, 0.75), r.uniform(0.28, 0.50) * (1.1 - 0.35 * t), c, r.uniform(0.016, 0.025), side * r.uniform(0.05, 0.32), 1.0, 0.15)
        if r.random() < 0.55:
            at, way = along(line, 1.0)
            c0 = some(r, (0.165, 0.128, 0.078), 0.12)
            for i in range(44):
                t = i / 44
                w = r.choice([-1, 1], p=[0.25, 0.75]) * r.uniform(0.15, 0.75) * (1.15 - t)
                strap(p, at[0] + np.sin(way) * 0.21 * t, at[1] + np.cos(way) * 0.21 * t - 0.03, way + w, r.uniform(0.05, 0.105) * (1.2 - 0.6 * t), c0 * r.uniform(0.7, 1.25), 0.0055, 0.15 * np.sign(w), 1.0, 0.0)
    return p


def reedmace():
    p = new(2.1, 2)
    r = p.r
    todo = [("leaf", r.random()) for _ in range(46)] + [("head", 0.25 + 0.7 * r.random()) for _ in range(8)]
    for what, z in sorted(todo, key=lambda q: q[1]):
        x = r.normal(0, 0.20)
        if what == "leaf":
            old = r.random() < 0.13
            c = some(r, (0.30, 0.215, 0.095) if old else (0.078, 0.122, 0.052), 0.12) * (0.60 + 0.5 * z)
            strap(p, x, -0.02, x * 0.45 + r.normal(0, 0.10), r.uniform(1.0, 1.85), c, r.uniform(0.013, 0.020), r.normal(0, 0.06), 1.0, 0.55)
        else:
            tall = r.uniform(1.35, 1.80)
            line = crooked(r, (x, -0.02), x * 0.3 + r.normal(0, 0.05), tall, 5, 0.012)
            p.stem(line, (0.009, 0.005), (0.150, 0.155, 0.060))
            at, way = along(line, 1.0)
            tip = at + np.array([np.sin(way), np.cos(way)]) * 0.20
            p.stem([at, tip], (0.0045, 0.0025), (0.26, 0.19, 0.095))
            mid = at - np.array([np.sin(way), np.cos(way)]) * 0.045
            blot(p, mid[0], mid[1], 0.12, oval(p, r.uniform(0.022, 0.028), r.uniform(0.15, 0.20), some(r, (0.088, 0.044, 0.020), 0.1), 0.22, 0.6), way)
    return p


def iris():
    p = new(1.2, 3)
    r = p.r
    for f, z in enumerate(np.linspace(0.05, 1, 11)):
        x = r.normal(0, 0.17)
        lean = x * 0.6 + r.normal(0, 0.08)
        for i in range(6):
            way = lean + (i - 2.5) * 0.085 + r.normal(0, 0.02)
            c = some(r, (0.33, 0.24, 0.10) if r.random() < 0.05 else (0.080, 0.142, 0.050), 0.10) * (0.60 + 0.5 * z)
            strap(p, x + (i - 2.5) * 0.008, -0.01, way, r.uniform(0.55, 1.0) * (1 - 0.10 * abs(i - 2.5)), c, r.uniform(0.022, 0.031), r.normal(0, 0.07) + 0.10 * np.sign(way) * (r.random() < 0.3), 1.0, 0.5)
        if f in (4, 7, 10):
            line = crooked(r, (x, 0), lean, r.uniform(0.80, 1.0), 4, 0.02)
            p.stem(line, (0.008, 0.005), (0.09, 0.14, 0.05))
            at, way = along(line, 1.0)
            for w in (-1.9, 1.9, -0.7, 0.75, 0.0):
                p.leaf(tinted(one(p, "elliptic", 0.06), some(r, (0.70, 0.46, 0.022), 0.08), 0.6), at[0], at[1], way + w + r.normal(0, 0.15), r.uniform(0.045, 0.065), 1.0, r.normal(0, 0.5))
    return p


def rush():
    p = new(0.95, 4)
    r = p.r
    for z in np.sort(r.random(230)):
        x = r.normal(0, 0.050)
        way = x * 4.0 + r.normal(0, 0.16)
        tall = r.uniform(0.34, 0.84) * (1 - 0.25 * min(abs(way), 1))
        old = r.random() < 0.13
        c = some(r, (0.27, 0.205, 0.095) if old else (0.066, 0.104, 0.036), 0.16) * (0.45 + 0.65 * z)
        line = crooked(r, (x, -0.01), way, tall, 5, 0.02, 0.18 * np.sign(way) * r.random())
        p.stem(line, (0.0036, 0.0020), tuple(c))
        if r.random() < 0.30 and tall > 0.5:
            at, w = along(line, r.uniform(0.74, 0.84))
            for i in range(9):
                blot(p, at[0] + r.normal(0, 0.007), at[1] + r.normal(0, 0.010), 0.01, oval(p, 0.005, 0.008, (0.150, 0.092, 0.040)), r.random() * 3)
    return p


def undergrown(p, count, tall, spread, color=GREEN):
    """the grass a flower stands in"""
    r = p.r
    for z in np.sort(r.random(count)):
        x = r.normal(0, spread)
        strap(p, x, -0.005, x * 1.2 + r.normal(0, 0.28), r.uniform(*tall), some(r, color, 0.2) * (0.5 + 0.55 * z), r.uniform(0.003, 0.005), r.normal(0, 0.12), 1.0, 0.6)


def flowers(m, seed, count, tall, spread, head, stalk=(0.100, 0.135, 0.048), leaves=None, grass=46):
    p = new(m, seed)
    r = p.r
    undergrown(p, grass, (0.10 * m / 0.62, 0.30 * m / 0.62), spread * 0.9)
    for z in np.sort(r.random(count)):
        x = r.normal(0, spread)
        line = crooked(r, (x, 0), x * 0.8 + r.normal(0, 0.13), r.uniform(*tall), 5, 0.06)
        p.stem(line, (0.0032, 0.0022), tuple(some(r, stalk, 0.1) * (0.65 + 0.4 * z)))
        if leaves:
            for t in np.linspace(0.06, 0.70, leaves[3]):
                at, way = along(line, t)
                p.leaf(tinted(one(p, leaves[0], leaves[2][1]), some(r, leaves[1], 0.15) * (0.6 + 0.45 * z)), at[0], at[1], way + r.choice([-1, 1]) * r.uniform(0.5, 1.1), r.uniform(*leaves[2]) * (1.25 - t), 1.0, r.normal(0, 0.5), r.normal(0, 0.5))
        head(p, line, z)
    return p


def daisy():
    def head(p, line, z):
        r = p.r
        at, way = along(line, 1.0)
        if r.random() < 0.12:
            blot(p, at[0], at[1], 0.02, oval(p, 0.012, 0.012, (0.20, 0.19, 0.06)), way)
            return
        s = r.uniform(0.0145, 0.0205)
        c = np.array((0.42, 0.42, 0.36)) * r.uniform(0.74, 1.0)
        blot(p, at[0], at[1], 0.03, rayed(p, s, r.integers(12, 17), c, (0.46, 0.29, 0.020), s * 0.40, 0.62, 0.34), way + r.normal(0, 0.5), r.uniform(0.24, 0.92))
    return flowers(0.66, 5, 15, (0.34, 0.60), 0.115, head, leaves=("blade", (0.075, 0.115, 0.034), (0.03, 0.06), 6))


def buttercup():
    def head(p, line, z):
        r = p.r
        for t in (1.0, 0.72):
            at, way = along(line, t)
            if t < 1:
                side = r.choice([-1, 1])
                twig = crooked(r, at, way + side * 0.5, r.uniform(0.07, 0.14), 3, 0.05, -side * 0.3)
                p.stem(twig, (0.002, 0.0016), (0.10, 0.135, 0.045))
                at, way = along(twig, 1.0)
            s = r.uniform(0.0085, 0.0115)
            blot(p, at[0], at[1], 0.02, rayed(p, s, 5, np.array((0.70, 0.47, 0.022)) * r.uniform(0.8, 1.0), (0.55, 0.42, 0.03), s * 0.32, 0.25, 0.22), way + r.normal(0, 0.4), r.uniform(0.45, 0.95))
    return flowers(0.62, 6, 22, (0.30, 0.55), 0.125, head, leaves=("maple", (0.070, 0.112, 0.030), (0.022, 0.040), 5))


def parsley():
    p = new(1.15, 7)
    r = p.r
    undergrown(p, 40, (0.2, 0.45), 0.16)
    for z in np.linspace(0.05, 1, 7):
        x = r.normal(0, 0.10)
        line = crooked(r, (x, 0), x * 0.8 + r.normal(0, 0.10), r.uniform(0.72, 0.98), 5, 0.06)
        c = tuple(some(r, (0.110, 0.140, 0.052), 0.1) * (0.65 + 0.4 * z))
        p.stem(line, (0.008, 0.004), c)
        # leaves cut finer and finer
        for t in (0.08, 0.20, 0.34, 0.48):
            at, way = along(line, t)
            side = r.choice([-1, 1])
            rib = crooked(r, at, way + side * r.uniform(0.7, 1.1), r.uniform(0.20, 0.32) * (1.2 - t), 5, 0.06, side * 0.4)
            p.stem(rib, (0.003, 0.0015), c)
            for f in np.linspace(0.25, 1.0, 9):
                a, w = along(rib, f)
                for s in (-1, 1):
                    for k in range(4):
                        q = a + np.array([np.sin(w + s * 0.9), np.cos(w + s * 0.9)]) * 0.013 * (k + 0.4) * (1.35 - f)
                        p.leaf(tinted(one(p, "elliptic", 0.026), some(r, (0.072, 0.118, 0.034), 0.15) * (0.6 + 0.45 * z)), q[0], q[1], w + s * (0.9 + (0.6 if k % 2 else -0.5)), 0.026 * (1.3 - 0.6 * f), 1.0)
        shoots = [(line, 1.0)]
        for t in (0.50, 0.62, 0.73, 0.84):
            at, way = along(line, t)
            side = r.choice([-1, 1])
            s = crooked(r, at, way + side * r.uniform(0.40, 0.75), r.uniform(0.13, 0.30), 4, 0.05, -side * 0.45)
            p.stem(s, (0.004, 0.0025), c)
            shoots.append((s, 0.8))
            if r.random() < 0.6:
                at, way = along(s, 0.55)
                s = crooked(r, at, way - side * r.uniform(0.4, 0.7), r.uniform(0.07, 0.13), 4, 0.05, side * 0.4)
                p.stem(s, (0.0025, 0.002), c)
                shoots.append((s, 0.6))
        # a head is a plate of little plates, each on its own ray, with air between them; it is seen from a little above
        for s, big in shoots:
            at, way = along(s, 1.0)
            wide = r.uniform(0.030, 0.043) * big
            rays = [(0.0, 0.0)] + [(TAU * (i + r.uniform(-0.2, 0.2)) / 5, 0.48) for i in range(5)] + [(TAU * (i + 0.5 + r.uniform(-0.2, 0.2)) / 9, 1.0) for i in range(9)]
            rays.sort(key=lambda q: -np.sin(q[0]) * q[1])
            for th, rho in rays:
                back = np.sin(th) * rho                       # far side first, and darker
                q = at + np.array([np.cos(th) * rho * wide, 0.030 * big + back * wide * 0.34 - 0.010 * rho * rho * big])
                p.stem([at, q], (0.0011, 0.0009), tuple(np.asarray(c) * 0.9))
                lit = 0.72 - 0.16 * back + 0.14 * r.normal()
                blot(p, q[0], q[1] - 0.0015, 0.008, oval(p, 0.0105 * big, 0.0052 * big, (0.150, 0.180, 0.085), 0.1, 0.3))
                for _ in range(7):
                    d = q + r.normal(0, 1, 2) * np.array([0.0042, 0.0016]) * big
                    v = np.array((0.48, 0.49, 0.39)) * np.clip(lit + r.normal(0, 0.10), 0.35, 1.0)
                    blot(p, d[0], d[1], 0.004, oval(p, 0.0031, 0.0027, v, 0.1, 0.25))
    return p


def poppy():
    def head(p, line, z):
        r = p.r
        at, way = along(line, 1.0)
        if r.random() < 0.25:
            blot(p, at[0], at[1], 0.02, oval(p, 0.013, 0.021, (0.150, 0.165, 0.080), 0.1), way)
            return
        s = r.uniform(0.024, 0.033)
        phase = r.random(4) * 6
        def draw(u, v):
            d, th = np.hypot(u, v), np.arctan2(u, v)
            edge = s * (0.86 + 0.07 * np.cos(2 * th + phase[0]) + 0.05 * np.cos(5 * th + phase[1]) + 0.03 * np.cos(11 * th + phase[2]))
            a = (edge - d) * p.px + 0.5
            fold = 0.5 + 0.5 * np.cos(2 * th + phase[0] + 0.8)
            c = flat(u, (0.33, 0.024, 0.014)) * (0.55 + 0.45 * fold + 0.25 * d / s)[..., None]
            dark = np.clip(1 - d / (s * 0.30), 0, 1)[..., None] ** 0.6
            return a, c * (1 - dark) + np.array((0.020, 0.014, 0.016)) * dark, np.dstack([np.cos(th * 9 + phase[3]) * 0.25 + u / s * 0.4, -v / s * 0.5])
        blot(p, at[0], at[1], 0.05, draw, way + r.normal(0, 0.4), r.uniform(0.5, 0.95))
    return flowers(0.66, 8, 13, (0.32, 0.58), 0.12, head, (0.105, 0.130, 0.055), ("oak", (0.072, 0.105, 0.040), (0.05, 0.09), 5))


def thistle():
    p = new(1.05, 9)
    r = p.r
    undergrown(p, 40, (0.15, 0.4), 0.15)
    for z in np.linspace(0.05, 1, 8):
        x = r.normal(0, 0.12)
        line = crooked(r, (x, 0), x * 0.6 + r.normal(0, 0.08), r.uniform(0.60, 0.92), 5, 0.05)
        c = some(r, (0.095, 0.120, 0.055), 0.1) * (0.65 + 0.4 * z)
        p.stem(line, (0.008, 0.005), tuple(c))
        shoots = [line]
        for t in (0.55, 0.68, 0.80):
            at, way = along(line, t)
            side = r.choice([-1, 1])
            s = crooked(r, at, way + side * r.uniform(0.5, 0.8), r.uniform(0.12, 0.24), 4, 0.05, -side * 0.5)
            p.stem(s, (0.005, 0.004), tuple(c))
            shoots.append(s)
        for t in np.linspace(0.04, 0.88, 13):
            at, way = along(line, t)
            leaf = tinted(one(p, "oak", 0.15), some(r, (0.074, 0.104, 0.050), 0.14) * (0.6 + 0.45 * z))
            p.leaf(thin(leaf, 0.55), at[0], at[1], way + r.choice([-1, 1]) * r.uniform(0.6, 1.2), r.uniform(0.10, 0.17) * (1.3 - 0.8 * t), 1.0, r.normal(0, 0.4), r.normal(0, 0.5))
        for s in shoots:
            at, way = along(s, 1.0)
            for i in range(26):
                w = way + r.normal(0, 0.42)
                q = at + np.array([np.sin(way), np.cos(way)]) * 0.012
                p.stem([q, q + np.array([np.sin(w), np.cos(w)]) * r.uniform(0.017, 0.026)], (0.0020, 0.0016), tuple(some(r, (0.20, 0.062, 0.205), 0.2)))
            blot(p, at[0], at[1] + 0.003, 0.03, oval(p, 0.020, 0.026, some(r, (0.105, 0.115, 0.060), 0.1), 0.35), way)
    return p


def dock():
    p = new(1.0, 10)
    r = p.r
    undergrown(p, 34, (0.12, 0.34), 0.16)
    for z in np.linspace(0, 0.8, 17):
        x = r.normal(0, 0.05)
        way = x * 9 + r.normal(0, 0.55)
        leaf = tinted(one(p, "elliptic", 0.3), some(r, (0.20, 0.100, 0.038) if r.random() < 0.10 else (0.076, 0.124, 0.036), 0.14) * (0.62 + 0.45 * z))
        p.leaf(footed(leaf, 0.3), x, 0.02 * r.random(), way, r.uniform(0.20, 0.34), 1.0, r.normal(0, 0.4), r.normal(0, 0.5))
    for z in np.linspace(0.2, 1, 5):
        x = r.normal(0, 0.09)
        line = crooked(r, (x, 0), x * 0.9 + r.normal(0, 0.08), r.uniform(0.62, 0.90), 5, 0.04)
        p.stem(line, (0.008, 0.004), (0.120, 0.080, 0.042))
        shoots = [(line, 0.45)]
        for t in (0.42, 0.52, 0.62, 0.72):
            at, way = along(line, t)
            side = r.choice([-1, 1])
            s = crooked(r, at, way + side * 0.45, r.uniform(0.12, 0.22), 4, 0.04, -side * 0.3)
            shoots.append((s, 0.1))
        for s, start in shoots:
            long = np.linalg.norm(np.diff(np.asarray(s), axis=0), axis=1).sum()
            for t in np.linspace(start, 1.0, int(long * (1 - start) / 0.0033)):
                at, way = along(s, t)
                wide = 0.013 * (1.1 - 0.75 * t)
                blot(p, at[0] + r.normal(0, wide), at[1] + r.normal(0, 0.004), 0.01, oval(p, r.uniform(0.005, 0.009), r.uniform(0.006, 0.010), some(r, (0.098, 0.056, 0.032), 0.22) * (0.65 + 0.4 * z)), r.random() * 3)
    return p


def nettle():
    p = new(1.15, 11)
    r = p.r
    for z in np.sort(r.random(22)):
        x = r.normal(0, 0.19)
        line = crooked(r, (x, 0), x * 0.35 + r.normal(0, 0.07), r.uniform(0.60, 1.0), 6, 0.035)
        p.stem(line, (0.006, 0.003), tuple(some(r, (0.090, 0.110, 0.042), 0.1) * (0.6 + 0.45 * z)))
        for i, t in enumerate(np.linspace(0.14, 1.0, 11)):
            at, way = along(line, t)
            young = max(t - 0.7, 0) / 0.3
            c = np.array((0.050, 0.086, 0.026)) * (1 - young) + np.array((0.092, 0.142, 0.040)) * young
            size = 0.100 * (1.05 - 0.62 * t ** 3)
            for side in ((-1, 1) if i % 2 else (-0.55, 0.6)):
                p.leaf(thin(tinted(one(p, "beech", size), some(r, c, 0.13) * (0.60 + 0.45 * z)), 0.62), at[0], at[1], way + side * r.uniform(1.25, 1.95) * (1 - 0.4 * young), size * r.uniform(0.8, 1.1), 1.0, r.normal(0, 0.5), r.normal(0, 0.4))
            if 0.45 < t < 0.9 and r.random() < 0.6:
                for side in (-1, 1):
                    p.stem([at, at + np.array([side * 0.022, -0.020 - 0.02 * r.random()])], (0.0035, 0.0020), (0.145, 0.150, 0.070))
    return p


def bramble():
    p = new(1.35, 12)
    r = p.r
    todo = []
    for k in range(24):
        side = 1 if k % 2 else -1
        x = r.uniform(-0.38, 0.38) - side * 0.12
        z = r.random()
        line = crooked(r, (x, -0.01), side * r.uniform(-0.25, 0.30), r.uniform(0.55, 1.0) * (1 - 0.4 * abs(x)), 8, 0.10, side * r.uniform(0.7, 2.3))
        line = [np.array([np.clip(q[0], -0.61, 0.61), max(q[1], 0.02)]) for q in line]
        todo.append((z, line))
    for z, line in sorted(todo, key=lambda q: q[0]):
        p.stem(line, (0.007, 0.0035), tuple(some(r, (0.115, 0.055, 0.038), 0.15)))
        for i, t in enumerate(np.linspace(0.10, 1.0, 15)):
            at, way = along(line, t)
            side = 1 if i % 2 else -1
            w = way + side * r.uniform(0.6, 1.1)
            stalk = at + np.array([np.sin(w), np.cos(w)]) * 0.030
            p.stem([at, stalk], (0.0025, 0.002), (0.10, 0.09, 0.04))
            pick = r.random()
            c = (0.17, 0.060, 0.026) if pick < 0.02 else (0.180, 0.150, 0.042) if pick < 0.055 else (0.050, 0.082, 0.026)
            for d, big in ((-1.25, 0.8), (1.25, 0.8), (0.0, 1.0)):
                p.leaf(tinted(one(p, "beech", 0.07), some(r, c, 0.14) * (0.52 + 0.55 * z)), stalk[0], stalk[1], w + d + r.normal(0, 0.12), 0.066 * big * r.uniform(0.85, 1.2), 1.0, r.normal(0, 0.6), r.normal(0, 0.5))
        if r.random() < 0.55:
            at, way = along(line, r.uniform(0.7, 1.0))
            for _ in range(12):
                q = at + r.normal(0, 0.022, 2)
                c = (0.018, 0.012, 0.020) if r.random() < 0.8 else (0.20, 0.028, 0.020)
                blot(p, q[0], q[1], 0.012, oval(p, 0.013, 0.015, c, 0.6, 0.5), r.random() * 3)
    return p


def frond(m, seed, tall, shape, pinna, color, parts):
    """one fern leaf, stretched out flat. shape(t): how long the side leaves are at t of its length"""
    p = new(m, seed)
    r = p.r
    line = crooked(r, (0, -0.01), 0.0, tall, 7, 0.018)
    p.stem(line, (0.0085, 0.0025), (0.150, 0.125, 0.055))
    side_leaves = []
    for i, t in enumerate(np.linspace(parts[1], 0.985, parts[0])):
        at, way = along(line, t)
        for side in (-1, 1):
            side_leaves.append((r.random(), at, way, side, t))
    for z, at, way, side, t in sorted(side_leaves, key=lambda q: q[0]):
        long = shape(t) * tall * r.uniform(0.90, 1.06)
        if long < 0.012:
            continue
        rib = crooked(r, at, way + side * (1.42 - 0.50 * t), long, 5, 0.03, -side * 0.20)
        p.stem(rib, (0.0032, 0.0014), (0.135, 0.135, 0.050))
        brown = r.random() < 0.05
        c0 = some(r, (0.26, 0.145, 0.050) if brown else color, 0.09) * (0.72 + 0.36 * z)
        n = max(3, int(long / pinna[0]))
        for j in range(n):
            f = (j + 0.4) / n
            a, w = along(rib, f)
            for s in (-1, 1):
                size = pinna[1] * (1.12 - 0.80 * f ** 1.5) * min(1.0, 0.45 + long / 0.28)
                p.leaf(tinted(one(p, "elliptic", size), some(r, c0, 0.06)), a[0], a[1], w + s * 1.15, size, 1.0, r.normal(0, 0.25), r.normal(0, 0.25))
        a, w = along(rib, 1.0)
        p.leaf(tinted(one(p, "elliptic", pinna[1] * 0.5), c0), a[0], a[1], w, pinna[1] * 0.5, 1.0)
    return p


def bracken():
    return frond(1.25, 13, 1.18, lambda t: 0.50 * (1 - t) ** 0.82 * min(1, (t - 0.12) * 9), (0.0150, 0.046), (0.092, 0.142, 0.034), (17, 0.17))


def fern():
    return frond(0.95, 14, 0.90, lambda t: 0.205 * np.sin(np.pi * min(max((t - 0.04) / 0.98, 0), 1) ** 0.72) ** 0.8, (0.0085, 0.021), (0.066, 0.122, 0.032), (30, 0.13))


def ivy():
    p = new(0.9, 15)
    r = p.r
    todo = []
    for k in range(26):
        a = k / 26 * 2 * np.pi + r.normal(0, 0.2)
        line = crooked(r, (r.normal(0, 0.05), 0.45 + r.normal(0, 0.05)), a, r.uniform(0.16, 0.41), 6, 0.22)
        todo.append(line)
    spots = []
    for line in todo:
        p.stem(line, (0.004, 0.002), (0.070, 0.050, 0.030))
        for t in np.linspace(0.02, 1.0, 13):
            at, way = along(line, t)
            spots.append((r.random() - 0.25 * t, at, way, t))
    for z, at, way, t in sorted(spots, key=lambda q: q[0]):
        c = (0.090, 0.130, 0.040) if t > 0.8 else (0.044, 0.078, 0.026)
        p.leaf(tinted(one(p, "maple", 0.07), some(r, c, 0.16) * (0.70 + 0.35 * max(z, 0)), 1.3), at[0], at[1], way + r.normal(0, 1.0), r.uniform(0.045, 0.072) * (1.1 - 0.3 * t), 1.0, r.normal(0, 0.3), r.normal(0, 0.3))
    return p


def sapling():
    p = new(1.5, 16)
    r = p.r
    line = crooked(r, (0, -0.01), 0.05, 1.32, 8, 0.07)
    p.stem(line, (0.014, 0.004), (0.120, 0.100, 0.075))
    todo = [line]
    side = 1
    for t in np.linspace(0.18, 0.92, 13):
        at, way = along(line, t)
        side = -side
        todo.append(crooked(r, at, way + side * r.uniform(0.75, 1.15), r.uniform(0.38, 0.62) * (1.2 - t * 0.85), 6, 0.10, -side * 0.35))
    spots = []
    for i, s in enumerate(todo):
        if i:
            p.stem(s, (0.006, 0.002), (0.105, 0.085, 0.060))
        long = np.linalg.norm(np.diff(np.asarray(s), axis=0), axis=1).sum()
        n = int(long / 0.034)
        for j in range(n):
            f = (j + 1) / n
            if i == 0 and f < 0.35:
                continue
            at, way = along(s, f)
            spots.append((r.random(), at, way + (0 if j == n - 1 else (1 if j % 2 else -1) * r.uniform(0.7, 1.05))))
    for z, at, way in sorted(spots, key=lambda q: q[0]):
        p.leaf(tinted(one(p, "beech", 0.08), some(r, (0.078, 0.122, 0.030), 0.14) * (0.66 + 0.4 * z)), at[0], at[1], way, r.uniform(0.058, 0.088), 1.0, r.normal(0, 0.35), r.normal(0, 0.35))
    return p


PLANTS = [reed, reedmace, iris, rush, daisy, buttercup, parsley, poppy, thistle, dock, nettle, bramble, bracken, fern, ivy, sapling]


def drawn(i):
    p = PLANTS[i]()
    a, light, s = p.a, p.rgb, p.slope
    half = lambda x: (x[::2, ::2] + x[1::2, ::2] + x[::2, 1::2] + x[1::2, 1::2]) / 4
    a2 = half(a)
    w = np.maximum(a2, 1e-4)[..., None]
    light, s2 = half(light * a[..., None]) / w, half(s * a[..., None]) / w
    near = nd.distance_transform_edt(a2 < 0.3, return_distances=False, return_indices=True)
    light, s2 = light[near[0], near[1]], s2[near[0], near[1]]
    a2[:, :3] = a2[:, -3:] = 0
    a2[:6] = 0
    return light, s2, a2, "%-9s %.2f m covers %.2f, %s" % (PLANTS[i].__name__, CELL / p.px, (a2 > 0.5).mean(), light[a2 > 0.5].mean(0).round(3))


if __name__ == "__main__":
    with Pool(4) as pool:
        cells = pool.map(drawn, range(16), 1)
    page = lambda k: np.concatenate([np.concatenate([cells[4 * j + i][k] for i in range(4)], 1) for j in range(4)], 0)
    for c in cells:
        print(c[3])
    light, s, a = page(0), page(1), page(2)
    n = np.dstack([s, np.ones_like(a)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    color = to_screen(np.clip(light, 0, 1))
    pack.picture(color, sys.argv[2] + "/herbs.jpg", 86)
    pack.picture(np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, a]), sys.argv[2] + "/herbs_r.jpg", 86)
    if len(sys.argv) > 3:
        x = color * a[..., None] + 0.62 * (1 - a[..., None])
        Image.fromarray((x * 255).astype(np.uint8)).save(sys.argv[3])
