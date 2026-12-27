"""What houses, castles and field works are made of. Stones are cut out of photographs of rock, each from its own place
and with its own tone, and laid in courses; thatch, hay, wattle and shingles are laid straw by straw. Writes NAME.jpg
(colour) and NAME_r.jpg (red and green the slope, blue the height). usage: masonry.py SCANS OUT [name ...]"""
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import cKDTree

import tiles
from land import N, find, height_of, read, save, slope_of, tiles_smooth as smooth, toned

METRES = {"ashlar": 2.4, "rubble": 2.4, "drystone": 2.0, "freestone": 1.6, "plaster": 2.4, "timber": 1.3, "planks": 1.3, "thatch": 2.0, "hay": 1.6,
          "canvas": 2.0, "iron": 1.0, "endgrain": 1.0, "shingle": 1.6, "wattle": 1.2}

ROCKS = {
    "sand": ("sandstone_cracks_diff_2k.jpg", "sandstone_cracks_nor_2k.jpg", 0.42),
    "brown": ("rock_05_diff_2k.jpg", "rock_05_nor_2k.jpg", 0.40),
    "cliff": ("rock_face_03_diff_1k.jpg", "rock_face_03_nor_gl_1k.jpg", 0.40),
    "lichen": ("mossy_rock_diff_2k.jpg", "mossy_rock_nor_2k.jpg", 0.50),
}


def bits(k, r, like):
    """a number for each stone, spread over its pixels"""
    return np.asarray(k, np.float32)[like]


def clad(root, label, count, r, mix, metres, tone=0.17, warm=0.05):
    """every stone cut from its own place on a photograph. mix: rock -> share. gives colour (mean 1), slopes, height"""
    names = list(mix)
    pick = r.choice(len(names), count, p=np.array(list(mix.values())) / sum(mix.values()))
    oy, ox = r.integers(0, N, count), r.integers(0, N, count)
    fy, fx = r.choice([-1, 1], count), r.choice([-1, 1], count)
    yy, xx = np.mgrid[:N, :N]
    y, x = (yy * fy[label] + oy[label]) % N, (xx * fx[label] + ox[label]) % N
    c = np.empty((N, N, 3), np.float32)
    h = np.empty((N, N), np.float32)
    for k, name in enumerate(names):
        color, slope, keep = ROCKS[name]
        a = toned(read(find(root, color)), (1, 1, 1), keep)
        p, q = slope_of(find(root, slope))
        z = height_of(p, q, metres)
        m = pick[label] == k
        c[m] = a[y[m], x[m]]
        h[m] = z[y[m], x[m]]
    own = np.exp(r.normal(0, tone, count))
    hue = r.normal(0, warm, count)
    c *= bits(own, r, label)[..., None] * np.stack([bits(np.exp(hue), r, label), np.ones((N, N)), bits(np.exp(-1.6 * hue), r, label)], 2)
    return c, h


def split(r, whole, least, most):
    """cut a length into pieces of about the right size"""
    n = max(2, int(round(whole / r.uniform(least * 0.5 + most * 0.5, least * 0.4 + most * 0.6))))
    a = r.uniform(least, most, n)
    return a * whole / a.sum()


def warp(seed, big, small, metres):
    g = lambda s, cells, amp: (tiles.noise(N, cells, seed + s, 3) - 0.5) * 2 * amp
    c1, c2 = int(metres / 0.30), int(metres / 0.055)
    return g(0, c1, big) + g(1, c2, small), g(2, c1, big) + g(3, c2, small)


