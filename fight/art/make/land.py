"""The ground under them: photographs brought to one light and one size, and three grounds nobody photographed (turf,
trampled mud, stubble) laid over them blade by blade. Writes NAME.jpg (colour) and NAME_r.jpg (red and green the slope,
blue the height). usage: land.py SCANS OUT [name ...]   SCANS holds the unpacked scan folders."""
import glob
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import pack
import tiles

N = 1024

# name: colour scan, slope scan, metres across, how light it is (linear), how much of its own colour it keeps
GROUND = {
    "dry": ("leafy_grass_diff_1k.jpg", "leafy_grass_nor_gl_1k.jpg", 2.0, (0.104, 0.098, 0.045), 0.9),
    "litter": ("forrest_ground_01_diff_1k.jpg", "forrest_ground_01_nor_gl_1k.jpg", 2.2, (0.066, 0.054, 0.032), 0.8),
    "needles": ("forrest_ground_03_diff_2k.jpg", "forrest_ground_03_nor_2k.jpg", 2.4, (0.078, 0.054, 0.034), 0.85),
    "earth": ("Ground103_1K-JPG_Color.jpg", "Ground103_1K-JPG_NormalGL.jpg", 2.4, (0.112, 0.093, 0.066), 0.9),
    "gravel": ("rocky_trail_diff_1k.jpg", "rocky_trail_nor_gl_1k.jpg", 2.2, (0.142, 0.128, 0.106), 0.8),
    "sand": ("coast_sand_01_diff_1k.jpg", "coast_sand_01_nor_gl_1k.jpg", 3.0, (0.135, 0.114, 0.082), 0.9),
    "rock": ("mossy_rock_diff_2k.jpg", "mossy_rock_nor_2k.jpg", 3.2, (0.150, 0.145, 0.115), 0.62),
}
MADE = {"turf": 2.6, "mud": 3.0, "stubble": 2.6}


