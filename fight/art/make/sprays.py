"""Twigs with their leaves on, put together from scanned leaves: one page for every kind of tree, four twigs on a page,
their feet at the middle of the bottom edge. Writes NAME.jpg (colour) and NAME_r.jpg (red and green the slope, blue what
is leaf and what is air). usage: sprays.py LEAVES BARK OUT [name ...]"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import pack
from land import to_light, to_screen, toned

CELL = 1024                     # drawn at twice the size they are kept at

# scan, metres across one twig's square, mean linear colour, spread of hue kept
KINDS = {
    "oak": ("oak", 1.25, (0.066, 0.090, 0.021), 0.85),
    "maple": ("maple", 1.45, (0.070, 0.098, 0.020), 0.75),
    "beech": ("beech", 1.15, (0.060, 0.088, 0.022), 0.8),
    "thorn": ("oak", 0.62, (0.056, 0.078, 0.020), 0.8),
    "hazel": ("round", 1.15, (0.074, 0.092, 0.022), 0.7),
    "pine": ("pine", 0.90, (0.058, 0.071, 0.033), 0.75),
    "fir": ("fir", 1.20, (0.044, 0.061, 0.027), 0.8),
}


def leaves(folder, name):
    """the single leaves of a scan, each upright on its stalk"""
    c = np.asarray(Image.open("%s/%s.albedo.avif" % (folder, name)).convert("RGBA")).astype(np.float32) / 255
    s = np.asarray(Image.open("%s/%s.normal.avif" % (folder, name)).convert("RGB")).astype(np.float32) / 255 * 2 - 1
    lab, _ = nd.label(c[..., 3] > 0.5)
    out = []
    for i, box in enumerate(nd.find_objects(lab)):
        if (box[0].stop - box[0].start) * (box[1].stop - box[1].start) < 9000:
            continue
        own = nd.binary_dilation(lab[box] == i + 1, iterations=2)
        a = c[box][..., 3] * own
        rgb = c[box][..., :3]
        # the leaf's own colour runs on past its edge, so no pale rim is left when it is made small
        near = nd.distance_transform_edt(a < 0.9, return_distances=False, return_indices=True)
        rgb = rgb[near[0], near[1]]
        n = s[box][near[0], near[1]]
        out.append(np.dstack([rgb, n[..., 0], -n[..., 1], a]))
    # the soundest first
    out.sort(key=lambda x: -x[..., 5].mean())
    return out


class Page:
    """One twig. Drawn twice: first dry, to see how far it spreads, then stood upright and drawn to fill its square."""
    def __init__(self, metres, seed, spread=None):
        self.m = metres
        self.dry = spread is None
        self.seen = []
        self.turn, zoom = (0.0, 1.0) if self.dry else self._fit(spread, metres)
        self.px = CELL / metres * zoom
        self.rgb = np.zeros((CELL, CELL, 3), np.float32)
        self.slope = np.zeros((CELL, CELL, 2), np.float32)
        self.a = np.zeros((CELL, CELL), np.float32)
        self.r = np.random.default_rng(seed)

    @staticmethod
    def _fit(pts, m):
        p = np.concatenate(pts)
        turn = np.arctan2(p[:, 0].mean(), p[:, 1].mean())
        for _ in range(6):
            x, y = p[:, 0] * np.cos(turn) - p[:, 1] * np.sin(turn), p[:, 0] * np.sin(turn) + p[:, 1] * np.cos(turn)
            turn += 0.5 * np.arctan2((x.max() + x.min()) / 2, y.max())
        x, y = p[:, 0] * np.cos(turn) - p[:, 1] * np.sin(turn), p[:, 0] * np.sin(turn) + p[:, 1] * np.cos(turn)
        return turn, min(0.485 * m / np.abs(x).max(), 0.975 * m / y.max())

    def _at(self, x, y):
        c, s = np.cos(self.turn), np.sin(self.turn)
        return x * c - y * s, x * s + y * c

    def leaf(self, what, x, y, way, size, light=1.0, tilt=0.0, roll=0.0, tint=None, upright=True):
        """what: a leaf. x, y in metres from the foot of the twig, up is up. way: where the tip points, 0 is up, to the
        right is more. tilt: how far the tip leans to or from the eye. roll: about its own rib. shadow falls on what is
        already there"""
        h, w = what.shape[:2]
        x, y = self._at(x, y)
        way -= self.turn
        if self.dry:
            up, out = np.array([np.sin(way), np.cos(way)]) * size, np.array([np.cos(way), -np.sin(way)]) * size * w / h * 0.42
            self.seen.append(np.array([x, y]) + np.array([up * 0.96, up * 0.6 + out, up * 0.6 - out]))
            return
        k = size * self.px / h
        sy, sx = k * np.cos(tilt), k * np.cos(roll)
        ca, sa = np.cos(way), np.sin(way)
        # leaf (u from the rib, v from the stalk) to page
        m = np.array([[ca * sx, sa * sy], [sa * sx, -ca * sy]])        # columns: along u, along v (towards the tip)
        foot = np.array([CELL / 2 + x * self.px, CELL - 1 - y * self.px])
        corners = np.array([[-w / 2, 0], [w / 2, 0], [-w / 2, h], [w / 2, h]]) @ m.T + foot
        lo = np.maximum(np.floor(corners.min(0)).astype(int) - 6, 0)
        hi = np.minimum(np.ceil(corners.max(0)).astype(int) + 7, CELL)
        if (hi - lo).min() <= 1:
            return
        yy, xx = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
        uv = np.stack([xx - foot[0], yy - foot[1]], -1) @ np.linalg.inv(m).T
        at = np.stack([h - 1 - uv[..., 1], uv[..., 0] + w / 2])
        # sharp enough at half size: shrink the leaf first where it is much too fine
        step = max(1, int(round(1 / k * 0.8)))
        src = what[::step, ::step] if step > 1 else what
        if step > 1:
            src = np.dstack([nd.uniform_filter(what[..., i], step)[::step, ::step] for i in range(6)])
            at = at / step
        got = np.stack([nd.map_coordinates(src[..., i], at, order=1, mode="constant" if i == 5 else "nearest") for i in range(6)], -1)
        a = np.clip((got[..., 5] - 0.5) * 2.2 + 0.5, 0, 1)
        box = (slice(lo[1], hi[1]), slice(lo[0], hi[0]))
        shade = nd.shift(nd.uniform_filter(a, 9), (7, -4), order=1) * 0.42
        self.rgb[box] *= (1 - shade * (1 - a))[..., None]
        c = got[..., :3] * light
        if tint is not None:
            c = c * tint
        nx, ny = got[..., 3], got[..., 4]
        sx_, sy_ = nx * ca - ny * sa, nx * sa + ny * ca
        lean = np.array([np.sin(roll) * ca + np.sin(tilt) * sa, np.sin(roll) * sa - np.sin(tilt) * ca])
        s = np.stack([sx_ + lean[0], sy_ + lean[1]], -1)
        self.rgb[box] = self.rgb[box] * (1 - a[..., None]) + c * a[..., None]
        self.slope[box] = self.slope[box] * (1 - a[..., None]) + s * a[..., None]
        self.a[box] = np.maximum(self.a[box], a)

    def stem(self, pts, thick, color=(0.10, 0.075, 0.05)):
        """a bare twig along points (metres), thick at the foot and thin at the tip"""
        if self.dry:
            return
        pts = np.stack(self._at(*np.asarray(pts, float).T), 1)
        n = 260
        t = np.linspace(0, 1, n)
        k = np.linspace(0, 1, len(pts))
        x = CELL / 2 + np.interp(t, k, pts[:, 0]) * self.px
        y = CELL - 1 - np.interp(t, k, pts[:, 1]) * self.px
        w = np.maximum(np.interp(t, [0, 1], thick) * self.px, 2.2)
        for i in range(n):
            r = w[i] / 2
            lo = np.maximum([int(x[i] - r - 1), int(y[i] - r - 1)], 0)
            hi = np.minimum([int(x[i] + r + 2), int(y[i] + r + 2)], CELL)
            if (hi - lo).min() <= 0:
                continue
            yy, xx = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
            d = np.hypot(xx - x[i], yy - y[i]) / r
            a = np.clip((1 - d) * r + 0.5, 0, 1)
            box = (slice(lo[1], hi[1]), slice(lo[0], hi[0]))
            c = np.array(color) * (0.9 + 0.2 * self.r.random())
            self.rgb[box] = self.rgb[box] * (1 - a[..., None]) + c * a[..., None]
            self.slope[box] = self.slope[box] * (1 - a[..., None])
            self.a[box] = np.maximum(self.a[box], a)


def along(pts, t):
    pts = np.asarray(pts, float)
    i = min(int(t * (len(pts) - 1)), len(pts) - 2)
    f = t * (len(pts) - 1) - i
    d = pts[i + 1] - pts[i]
    return pts[i] + d * f, np.arctan2(d[0], d[1])


def crooked(r, start, way, length, n, wander, turn=0.0):
    pts = [np.array(start, float)]
    for i in range(n):
        way += r.normal(0, wander) + turn / n
        pts.append(pts[-1] + np.array([np.sin(way), np.cos(way)]) * length / n)
    return pts


def look(r, spread=0.18):
    l = np.exp(r.normal(0, spread))
    return l, np.array([np.exp(r.normal(0.0, 0.07)), 1.0, np.exp(r.normal(0, 0.10))])


def oak(p, L, k, size=(0.085, 0.125), reach=0.78, tufts=9):
    """leaves crowd at the ends of the shoots"""
    r = p.r
    m = p.m
    main = crooked(r, (0, 0), r.normal(0, 0.12), m * reach, 7, 0.16)
    shoots = [(main, 1.0)]
    side = 1 if k % 2 else -1
    for t in np.linspace(0.18, 0.84, tufts):
        at, way = along(main, t)
        side = -side
        shoots.append((crooked(r, at, way + side * r.uniform(0.65, 1.1), m * r.uniform(0.24, 0.42) * (1.15 - t * 0.5), 4, 0.15, -side * 0.35), 0.6))
    todo = []
    for s, w in shoots:
        p.stem(s, (0.010 * w * m / 0.8, 0.003))
        n = r.integers(9, 13)
        for i in range(n):
            t = 1 - 0.62 * (i / n) ** 1.25
            at, way = along(s, max(t, 0))
            out = r.normal(0, 0.35) + (1 if i % 2 else -1) * (0.35 + 0.9 * (i / n))
            todo.append((r.random() + 0.5 * (i / n < 0.4), at, way + out))
        for i in range(3):
            at, way = along(s, r.uniform(0.1, 0.55))
            todo.append((r.random() * 0.5, at, way + r.choice([-1, 1]) * r.uniform(0.6, 1.4)))
    todo.sort(key=lambda x: x[0])
    for i, (_, at, way) in enumerate(todo):
        l, tint = look(r)
        l *= 0.62 + 0.42 * i / len(todo)
        p.leaf(L[r.integers(0, min(len(L), 5))], at[0], at[1], way, r.uniform(*size), l, r.normal(0, 0.55), r.normal(0, 0.5), tint)


def beech(p, L, k, size=(0.062, 0.092), reach=0.88):
    """flat sprays, a leaf at every turn of the twig"""
    r = p.r
    m = p.m
    main = crooked(r, (0, 0), r.normal(0, 0.10), m * reach, 9, 0.09)
    shoots = [main]
    side = 1 if k % 2 else -1
    for t in np.linspace(0.08, 0.84, 10):
        at, way = along(main, t)
        side = -side
        shoots.append(crooked(r, at, way + side * r.uniform(0.7, 1.0), m * r.uniform(0.32, 0.46) * (1.1 - t * 0.75), 5, 0.10, -side * 0.3))
    todo = []
    for s in shoots:
        p.stem(s, (0.006, 0.002), (0.085, 0.06, 0.045))
        long = np.linalg.norm(np.diff(np.asarray(s), axis=0), axis=1).sum()
        n = max(4, int(long / 0.036))
        for i in range(n):
            at, way = along(s, 0.12 + 0.88 * (i + 1) / n)
            out = 0 if i == n - 1 else (1 if i % 2 else -1) * r.uniform(0.75, 1.05)
            todo.append((r.random(), at, way + out))
    todo.sort(key=lambda x: x[0])
    for i, (_, at, way) in enumerate(todo):
        l, tint = look(r, 0.14)
        l *= 0.70 + 0.32 * i / len(todo)
        p.leaf(L[r.integers(0, min(len(L), 6))], at[0], at[1], way, r.uniform(*size), l, r.normal(0, 0.35), r.normal(0, 0.35), tint)


def maple(p, L, k):
    """pairs on long stalks"""
    r = p.r
    m = p.m
    main = crooked(r, (0, 0), r.normal(0, 0.10), m * 0.72, 6, 0.10)
    shoots = [main]
    for t in (0.12, 0.28, 0.44, 0.60, 0.76):
        at, way = along(main, t)
        for side in (-1, 1):
            shoots.append(crooked(r, at, way + side * r.uniform(0.6, 0.95), m * r.uniform(0.24, 0.36) * (1.15 - t * 0.6), 4, 0.12, -side * 0.3))
    todo = []
    for s in shoots:
        p.stem(s, (0.008, 0.003), (0.10, 0.065, 0.045))
        for t in (0.25, 0.45, 0.65, 0.84, 1.0):
            at, way = along(s, t)
            for side in (-1, 1):
                todo.append((r.random(), at, way + side * r.uniform(0.35, 1.15)))
        at, way = along(s, 1.0)
        todo.append((1.0, at, way + r.normal(0, 0.2)))
    todo.sort(key=lambda x: x[0])
    for i, (_, at, way) in enumerate(todo):
        l, tint = look(r)
        l *= 0.66 + 0.38 * i / len(todo)
        p.leaf(L[r.integers(0, len(L))], at[0], at[1], way, r.uniform(0.13, 0.19), l, r.normal(0, 0.55), r.normal(0, 0.45), tint)


def pine(p, L, k):
    """brushes of needles at the ends of the shoots, and air between them"""
    r = p.r
    m = p.m
    main = crooked(r, (0, 0), r.normal(0, 0.12), m * 0.76, 6, 0.10)
    ends = [(main, 1.0)]
    side = 1 if k % 2 else -1
    for t in (0.14, 0.26, 0.38, 0.50, 0.62, 0.74, 0.86):
        at, way = along(main, t + r.normal(0, 0.02))
        side = -side
        s = crooked(r, at, way + side * r.uniform(0.75, 1.1), m * r.uniform(0.24, 0.46) * (1.2 - t * 0.6), 4, 0.1, -side * 0.6)
        ends.append((s, 0.8))
        for f in (0.30, 0.55, 0.75):
            at, way = along(s, f)
            ends.append((crooked(r, at, way + r.choice([-1, 1]) * r.uniform(0.5, 0.9), m * r.uniform(0.07, 0.13), 3, 0.1), 0.5))
    r.shuffle(ends)
    for s, w in ends:
        p.stem(s, (0.009 * w, 0.004), (0.13, 0.085, 0.05))
        for t in (0.74, 0.96) if w < 0.7 else (0.66, 0.82, 0.97):
            at, way = along(s, t)
            l, tint = look(r, 0.16)
            p.leaf(L[r.integers(0, len(L))], at[0], at[1], way + r.normal(0, 0.25), r.uniform(0.115, 0.16), l * (0.75 + 0.35 * t), r.normal(0, 0.3), r.normal(0, 0.3), tint)


def fir(p, L, k):
    """a frond with fingers: some side shoots long, some short, and sky between them"""
    r = p.r
    m = p.m
    main = crooked(r, (0, 0), r.normal(0, 0.05), m * 0.86, 6, 0.06)
    p.stem(main, (0.012, 0.004), (0.10, 0.07, 0.045))
    todo = []
    for side in (-1, 1):
        t = r.uniform(0.04, 0.12)
        while t < 0.86:
            at, way = along(main, t)
            s = crooked(r, at, way + side * r.uniform(0.70, 1.0), m * 0.36 * (1.08 - t * 0.80) * r.uniform(0.50, 1.35), 4, 0.07, -side * 0.35)
            p.stem(s, (0.006, 0.003), (0.10, 0.07, 0.045))
            long = np.linalg.norm(np.diff(np.asarray(s), axis=0), axis=1).sum()
            n = max(1, int(round(long / 0.13)))
            for i in range(n):
                a, w = along(s, i / n)
                todo.append((r.random(), a, w))
            t += r.uniform(0.09, 0.17)
    for t in (0.10, 0.26, 0.42, 0.58, 0.72, 0.86):
        todo.append((1.0, *along(main, t)))
    todo.sort(key=lambda x: x[0])
    for i, (_, at, way) in enumerate(todo):
        l, tint = look(r, 0.14)
        p.leaf(L[1 + r.integers(0, 4)], at[0], at[1], way + r.normal(0, 0.10), r.uniform(0.17, 0.23), l * (0.72 + 0.36 * i / len(todo)), r.normal(0, 0.2), r.normal(0, 0.25), tint)


def draw(name, p, L, k):
    if name == "thorn":
        oak(p, L, k, (0.034, 0.052), 0.86, 10)
    elif name == "hazel":
        beech(p, L, k, (0.075, 0.115), 0.84)
    else:
        {"oak": oak, "beech": beech, "maple": maple, "pine": pine, "fir": fir}[name](p, L, k)


def page(name, folder):
    scan, metres, want, keep = KINDS[name]
    L = leaves(folder, scan)
    cells = []
    for k in range(4):
        spread = None
        for _ in range(2):
            p = Page(metres, 17 * k + len(name) * 100 + ord(name[0]), spread)
            draw(name, p, L, k)
            spread = p.seen
        cells.append(p)
    grab = lambda f: np.concatenate([np.concatenate([f(cells[0]), f(cells[1])], 1), np.concatenate([f(cells[2]), f(cells[3])], 1)], 0)
    a = grab(lambda p: p.a)
    rgb = grab(lambda p: p.rgb)
    s = grab(lambda p: p.slope)
    half = lambda x: (x[::2, ::2] + x[1::2, ::2] + x[::2, 1::2] + x[1::2, 1::2]) / 4
    a2 = half(a)
    w = np.maximum(a2, 1e-4)
    light = half(to_light(np.clip(rgb, 0, 1)) * a[..., None]) / w[..., None]
    s2 = half(s * a[..., None]) / w[..., None]
    # colour runs on into the air around every leaf, or a dark rim would creep in as the page is made smaller
    near = nd.distance_transform_edt(a2 < 0.35, return_distances=False, return_indices=True)
    light, s2 = light[near[0], near[1]], s2[near[0], near[1]]
    solid = a2 > 0.5
    lum = light @ np.array([0.2126, 0.7152, 0.0722])
    grey = lum[..., None] * np.ones(3)
    light = grey + (light - grey) * keep
    light *= np.array(want) / light[solid].mean(0)
    print("%-6s covers %.2f" % (name, solid.mean()), "mean", light[solid].mean(0).round(3), flush=True)
    n = np.dstack([s2, np.ones_like(a2)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    # no twig may touch the next one as the page is made smaller
    for i in (0, 512, 1024):
        a2[:, max(i - 4, 0):i + 4] = 0
        a2[i:i + 8] = 0
    return to_screen(light), np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, a2])


def boughs(color, relief, seed, many=11):
    """whole boughs made of a page's own twigs, for trees too far away to see a twig. The leaves keep their true size: a
    bough's square is 2.05 times a twig's"""
    r = np.random.default_rng(seed)
    n = 512
    c0 = np.asarray(color).astype(np.float32)
    s0 = np.asarray(relief).astype(np.float32)
    out_c, out_s = np.zeros((1024, 1024, 3), np.float32), np.zeros((1024, 1024, 3), np.float32)
    out_s[..., :2] = 0.5
    for cell in range(4):
        rgb, s, a = np.zeros((n, n, 3), np.float32), np.full((n, n, 2), 0.5, np.float32), np.zeros((n, n), np.float32)
        spots = [(0.0, 0.0, 0.0), (0.0, 0.42, 0.0)]
        for i in range(many - 2):
            t = 0.05 + 0.5 * i / (many - 2)
            side = 1 if i % 2 else -1
            spots.append((side * 0.05, t, side * (0.95 - 0.5 * t) + r.normal(0, 0.12)))
        order = list(range(len(spots)))
        r.shuffle(order)
        for i in order:
            x, y, way = spots[i]
            k = r.integers(0, 4)
            src = slice((k // 2) * 512, (k // 2) * 512 + 512), slice((k % 2) * 512, (k % 2) * 512 + 512)
            small = 1 / 2.05 * r.uniform(0.92, 1.12)
            ca, sa = np.cos(way), np.sin(way)
            yy, xx = np.mgrid[0:n, 0:n]
            dx, dy = xx - (n / 2 + x * n), yy - (n - 1 - y * n)
            u = (dx * ca + dy * sa) / small + 256
            v = (-dx * sa + dy * ca) / small + 511
            get = lambda im: np.stack([nd.map_coordinates(nd.uniform_filter(im[src][..., j], 2), [v, u], order=1, mode="constant") for j in range(3)], -1)
            c, q = get(c0), get(s0)
            m = np.clip((q[..., 2] - 0.42) * 3 + 0.5, 0, 1)
            shade = nd.shift(nd.uniform_filter(m, 7), (5, -3), order=1) * 0.38
            rgb *= (1 - shade * (1 - m))[..., None]
            l = np.exp(r.normal(0, 0.13)) * (0.78 + 0.3 * order.index(i) / len(order))
            nx, ny = q[..., 0] - 0.5, q[..., 1] - 0.5
            q2 = np.stack([nx * ca - ny * sa, nx * sa + ny * ca], -1) + 0.5
            rgb = rgb * (1 - m[..., None]) + c * l * m[..., None]
            s = s * (1 - m[..., None]) + q2 * m[..., None]
            a = np.maximum(a, m)
        near = nd.distance_transform_edt(a < 0.35, return_distances=False, return_indices=True)
        rgb, s = rgb[near[0], near[1]], s[near[0], near[1]]
        a[:4] = a[:, :4] = a[:, -4:] = 0
        box = slice((cell // 2) * 512, (cell // 2) * 512 + 512), slice((cell % 2) * 512, (cell % 2) * 512 + 512)
        out_c[box], out_s[box] = rgb, np.dstack([s, a])
    return out_c, out_s


# scan, metres high, mean linear colour, spread of hue kept
BARKS = {
    "oak": ("oak", (0.150, 0.138, 0.112), 0.7),
    "ridged": ("ridged", (0.140, 0.120, 0.095), 0.8),
    "grey": ("spruce", (0.175, 0.170, 0.145), 0.45),
    "pine": ("pine", (0.150, 0.088, 0.052), 0.85),
}

if __name__ == "__main__":
    scans, barks, out = sys.argv[1:4]
    names = sys.argv[4:] or [*KINDS, *("bark_" + b for b in BARKS)]
    for name in names:
        if name.startswith("bark_"):
            scan, want, keep = BARKS[name[5:]]
            c = np.asarray(Image.open("%s/%s.albedo.avif" % (barks, scan)).convert("RGB")).astype(np.float32) / 255
            n = np.asarray(Image.open("%s/%s.normal.avif" % (barks, scan)).convert("RGB")).astype(np.float32) / 255
            light = toned(c, want, keep)
            lum = light @ np.array([0.2126, 0.7152, 0.0722])
            tone = np.clip(nd.gaussian_filter(lum, 1.0, mode="wrap") / np.percentile(lum, 98), 0, 1)
            pack.picture(to_screen(light), "%s/%s.jpg" % (out, name), 86)
            pack.picture(np.dstack([n[..., 0], 1 - n[..., 1], tone]), "%s/%s_r.jpg" % (out, name), 84)
            print(name)
            continue
        c, r = page(name, scans)
        c2, r2 = boughs(c, r, len(name))
        for x, what, q in ((c, ".jpg", 86), (r, "_r.jpg", 88), (c2, "_bough.jpg", 84), (r2, "_bough_r.jpg", 86)):
            pack.picture(x, out + "/" + name + what, q)