def lay_courses(seed, metres, tall, long, joint, corner, big=0.006, small=0.0022):
    """squared stones in level courses: whose stone each point is, how deep inside it"""
    r = np.random.default_rng(seed)
    wx, wy = warp(seed + 100, big, small, metres)
    at = (np.arange(N) + 0.5) / N * metres
    x, y = (at[None, :] + wx) % metres, (at[:, None] + wy) % metres
    rows = split(r, metres, *tall)
    top = np.concatenate([[0], np.cumsum(rows)])
    row = np.clip(np.searchsorted(top, y.ravel(), "right").reshape(y.shape) - 1, 0, len(rows) - 1)
    label = np.zeros((N, N), int)
    deep = np.zeros((N, N))
    lx, ly = np.zeros((N, N)), np.zeros((N, N))
    count = 0
    before = np.array([])
    for j, hj in enumerate(rows):
        for attempt in range(40):                            # no joint stands over a joint
            ends = (np.cumsum(split(r, metres, *long)) + r.random() * metres) % metres
            ends.sort()
            gap = np.abs(ends[:, None] - before[None, :])
            if not len(before) or np.minimum(gap, metres - gap).min() > 0.06:
                break
        before = ends
        m = row == j
        xs = x[m]
        k = np.searchsorted(ends, xs, "right") % len(ends)
        right = ends[k]
        left = ends[k - 1]
        wide = (right - left) % metres
        u = (xs - left) % metres - wide / 2
        v = y[m] - top[j] - hj / 2
        # no stone is quite square
        a = r.normal(0, 0.012, len(ends))[k]
        u, v = u + v * a, v - u * a
        g = joint * r.uniform(0.7, 1.35, len(ends))[k]
        qx, qy = np.abs(u) - (wide / 2 - g - corner), np.abs(v) - (hj / 2 - g - corner)
        deep[m] = corner - np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) - np.minimum(np.maximum(qx, qy), 0)
        label[m] = count + k
        lx[m], ly[m] = u, v
        count += len(ends)
    return label, count, deep, lx, ly


def lay_field(seed, metres, tall, long, stretch, loose, joint, big=0.012, small=0.004):
    """stones as they come, fitted together: whose each point is, how deep inside it"""
    r = np.random.default_rng(seed)
    wx, wy = warp(seed + 100, big, small, metres)
    at = (np.arange(N) + 0.5) / N * metres
    x, y = (at[None, :] + wx) % metres, (at[:, None] + wy) % metres
    spots = []
    rows = split(r, metres, *tall)
    top = np.concatenate([[0], np.cumsum(rows)])
    for j, hj in enumerate(rows):
        ends = np.cumsum(split(r, metres, *long)) + r.random() * metres
        for e in ends:
            spots.append((e + r.normal(0, 0.03), top[j] + hj / 2 + r.normal(0, hj * loose)))
    spots = np.array(spots) % metres
    k = np.array([stretch, 1.0])
    tree = cKDTree(spots * k, boxsize=metres * k + 1e-9)
    p = np.stack([x.ravel(), y.ravel()], 1) * k
    d, who = tree.query(p, k=4, workers=4)
    box = metres * k
    deep = np.full(len(p), 9.0)
    for j in (1, 2, 3):
        way = spots[who[:, j]] * k - spots[who[:, 0]] * k
        way -= np.round(way / box) * box
        far = np.linalg.norm(way, axis=1) + 1e-9
        dist = (d[:, j] ** 2 - d[:, 0] ** 2) / (2 * far)
        real = np.linalg.norm(way / far[:, None] * k, axis=1)
        deep = np.minimum(deep, dist / real)
    label = who[:, 0].reshape(N, N)
    off = np.stack([x.ravel(), y.ravel()], 1) - spots[who[:, 0]]
    off -= np.round(off / metres) * metres
    g = joint * r.uniform(0.6, 1.4, len(spots))[label]
    return label, len(spots), deep.reshape(N, N) - g, off[:, 0].reshape(N, N), off[:, 1].reshape(N, N)


def faces(r, label, count, deep, lx, ly, rough, round_, proud, tilt):
    """how high the face of every stone stands: rounded at its edge, a little askew, rough as its rock is"""
    d = np.maximum(deep, 0)
    h = round_ * 0.55 * np.sqrt(np.clip(1 - (1 - np.clip(d / round_, 0, 1)) ** 2, 0, 1))
    h = h + round_ * 0.25 * (1 - np.exp(-d / (round_ * 3)))
    h += bits(r.normal(0, proud, count), r, label)
    h += lx * bits(r.normal(0, tilt, count), r, label) + ly * bits(r.normal(0, tilt, count), r, label)
    return h + rough