def to_light(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_screen(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def find(root, name):
    return sorted(glob.glob(root + "/**/" + name, recursive=True))[0]


def read(path, n=N):
    im = Image.open(path).convert("RGB")
    if im.size[0] != n:
        im = im.resize((n, n), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255


def toned(c, want, keep):
    """bring a photograph to a mean colour in linear light; keep: how much of its own spread of hue stays"""
    a = to_light(c)
    lum = a @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    grey = lum[..., None] * np.ones(3)
    a = grey + (a - grey) * keep
    a *= np.array(want, np.float32) / a.reshape(-1, 3).mean(0)
    return a


def slope_of(path, n=N):
    s = read(path, n) * 2 - 1
    s[..., 2] = np.maximum(s[..., 2], 0.2)
    p, q = -s[..., 0] / s[..., 2], s[..., 1] / s[..., 2]        # rise along the columns, rise along the rows
    return p - p.mean(), q - q.mean()


def height_of(p, q, metres):
    """the height whose slopes these are; the tile wraps, so a Fourier transform finds it"""
    n = p.shape[0]
    f = np.fft.fftfreq(n) * 2 * np.pi * n / metres
    fx, fy = np.meshgrid(f, f)
    k = fx ** 2 + fy ** 2
    k[0, 0] = 1
    h = np.real(np.fft.ifft2(-1j * (fx * np.fft.fft2(p) + fy * np.fft.fft2(q)) / k))
    # slow swells are guesswork, and would show as a pattern
    return h - tiles.blur(h, n / 7)


def slopes(h, metres):
    px = metres / h.shape[0]
    return (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px), (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px)


def save(out, name, light, h, p, q, metres, hollow=0.75):
    """light: linear colour. h in metres"""
    ao = tiles.occlusion(h, metres, (3, 7, 15, 31))
    light = light * (1 - hollow + hollow * ao[..., None])
    n = np.stack([-p, -q, np.ones_like(p)], 2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    pack.picture(to_screen(light), "%s/%s.jpg" % (out, name), 88)
    pack.picture(np.stack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, tiles.norm01(h)], 2), "%s/%s_r.jpg" % (out, name), 86)
    print(name, "mean", light.reshape(-1, 3).mean(0).round(3), "height", np.percentile(h, [1, 50, 99]).round(4))


def strew(count, metres, long, wide, lift, seed, n=N, lean=(0.2, 1.4), stand=0.0):
    """blades lying and standing every way. Gives, for every one of their points: pixel, height, blade, how far along,
    side to side, direction. long, lift: least and most, in metres"""
    r = np.random.default_rng(seed)
    at = r.random((count, 2)) * metres
    way = r.random(count) * 2 * np.pi
    l = r.uniform(*long, count)
    top = r.uniform(*lift, count)
    bend = r.normal(0, 0.6, count)
    along = np.linspace(0, 1, 72)
    w = r.uniform(*wide, count)
    px = metres / n
    cross = np.linspace(-1, 1, max(3, int(np.ceil(wide[1] / px * 1.7))))
    a = way[:, None] + bend[:, None] * along
    step = l[:, None] / len(along)
    x = at[:, :1] + np.cumsum(np.cos(a) * step, 1)
    y = at[:, 1:] + np.cumsum(np.sin(a) * step, 1)
    z = top[:, None] * np.sin(np.clip(along * r.uniform(*lean, count)[:, None] + stand, 0, np.pi))
    thick = w[:, None] * np.clip(1 - along ** 2.4, 0.06, 1)
    px_x = x[..., None] - np.sin(a)[..., None] * thick[..., None] * 0.5 * cross
    px_y = y[..., None] + np.cos(a)[..., None] * thick[..., None] * 0.5 * cross
    col = np.floor(px_x / px).astype(int) % n
    row = np.floor(px_y / px).astype(int) % n
    shape = px_x.shape
    full = lambda v: np.broadcast_to(v, shape).ravel()
    return {"at": (row * n + col).ravel(), "z": full(z[..., None] - np.abs(cross) * 0.0006), "blade": full(np.arange(count)[:, None, None]),
            "t": full(along[None, :, None]), "side": full(cross[None, None, :]), "way": full(a[..., None]), "count": count, "rng": r}


def lay(s, light, h, colors, gloss=0.35):
    """draw them over a ground, the highest last. colors: one linear colour per blade"""
    order = np.argsort(s["z"], kind="stable")
    at = s["at"][order]
    z = s["z"][order]
    flat = h.ravel()
    over = z > flat[at]
    at, order, z = at[over], order[over], z[over]
    c = colors[s["blade"][order]]
    t = s["t"][order]
    # pale at the foot, a line down the middle, brighter where it turns to the sky
    c = c * (0.72 + 0.5 * t[:, None]) * (1 - gloss * 0.5 + gloss * np.cos(s["way"][order] - 0.7)[:, None] ** 2) * (1 + 0.12 * (np.abs(s["side"][order]) < 0.25))[:, None]
    out = light.reshape(-1, 3).copy()
    out[at] = c
    flat = flat.copy()
    flat[at] = z
    return out.reshape(light.shape), flat.reshape(h.shape)


def blend(r, count, a, b, spread=0.25):
    k = r.random((count, 1)) ** 1.3
    c = np.array(a) * (1 - k) + np.array(b) * k
    return c * np.exp(r.normal(0, spread, (count, 1))) * np.exp(r.normal(0, 0.06, (count, 3)))


def turf(root):
    m = MADE["turf"]
    c = toned(read(find(root, "leafy_grass_diff_1k.jpg")), (0.066, 0.058, 0.030), 0.9)
    p, q = slope_of(find(root, "leafy_grass_nor_gl_1k.jpg"))
    h = height_of(p, q, m) * 0.7
    patches = tiles.norm01(tiles.noise(N, 5, 31, 5, 0.6))
    s = strew(26000, m, (0.035, 0.10), (0.0028, 0.0050), (0.010, 0.030), 7, lean=(0.5, 2.4))
    r = s["rng"]
    col = blend(r, s["count"], (0.050, 0.088, 0.018), (0.135, 0.150, 0.045), 0.22)
    dead = r.random(s["count"]) < 0.12
    col[dead] = blend(r, dead.sum(), (0.20, 0.165, 0.085), (0.12, 0.09, 0.05), 0.25)
    # thinner here, thicker there, so the soil and dead leaves show
    keep = r.random(s["count"]) < 0.42 + 0.75 * patches.ravel()[s["at"].reshape(s["count"], -1)[:, 0]]
    alive = keep[s["blade"]]
    for k in ("at", "z", "blade", "t", "side", "way"):
        s[k] = s[k][alive]
    c, h = lay(s, c, h, col)
    return c, h, m


def mud(root):
    """soft earth that hundreds of feet and hoofs have been through: no print is whole, for the next foot has been in it"""
    m = MADE["mud"]
    c = toned(read(find(root, "Ground103_1K-JPG_Color.jpg")), (0.082, 0.060, 0.040), 0.8)
    p, q = slope_of(find(root, "Ground103_1K-JPG_NormalGL.jpg"))
    r = np.random.default_rng(12)
    px = m / N
    h = 0.040 * (tiles.noise(N, 5, 41, 6, 0.6) - 0.5) + 0.030 * (tiles.noise(N, 22, 42, 5, 0.65) - 0.5)
    R = 80
    ys, xs = np.mgrid[-R:R + 1, -R:R + 1] * px
    for i in range(900):
        a = r.random() * 2 * np.pi
        u, v = xs * np.cos(a) + ys * np.sin(a), -xs * np.sin(a) + ys * np.cos(a)
        long, wide = (r.uniform(0.10, 0.14), r.uniform(0.042, 0.058)) if r.random() < 0.7 else (r.uniform(0.055, 0.075), r.uniform(0.050, 0.066))
        turn = np.arctan2(v / wide, u / long)
        # mud gives way more on one side than on the other, and falls back in
        uneven = 1 + sum(r.normal(0, 0.15 / k) * np.cos(k * turn + r.random() * 6.3) for k in (1, 2, 3, 4, 5))
        d = np.hypot(np.maximum(np.abs(u) - long + wide, 0), v) / (wide * uneven)
        deep = 0.006 + 0.030 * r.random() ** 2.2
        soft = r.uniform(0.25, 0.60)
        inside = 1 - tiles_smooth(1 - soft, 1 + soft * 0.6, d)
        lip = deep * 0.55 * np.exp(-((d - 1.30) / 0.30) ** 2) * np.clip(np.sin(turn * r.integers(1, 4) + r.random() * 6) * 0.9 + 0.3, 0, 1)
        oy, ox = r.integers(0, N, 2)
        at = np.ix_((np.arange(-R, R + 1) + oy) % N, (np.arange(-R, R + 1) + ox) % N)
        was = h[at]
        floor = (was * inside).sum() / inside.sum()
        tread = floor - deep * (1 + r.normal(0, 0.35) * u / long + r.normal(0, 0.35) * v / wide)
        h[at] = was + (tread - was) * inside * r.uniform(0.55, 0.9) + lip * (1 - inside)
    # torn edges
    wx, wy = [(tiles.noise(N, 34, k, 4, 0.6) - 0.5) * 0.050 / px for k in (44, 45)]
    yy, xx = np.mgrid[0:N, 0:N]
    h = nd.map_coordinates(h, [yy + wy, xx + wx], order=1, mode="grid-wrap")
    # crumbs, more of them on what stands up
    crumbs = np.abs(tiles.noise(N, 60, 46, 4, 0.62) - 0.5) * 2
    stands = tiles.norm01(h - tiles.blur(h, 40))
    h += (0.010 - 0.022 * crumbs) * (0.25 + 0.75 * stands) * tiles_smooth(0.35, 0.65, tiles.noise(N, 7, 47, 4, 0.6))
    # wet earth cannot stand steep
    for _ in range(14):
        gx, gy = slopes(h, m)
        steep = tiles_smooth(0.55, 1.1, np.hypot(gx, gy))
        h += steep * (tiles.blur(h, 1.6) - h) * 0.7
    h += height_of(p, q, 2.4) * 0.8
    low = tiles.norm01(h - tiles.blur(h, 60) * 0.5)
    c = c * (0.68 + 0.55 * low[..., None])
    s = strew(1300, m, (0.02, 0.09), (0.002, 0.005), (0.001, 0.005), 9, lean=(0.5, 2.0))
    s["z"] = s["z"] + h.ravel()[s["at"]]
    c, h = lay(s, c, h, blend(s["rng"], s["count"], (0.055, 0.056, 0.026), (0.12, 0.092, 0.055), 0.3))
    return c, h, m


def tiles_smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def stubble(root):
    """a reaped field: rows of cut stalks a hand apart, and straw left lying"""
    m = MADE["stubble"]
    c = toned(read(find(root, "Ground103_1K-JPG_Color.jpg")), (0.120, 0.088, 0.056), 0.9)
    p, q = slope_of(find(root, "Ground103_1K-JPG_NormalGL.jpg"))
    h = height_of(p, q, m)
    rows = 13
    x = (np.arange(N) + 0.5) / N
    wobble = tiles.noise(N, 3, 51, 3) * 0.9
    ridge = np.cos((x[None, :] * rows + wobble * 0.35) * 2 * np.pi)
    h = h + 0.008 * ridge
    s = strew(21000, m, (0.015, 0.05), (0.0025, 0.0042), (0.020, 0.055), 17, lean=(1.2, 1.6), stand=0.3)
    r = s["rng"]
    # stalks stand on the ridges
    foot = s["at"].reshape(s["count"], -1)[:, 0]
    keep = r.random(s["count"]) < np.clip(ridge.ravel()[foot] * 2.4 - 1.1, 0.02, 1)
    lying = strew(5200, m, (0.05, 0.22), (0.0025, 0.0040), (0.004, 0.018), 18, lean=(0.6, 2.4))
    ok = keep[s["blade"]]
    for k in ("at", "z", "blade", "t", "side", "way"):
        s[k] = s[k][ok]
    straw = lambda s, spread: blend(s["rng"], s["count"], (0.34, 0.255, 0.125), (0.21, 0.155, 0.085), spread)
    c, h = lay(lying, c, h, straw(lying, 0.25))
    c, h = lay(s, c, h, straw(s, 0.22))
    green = strew(2600, m, (0.03, 0.08), (0.003, 0.006), (0.01, 0.04), 19, lean=(0.6, 2.0))
    ok = (green["rng"].random(green["count"]) < tiles.norm01(tiles.noise(N, 6, 52, 4)).ravel()[green["at"].reshape(green["count"], -1)[:, 0]] - 0.35)[green["blade"]]
    for k in ("at", "z", "blade", "t", "side", "way"):
        green[k] = green[k][ok]
    c, h = lay(green, c, h, blend(green["rng"], green["count"], (0.055, 0.085, 0.022), (0.10, 0.12, 0.04), 0.2))
    return c, h, m


def drift(out):
    """three noises of different size, which everything looks at to be uneven"""
    pack.picture(np.stack([tiles.norm01(tiles.noise(512, 4, 601, 7, 0.55)), tiles.norm01(tiles.noise(512, 5, 602, 7, 0.62)), tiles.norm01(tiles.noise(512, 11, 603, 6, 0.7))], 2), out + "/drift.jpg", 92)


COUNTRY = 2048.0                # metres across


def country(out):
    """the land round about as a map: red says which field, green how far from its hedge (sixteen metres and more is
    white), blue a second number of the field's own"""
    r = np.random.default_rng(77)
    n = 1024
    plots = []

    def split(x0, y0, x1, y1):
        w, h = x1 - x0, y1 - y0
        if max(w, h) < r.uniform(95, 230) or (min(w, h) < 80 and max(w, h) < 260):
            plots.append((x0, y0, x1, y1))
            return
        f = r.uniform(0.36, 0.64)
        if w > h * r.uniform(0.85, 1.15):
            m = x0 + w * f
            split(x0, y0, m, y1), split(m, y0, x1, y1)
        else:
            m = y0 + h * f
            split(x0, y0, x1, m), split(x0, m, x1, y1)
    split(0, 0, COUNTRY, COUNTRY)
    lab = np.zeros((n, n), int)
    k = n / COUNTRY
    for i, (x0, y0, x1, y1) in enumerate(plots):
        lab[int(y0 * k):int(np.ceil(y1 * k)), int(x0 * k):int(np.ceil(x1 * k))] = i
    # nobody ever ploughed quite straight
    yy, xx = np.mgrid[0:n, 0:n]
    wx = (tiles.noise(n, 5, 78, 4, 0.55) - 0.5) * 95 * k + (tiles.noise(n, 22, 79, 3, 0.6) - 0.5) * 14 * k
    wy = (tiles.noise(n, 5, 80, 4, 0.55) - 0.5) * 95 * k + (tiles.noise(n, 22, 81, 3, 0.6) - 0.5) * 14 * k
    lab = lab[np.floor(yy + wy).astype(int) % n, np.floor(xx + wx).astype(int) % n]
    big = np.pad(lab, 40, mode="wrap")
    line = (big != np.roll(big, 1, 0)) | (big != np.roll(big, 1, 1))
    far = nd.distance_transform_edt(~line)[40:-40, 40:-40] / k
    # in steps of a 32nd, so that no picture format blurs one field's number into another's
    a, b = [(np.floor(x * 32) + 0.5) / 32 for x in (r.permutation(len(plots)) / len(plots), r.random(len(plots)))]
    pack.picture(np.dstack([a[lab], np.clip(far / 16, 0, 1), b[lab]]), out + "/country.jpg", 94)
    print("country", len(plots), "fields")


if __name__ == "__main__":
    root, out = sys.argv[1], sys.argv[2]
    only = sys.argv[3:]
    if not only or "drift" in only:
        drift(out)
    if not only or "country" in only:
        country(out)
    for name, (color, slope, metres, want, keep) in GROUND.items():
        if only and name not in only:
            continue
        p, q = slope_of(find(root, slope))
        h = height_of(p, q, metres)
        save(out, name, toned(read(find(root, color)), want, keep), h, p, q, metres, 0.55)
    for name in MADE:
        if only and name not in only:
            continue
        c, h, metres = globals()[name](root)
        soft = tiles.blur(h, 0.6)
        p, q = slopes(soft, metres)
        cap = 1.4
        save(out, name, c, h, np.clip(p, -cap, cap), np.clip(q, -cap, cap), metres, 0.6)