def mortared(label, count, deep, face, c, seed, bed, lime, dirt=0.5):
    """mortar up to its bed between the stones, worn away here and there"""
    worn = smooth(0.35, 0.75, tiles.norm01(tiles.noise(N, 7, seed, 5, 0.6)))
    m = bed - 0.010 * worn + 0.006 * (tiles.noise(N, 60, seed + 1, 4, 0.75) - 0.5)
    stone = np.where(deep > 0, face, -1)
    shown = smooth(-0.0012, 0.0012, stone - m)
    grit = tiles.norm01(tiles.noise(N, 150, seed + 2, 3, 0.8))
    mc = np.array(lime, np.float32) * (0.80 + 0.4 * grit)[..., None] * (1 - dirt * worn)[..., None]
    return c * shown[..., None] + mc * (1 - shown[..., None]), np.maximum(stone, m)


def ashlar(root):
    m = METRES["ashlar"]
    r = np.random.default_rng(301)
    label, count, deep, lx, ly = lay_courses(302, m, (0.17, 0.33), (0.26, 0.72), 0.006, 0.020)
    c, rock = clad(root, label, count, r, {"sand": 6, "brown": 1.2, "cliff": 1.6}, m, 0.15, 0.030)
    face = faces(r, label, count, deep, lx, ly, rock * 0.55, 0.016, 0.0028, 0.018)
    # chisel strokes, each stone dressed its own way
    a = bits(r.uniform(0.4, 1.2, count) * r.choice([-1, 1], count), r, label)
    stroke = np.sin((lx * np.cos(a) + ly * np.sin(a)) * 2 * np.pi / 0.021 + 5 * tiles.noise(N, 14, 303, 3))
    face += 0.0006 * stroke * smooth(0.45, 0.8, tiles.noise(N, 9, 304, 3)) * (bits(r.random(count), r, label) < 0.55)
    c = c * np.array([0.285, 0.252, 0.196], np.float32)
    return *mortared(label, count, deep, face, c, 305, 0.0055, (0.33, 0.30, 0.245)), m


def rubble(root):
    m = METRES["rubble"]
    r = np.random.default_rng(311)
    label, count, deep, lx, ly = lay_field(312, m, (0.11, 0.24), (0.15, 0.42), 0.66, 0.20, 0.009)
    c, rock = clad(root, label, count, r, {"sand": 3, "brown": 2, "cliff": 2.4, "lichen": 0.7}, m, 0.22, 0.045)
    face = faces(r, label, count, deep, lx, ly, rock * 0.85, 0.030, 0.0060, 0.055)
    c = c * np.array([0.232, 0.205, 0.160], np.float32)
    return *mortared(label, count, deep, face, c, 315, 0.0110, (0.31, 0.28, 0.225)), m


def drystone(root):
    m = METRES["drystone"]
    r = np.random.default_rng(321)
    label, count, deep, lx, ly = lay_field(322, m, (0.045, 0.125), (0.16, 0.50), 0.34, 0.09, 0.0040)
    c, rock = clad(root, label, count, r, {"cliff": 2.2, "lichen": 3.2, "brown": 1.4, "sand": 0.8}, m, 0.22, 0.040)
    face = faces(r, label, count, deep, lx, ly, rock * 0.9, 0.024, 0.0120, 0.085)
    back = -0.060 + 0.02 * tiles.noise(N, 30, 323, 3)
    h = np.where(deep > 0, face, back + 0.03 * np.clip(1 + deep / 0.006, 0, 1))
    c = c * np.array([0.190, 0.176, 0.140], np.float32)
    c *= smooth(-0.004, 0.006, deep)[..., None] * 0.93 + 0.07
    return c, h, m


def freestone(root):
    """one dressed stone, with no joint in it"""
    m = METRES["freestone"]
    c = toned(read(find(root, ROCKS["sand"][0])), (0.315, 0.280, 0.220), 0.42)
    p, q = slope_of(find(root, ROCKS["sand"][1]))
    h = height_of(p, q, m) * 0.45
    at = (np.arange(N) + 0.5) / N * m
    k = 2 * np.pi / m
    stroke = np.sin(at[None, :] * k * 58 + at[:, None] * k * 34 + 6 * tiles.noise(N, 9, 331, 3))
    return c, h + 0.0009 * stroke * smooth(0.35, 0.7, tiles.noise(N, 6, 332, 4)), m


def plaster(root):
    m = METRES["plaster"]
    c = toned(read(find(root, "plaster_grey_04_diff_1k.jpg")), (0.47, 0.415, 0.315), 0.55)
    # the photograph is of a grey wall; limewash is warmer where it is dirty than where it is clean
    lum = c.mean(2, keepdims=True) / c.mean()
    c = c * np.clip(lum, 0.3, 1.6) ** 0.25 * np.array([1.0, 1.0, 1.0]) ** 1
    c = c * (np.array([1.04, 1.0, 0.92]) + (np.clip(lum, 0.6, 1.4) - 1) * np.array([-0.10, 0.0, 0.22]))
    p, q = slope_of(find(root, "plaster_grey_04_nor_gl_1k.jpg"))
    h = height_of(p, q, m) * 1.2 + 0.010 * (tiles.noise(N, 7, 341, 4) - 0.5)
    # hair cracks
    a, b = tiles.noise(N, 5, 342, 6, 0.55), tiles.noise(N, 5, 343, 6, 0.55)
    line = np.minimum(np.abs(a - 0.5), np.abs(b - 0.47) * 1.3)
    crack = (1 - smooth(0.0008, 0.0030, line)) * smooth(0.50, 0.66, tiles.noise(N, 4, 344, 3))
    return c * (1 - 0.55 * crack[..., None]), h - 0.0016 * crack, m


def checks(r, count, metres, long, wide):
    """cracks that open along the grain as a beam dries: how deep each point lies in one, 0..1"""
    im = Image.new("L", (N * 2, N * 2))
    d = ImageDraw.Draw(im)
    px = N * 2 / metres
    for _ in range(count):
        x, y = r.random(2) * N * 2
        l, w = r.uniform(*long) * px, r.uniform(*wide) * px
        steps = 14
        way = np.cumsum(r.normal(0, 0.012, steps)) * l / steps * 2
        t = np.linspace(0, 1, steps)
        half = w / 2 * np.sin(np.pi * t) ** 0.7
        up = np.stack([x + t * l, y + way - half], 1)
        down = np.stack([x + t * l, y + way + half], 1)[::-1]
        ring = np.concatenate([up, down])
        for sx in (0, -N * 2):
            for sy in (0, -N * 2, N * 2):
                d.polygon([tuple(p) for p in ring + (sx, sy)], fill=255)
    return np.asarray(im.resize((N, N), Image.BOX)).astype(np.float32) / 255


def timber(root):
    """old oak, squared with an axe: the grain runs across the picture"""
    m = METRES["timber"]
    r = np.random.default_rng(351)
    c = toned(read(find(root, "PaintedWood009C_1K-JPG_Color.jpg")), (0.170, 0.132, 0.092), 1.0)
    grain = toned(read(find(root, "Wood048_1K-JPG_Color.jpg")), (1, 1, 1), 0.3)
    c = c * np.clip(grain, 0.5, 1.6) ** 0.7
    p, q = slope_of(find(root, "PaintedWood009C_1K-JPG_NormalGL.jpg"))
    h = height_of(p, q, m) * 1.6
    h += 0.0012 * (tiles.noise(N, 24, 352, 3, 0.6, (1.0, 0.25)) - 0.5) + 0.0030 * (tiles.noise(N, 10, 353, 2, 0.5, (0.6, 1.4)) - 0.5)
    k = checks(r, 30, m, (0.08, 0.62), (0.0012, 0.0052))
    return c * (1 - 0.74 * k[..., None]), h - 0.006 * k, m


def planks(root):
    m = METRES["planks"]
    c = toned(read(find(root, "brown_planks_04_diff_2k.jpg")), (0.150, 0.114, 0.078), 1.0)
    worn = toned(read(find(root, "PaintedWood009C_1K-JPG_Color.jpg")), (1, 1, 1), 0.5)
    p, q = slope_of(find(root, "brown_planks_04_nor_2k.jpg"))
    h = height_of(p, q, m) * 1.4
    k = checks(np.random.default_rng(361), 26, m, (0.08, 0.5), (0.0012, 0.004))
    return c * worn ** 0.9 * (1 - 0.8 * k[..., None]), h - 0.004 * k, m


def stalks(seed, count, metres, long, wide, lean, colors, order, dark=0.42):
    """straw laid stem over stem and drawn at twice the size: colour, slope across, slope along, height"""
    r = np.random.default_rng(seed)
    n = N * 2
    px = n / metres
    im = Image.new("RGB", (n, n))
    sx, sy, hi = (Image.new("L", (n, n), 128) for _ in range(3))
    dc, dx, dy, dh = (ImageDraw.Draw(i) for i in (im, sx, sy, hi))
    x, y = r.random(count) * n, r.random(count) * n
    a = lean(r, count)
    l, w = r.uniform(*long, count) * px, r.uniform(*wide, count) * px
    key = order(r, y / n)
    c = np.array(colors, np.float32)
    mix = r.random((count, 1)) ** 1.2
    c = (c[0] * (1 - mix) + c[1] * mix) * np.exp(r.normal(0, 0.26, (count, 1))) * np.exp(r.normal(0, 0.05, (count, 3)))
    ux, uy = np.sin(a), np.cos(a)                             # an upright stem points down the picture
    jobs = []
    for i in range(count):
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                x0, y0 = x[i] + ox, y[i] + oy
                x1, y1 = x0 + ux[i] * l[i], y0 + uy[i] * l[i]
                if max(x0, x1) < -9 or min(x0, x1) > n + 9 or max(y0, y1) < -9 or min(y0, y1) > n + 9:
                    continue
                jobs.append((key[i] - oy / n * (1 if order is falling else 0), i, x0, y0))
    jobs.sort()
    scr = lambda v: tuple(int(k) for k in np.clip((np.where(v <= 0.0031308, v * 12.92, 1.055 * np.maximum(v, 1e-6) ** (1 / 2.4) - 0.055)) * 255, 0, 255))
    parts = 4
    shades = np.linspace(dark, 1.12, parts)
    ink = [[scr(c[i] * s) for s in shades] for i in range(count)]
    for _, i, x0, y0 in jobs:
        lx, ly = ux[i] * l[i], uy[i] * l[i]
        wi = max(2, int(round(w[i])))
        nx, ny = uy[i], -ux[i]                                # to the stem's side
        for k in range(parts):
            f, t = k / parts, (k + 1) / parts
            dc.line((x0 + lx * f, y0 + ly * f, x0 + lx * t, y0 + ly * t), fill=ink[i][k], width=wi)
            dh.line((x0 + lx * f, y0 + ly * f, x0 + lx * t, y0 + ly * t), fill=int(70 + 160 * (k + 0.5) / parts), width=wi)
        end = (x0, y0, x0 + lx, y0 + ly)
        dx.line(end, fill=128, width=wi)
        dy.line(end, fill=128, width=wi)
        off = wi * 0.33
        side = max(1, wi // 3)
        for s in (-1, 1):
            e = (x0 + nx * off * s, y0 + ny * off * s, x0 + lx + nx * off * s, y0 + ly + ny * off * s)
            dx.line(e, fill=int(128 + 96 * nx * s), width=side)
            dy.line(e, fill=int(128 + 96 * ny * s), width=side)
        # the cut end
        q = (x0 + lx - ux[i] * wi, y0 + ly - uy[i] * wi, x0 + lx, y0 + ly)
        dx.line(q, fill=int(128 + 80 * ux[i]), width=wi)
        dy.line(q, fill=int(128 + 80 * uy[i]), width=wi)
    down = lambda i: np.asarray(i.resize((N, N), Image.BOX)).astype(np.float32)
    col = down(im) / 255
    col = np.where(col <= 0.04045, col / 12.92, ((col + 0.055) / 1.055) ** 2.4)
    return col, down(sx) / 127.5 - 1.004, down(sy) / 127.5 - 1.004, down(hi) / 255


def falling(r, y):
    """what starts higher lies over what starts lower"""
    return -(y + r.normal(0, 0.035, len(y)))


def anyhow(r, y):
    return r.random(len(y))


def straw_page(s, h_metres, metres):
    """slopes were drawn, not measured: turn them into rises"""
    c, nx, ny, hi = s
    return c, hi * h_metres, -nx * 0.9, -ny * 0.9, metres


def thatch(root):
    m = METRES["thatch"]
    lean = lambda r, n: r.normal(0, 0.10, n) + (r.random(n) < 0.05) * r.normal(0, 0.5, n)
    s = stalks(371, 34000, m, (0.12, 0.34), (0.0045, 0.0085), lean, ((0.215, 0.175, 0.118), (0.105, 0.087, 0.062)), falling)
    return straw_page(s, 0.02, m)


def hay(root):
    m = METRES["hay"]
    lean = lambda r, n: r.uniform(0, 2 * np.pi, n)
    s = stalks(381, 30000, m, (0.08, 0.30), (0.0030, 0.0065), lean, ((0.300, 0.235, 0.120), (0.150, 0.135, 0.062)), anyhow, 0.5)
    return straw_page(s, 0.02, m)


def canvas(root):
    """linen tent cloth: sewn in widths, stained by rain and smoke"""
    m = METRES["canvas"]
    h = 0.012 * (tiles.noise(N, 6, 391, 4, 0.55, (1, 0.6)) - 0.5) + 0.0024 * (tiles.noise(N, 26, 392, 3, 0.6, (1.4, 0.6)) - 0.5)
    at = (np.arange(N) + 0.5) / N
    seam = np.exp(-(((at * 3 + 0.5) % 1 - 0.5) / 0.012) ** 2)[None, :] * np.ones((N, 1))
    old = tiles.norm01(tiles.noise(N, 4, 393, 6, 0.6))
    spot = smooth(0.60, 0.85, tiles.norm01(tiles.noise(N, 9, 394, 5, 0.6)))
    thread = tiles.noise(N, 340, 395, 1, 0.5, (1, 0.04)) + tiles.noise(N, 340, 396, 1, 0.5, (0.04, 1)) - 1
    c = np.array([0.435, 0.375, 0.265], np.float32) * ((0.72 + 0.42 * old) * (1 + 0.16 * thread))[..., None]
    c = c * (1 - 0.30 * spot[..., None] * np.array([0.7, 0.9, 1.1])) * (1 - 0.25 * seam[..., None])
    return c, h + 0.0016 * seam + 0.0004 * thread, m


def iron(root):
    m = METRES["iron"]
    dents = -np.abs(tiles.noise(N, 22, 401, 2, 0.4) - 0.5)
    rust = 0.75 * smooth(0.50, 0.85, tiles.norm01(tiles.noise(N, 9, 402, 6, 0.65)))
    p, q = slope_of(find(root, ROCKS["brown"][1]))
    pits = height_of(p, q, m)
    skin = toned(read(find(root, ROCKS["brown"][0])), (1, 1, 1), 0.7)
    c = np.array([0.052, 0.049, 0.047], np.float32) * (1 - rust[..., None]) + np.array([0.088, 0.056, 0.038], np.float32) * rust[..., None]
    return c * skin ** 0.8, 0.004 * dents + pits * (0.10 + 0.25 * rust), m


def endgrain(root):
    """the sawn end of a log: rings, and cracks from the heart"""
    yy, xx = np.mgrid[:N, :N]
    x, y = (xx + 0.5) / N * 2 - 1, (yy + 0.5) / N * 2 - 1
    d, a = np.hypot(x * 1.03 + 0.05, y - 0.03), np.arctan2(y, x)
    d = d * (1 + 0.10 * (tiles.noise(N, 3, 411, 3) - 0.5))
    ring = 0.5 + 0.5 * np.cos((d * 12 + 1.0 * np.sin(d * 7) + 1.2 * tiles.noise(N, 5, 414, 4)) * 2 * np.pi)
    c = np.array([0.300, 0.215, 0.122], np.float32) * (0.66 + 0.40 * ring)[..., None]
    c = c * (0.62 + 0.45 * smooth(0.98, 0.72, d))[..., None] * (0.75 + 0.45 * tiles.noise(N, 8, 412, 5, 0.65))[..., None]
    r = np.random.default_rng(413)
    crack = np.zeros((N, N))
    for k in range(8):
        a0, reach = -np.pi + (k + r.random()) * np.pi / 4, r.uniform(0.30, 0.95)
        off = np.abs(np.angle(np.exp(1j * (a - a0 - 0.03 * np.sin(d * 9 + k))))) * d
        crack = np.maximum(crack, (1 - smooth(0.004, 0.016, off)) * smooth(reach, reach - 0.25, d) * smooth(0.0, 0.08, d))
    saw = tiles.noise(N, 90, 415, 2, 0.6, (1, 0.05)) * 2 - 1
    return c * (1 - 0.8 * crack[..., None]), 0.0009 * ring + 0.0006 * saw - 0.008 * crack, 0.5


def shingle(root):
    """split oak shingles, each row over the one below"""
    m = METRES["shingle"]
    r = np.random.default_rng(421)
    rows = 10
    tall = m / rows
    wx, wy = warp(422, 0.003, 0.0016, m)
    at = (np.arange(N) + 0.5) / N * m
    x = (at[None, :] + wx) % m
    label = np.zeros((N, N), int)
    base = at[:, None] + wy
    count = 0
    h = np.zeros((N, N))
    gap = np.zeros((N, N))
    dark = np.zeros((N, N))
    done = np.zeros((N, N), bool)
    # from the lowest row up: each covers the head of the one below it
    for j in range(rows):
        ends = np.sort((np.cumsum(split(r, m, 0.075, 0.175)) + r.random() * m) % m)
        k = np.searchsorted(ends, x.ravel(), "right").reshape(x.shape) % len(ends)
        wide = (ends[k] - ends[k - 1]) % m
        u = (x - ends[k - 1]) % m
        side = np.minimum(u, wide - u)
        hang = r.normal(0, 0.009, len(ends))[k]                # some hang lower than others
        v = (base - j * tall - hang + m * 0.5) % m - m * 0.5       # 0 at the head of what shows, tall at its foot
        mine = (v >= 0) & (v < tall + 0.03) & ~done
        t = v / tall
        top = 0.011 * t + bits(r.normal(0, 0.0022, len(ends)), r, k) + (u - wide / 2) * bits(r.normal(0, 0.03, len(ends)), r, k)
        ours = mine & (v < tall)
        label[ours] = (count + k)[ours]
        h[ours] = top[ours]
        gap[ours] = (1 - smooth(0.0008, 0.0040, side))[ours]
        dark[ours] = (1 - smooth(0.0, 0.16, t))[ours]
        done |= ours
        count += len(ends)
    boards = toned(read(find(root, "PaintedWood009C_1K-JPG_Color.jpg")), (1, 1, 1), 0.8).transpose(1, 0, 2)
    p, q = slope_of(find(root, "PaintedWood009C_1K-JPG_NormalGL.jpg"))
    rough = height_of(p, q, m).T
    oy, ox = r.integers(0, N, count), r.integers(0, N, count)
    yy, xx = np.mgrid[:N, :N]
    y2, x2 = (yy + oy[label]) % N, (xx + ox[label]) % N
    own = np.exp(r.normal(0, 0.28, count))[label]
    hue = r.normal(0, 0.05, count)[label]
    c = boards[y2, x2] ** 1.3 * own[..., None] * np.stack([np.exp(hue), np.ones((N, N)), np.exp(-hue)], 2) * np.array([0.140, 0.120, 0.094], np.float32)
    c *= (1 - 0.86 * gap[..., None]) * (1 - 0.55 * dark[..., None])
    return c, h + rough[y2, x2] * 1.3 - 0.010 * gap, m


def wattle(root):
    """hazel rods woven round upright stakes"""
    m = METRES["wattle"]
    r = np.random.default_rng(431)
    rods, stakes = 52, 6
    at = (np.arange(N) + 0.5) / N * m
    y = np.broadcast_to(at[:, None], (N, N))
    h = np.full((N, N), -0.045)
    who = np.zeros((N, N), int)
    s = (at * stakes / m + 0.5) % 1 - 0.5
    s = s * m / stakes
    up = np.sqrt(np.clip(1 - (s / 0.017) ** 2, 0, 1)) * 0.017 - 0.017 * (np.abs(s) > 0.017) * 3
    up = np.broadcast_to(up[None, :], (N, N))
    h = np.maximum(h, up)
    for j in range(rods):
        c0 = (j + 0.5) / rods * m
        fat = r.uniform(0.0085, 0.0135)
        wave = np.zeros(N)
        for k in (1, 2, 3):
            wave += r.normal(0, 0.0035 / k) * np.sin(2 * np.pi * k * at / m + r.random() * 6)
        off = (y - c0 - wave[None, :] + m / 2) % m - m / 2
        thick = fat * (1 + 0.18 * np.sin(2 * np.pi * at / m + r.random() * 6))[None, :]
        z = 0.020 * np.cos(np.pi * at / m * stakes + np.pi * (j % 2))[None, :] + np.sqrt(np.clip(1 - (off / thick) ** 2, 0, 1)) * thick
        over = (np.abs(off) < thick) & (z > h)
        h = np.where(over, z, h)
        who = np.where(over, j + 1, who)
    tone = np.exp(r.normal(0, 0.25, rods + 1))
    tone[0] = 0.8
    bark = tiles.norm01(tiles.noise(N, 30, 432, 4, 0.7, (1.6, 0.35)))
    c = np.array([0.150, 0.112, 0.074], np.float32) * (tone[who] * (0.62 + 0.7 * bark))[..., None]
    knots = smooth(0.80, 0.95, tiles.norm01(tiles.noise(N, 26, 433, 2, 0.5)))
    c *= (1 - 0.4 * knots)[..., None]
    c *= np.clip(0.10 + (h + 0.030) / 0.055, 0.06, 1.0)[..., None]
    return c, h + 0.0016 * (bark - 0.5) + 0.002 * knots, m


MAKE = {f.__name__: f for f in (ashlar, rubble, drystone, freestone, plaster, timber, planks, thatch, hay, canvas, iron, endgrain, shingle, wattle)}
HOLLOW = {"thatch": 0.30, "hay": 0.30, "canvas": 0.2, "plaster": 0.45, "wattle": 0.35, "iron": 0.4, "endgrain": 0.4}


if __name__ == "__main__":
    root, out = sys.argv[1:3]
    for name in sys.argv[3:] or MAKE:
        got = MAKE[name](root)
        if len(got) == 3:
            c, h, m = got
            px = m / N
            p, q = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px), (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px)
        else:
            c, h, p, q, m = got
        save(out, name, c.astype(np.float32), h, p, q, m, HOLLOW.get(name, 0.7))
