"""Turns the sculpted horse into something the game can bend: a light mesh, its places on the pages, what it lost
painted back, and how much each point follows each bone."""
import hashlib
import os
import time

import numba as nb
import numpy as np
from scipy import ndimage as nd

import clay
import flesh
import grid
import horse as shape
from clay import Volume
from where import KEEP, OUT

BONES = ["trunk", "croup", "neck", "nape", "head", "tail0", "tail1", "tail2",
         "arm_r", "fore_r", "shank_r", "toe_r", "arm_l", "fore_l", "shank_l", "toe_l",
         "thigh_r", "gaskin_r", "cannon_r", "foot_r", "thigh_l", "gaskin_l", "cannon_l", "foot_l"]
B = {k: i for i, k in enumerate(BONES)}
# where each bone turns, on the left (x > 0) for legs: x, y, z
TURNS = {"trunk": (0, 1.20, 0.05), "croup": (0, 1.38, -0.32), "neck": (0, 1.27, 0.42), "nape": (0, 1.56, 0.69), "head": (0, 1.885, 0.965),
         "tail0": (0, 1.390, -0.775), "tail1": (0, 1.235, -0.885), "tail2": (0, 0.98, -0.915),
         "arm": (0.13, 1.33, 0.33), "fore": (0.146, 0.945, 0.415), "shank": (0.138, 0.505, 0.461), "toe": (0.137, 0.236, 0.462),
         "thigh": (0.125, 1.185, -0.530), "gaskin": (0.133, 0.975, -0.372), "cannon": (0.126, 0.582, -0.700), "foot": (0.130, 0.243, -0.706)}


def turns():
    out = []
    for b in BONES:
        k = b[:-2] if b[-2:] in ("_r", "_l") else b
        p = np.array(TURNS[k], float)
        if b.endswith("_r"):
            p[0] = -p[0]
        out.append(p)
    return np.array(out)


def ease(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


@nb.njit(parallel=True, fastmath=True, cache=True)
def _inside(a, b, poly):
    """distance to the edge of a flat shape, below zero inside it"""
    out = np.empty(len(a))
    m = len(poly)
    for i in nb.prange(len(a)):
        best, odd = 1e9, False
        for j in range(m):
            x0, y0 = poly[j, 0], poly[j, 1]
            x1, y1 = poly[(j + 1) % m, 0], poly[(j + 1) % m, 1]
            dx, dy = x1 - x0, y1 - y0
            t = min(max(((a[i] - x0) * dx + (b[i] - y0) * dy) / (dx * dx + dy * dy), 0.0), 1.0)
            best = min(best, np.hypot(a[i] - x0 - dx * t, b[i] - y0 - dy * t))
            if (y0 > b[i]) != (y1 > b[i]) and a[i] < dx * (b[i] - y0) / dy + x0:
                odd = not odd
        out[i] = -best if odd else best
    return out


ARM = np.array([(1.41, 0.31), (1.27, 0.245), (1.08, 0.30), (0.93, 0.33), (0.885, 0.40), (0.90, 0.53), (1.02, 0.655), (1.14, 0.665), (1.29, 0.50)])
THIGH = np.array([(1.33, -0.44), (1.12, -0.315), (0.985, -0.275), (0.89, -0.33), (0.86, -0.50), (0.90, -0.72), (1.10, -0.80), (1.27, -0.77), (1.37, -0.62)])


def weights(p):
    """how much each bone moves points near the horse's skin"""
    p = np.asarray(p, float)
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    left = p[:, 0] >= 0
    W = np.zeros((len(p), len(BONES)))
    # along the back
    up = (y - 1.235) * shape.UPWARD[0] + (z - 0.400) * shape.UPWARD[1]
    out = (y - 1.235) * shape.CREST[0] + (z - 0.400) * shape.CREST[1]
    neck = ease(-0.10, 0.20, up - 0.10 * np.clip(-out / 0.3, -0.6, 1))
    nape = ease(0.27, 0.57, up) * neck
    s, o = shape.on_head(p.astype(np.float32))
    head = ease(-0.045, 0.045, s - np.clip((-o - 0.05) / 0.20, 0, 1) * 0.055) * ease(0.50, 0.68, up)
    croup = ease(-0.18, -0.46, z)
    tail = ease(0.0, 0.05, (-0.765 - z) + (y - 1.36) * 0.35) * (x < 0.06) * (y > 1.30)
    W[:, B["head"]] = head
    W[:, B["nape"]] = nape * (1 - head)
    W[:, B["neck"]] = neck * (1 - nape) * (1 - head)
    rest = (1 - neck) * (1 - head)
    W[:, B["croup"]] = rest * croup * (1 - tail)
    W[:, B["tail0"]] = rest * croup * tail
    W[:, B["trunk"]] = rest * (1 - croup)
    # legs: a share of the shoulder and thigh, all of what hangs free
    for poly, wide, names, rows in ((ARM, 0.075, ("arm", "fore", "shank", "toe"), ((0.965, 0.835, 0.15), (0.540, 0.470, 0.0), (0.262, 0.212, 0.35))),
                                    (THIGH, 0.095, ("thigh", "gaskin", "cannon", "foot"), ((1.060, 0.885, -0.45), (0.640, 0.540, -0.55), (0.270, 0.220, 0.35)))):
        fore = names[0] == "arm"
        d = _inside(y, z, poly)
        mine = ease(wide, -wide, d) * ease(0.03, 0.15, x) * ease(0.80, 0.93, y)
        free = (z > 0.1) if fore else (z < -0.1)
        low = ease(1.00, 0.82, y) if fore else ease(1.04, 0.88, y)
        # the belly hangs as low as the elbow: it goes with the ribs, not with the leg
        low *= np.maximum(ease(0.215, 0.09, np.abs(z - 0.425)) if fore else ease(-0.25, -0.38, z), ease(0.76, 0.70, y))
        mine = np.where(free, np.maximum(mine, low * ease(0.0, 0.05, x)), 0.0)
        pivots = [np.array(TURNS[n]) for n in names]
        share = [np.ones(len(p))]
        for k in range(3):
            hi, lo, lean = rows[k]
            at = y + (z - pivots[k + 1][2]) * lean                  # joints do not bend along a level line
            share.append(ease(hi, lo, at) * share[k])
        parts = [share[0] - share[1], share[1] - share[2], share[2] - share[3], share[3]]
        W *= (1 - mine)[:, None]
        for side, on in (("_l", left), ("_r", ~left)):
            for n, w in zip(names, parts):
                W[on, B[n + side]] += (mine * w)[on]
    return W / W.sum(1, keepdims=True)


# ---------------------------------------------------------------- the mesh
def fine(step=0.005):
    """the clay as a block of distances and as triangles, kept once made"""
    name = KEEP + "/clay%d.npz" % round(step * 1e4)
    stamp = hashlib.sha256(b"".join(open(m.__file__, "rb").read() for m in (shape, clay))).hexdigest()[:16]
    vol = Volume((0.0, -0.03, -0.95), (0.40, 2.12, 1.52), step)
    if os.path.exists(name):
        k = np.load(name)
        if str(k["stamp"]) == stamp:
            vol.d = k["d"]
            return vol, k["v"], k["f"]
    vol.fill(shape.horse, 0.04, 5)
    v, f = vol.skin()
    v[:, 0] = np.where(v[:, 0] < step * 0.02, 0, v[:, 0])
    # one body: drop crumbs
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    n, lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (len(v), len(v))), False)
    big = np.bincount(lab).argmax()
    f = f[lab[f[:, 0]] == big]
    used, f = np.unique(f, return_inverse=True)
    v, f = v[used], f.reshape(-1, 3)
    np.savez(name, stamp=stamp, d=vol.d, v=v, f=f)
    return vol, v, f


def settle(v, f, rounds=6):
    """marching cubes leave a grain: a little smoothing that does not shrink"""
    from scipy.sparse import coo_matrix
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    A = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(v), len(v))).tocsr()
    A.data[:] = 1
    deg = np.asarray(A.sum(1)).ravel()
    edge = v[:, 0] == 0
    for r in range(rounds):
        for k in (0.5, -0.52):
            d = A @ v / deg[:, None] - v
            d[edge, 0] = 0
            v = v + d * k
    return v


def lighter(v, n, f, target, error=0.01):
    """fewer triangles; the middle line stays on the middle"""
    from pack import _simplify
    idx = np.ascontiguousarray(f, np.uint32).reshape(-1)
    pos = np.ascontiguousarray(v, np.float32)
    attr = np.ascontiguousarray(n, np.float32)
    k = np.full(3, 0.30, np.float32)
    # ears of detail: the head keeps more of its points than the barrel
    out = np.zeros_like(idx)
    got = _simplify(out.ctypes.data, idx.ctypes.data, len(idx), pos.ctypes.data, len(pos), 12, attr.ctypes.data, 12, k.ctypes.data, 3, None, int(target) * 3, error, 0, None)
    f = out[:got].reshape(-1, 3).astype(np.int64)
    used, f = np.unique(f, return_inverse=True)
    return v[used], n[used], f.reshape(-1, 3)


def unfold(v, n, f, density, wide=1024):
    """cut open and laid flat: points doubled along the cuts, places in dots"""
    import xatlas
    a = xatlas.Atlas()
    a.add_mesh(v.astype(np.float32), f.astype(np.uint32), n.astype(np.float32))
    c = xatlas.ChartOptions()
    c.max_cost = 6.0
    c.normal_deviation_weight = 1.2
    c.roundness_weight = 0.02
    c.straightness_weight = 4.0
    c.max_iterations = 3
    p = xatlas.PackOptions()
    p.padding = 5
    p.texels_per_unit = density
    p.resolution = 0
    p.bruteForce = False
    p.rotate_charts = True
    a.generate(c, p)
    who, tri, uv = a[0]
    size = np.array([a.width, a.height], float)
    return who.astype(int), tri.astype(int), uv * size, size, a.chart_count


# ---------------------------------------------------------------- the fine surface and the shade
@nb.njit(parallel=True, fastmath=True, cache=True)
def sky(d, lo, step, p, n, reach, rays, floor):
    """how much open sky points see past the horse itself. d holds half of it"""
    out = np.empty(len(p), np.float32)
    dirs = np.empty((rays, 3), np.float32)
    for k in range(rays):
        u = (k + 0.5) / rays
        f = k * 2.39996
        dirs[k, 0], dirs[k, 1], dirs[k, 2] = np.sqrt(u) * np.cos(f), np.sqrt(u) * np.sin(f), np.sqrt(1 - u)
    for i in nb.prange(len(p)):
        nx, ny, nz = n[i, 0], n[i, 1], n[i, 2]
        ax, ay, az = (0.0, 0.0, 1.0) if abs(nz) < 0.8 else (1.0, 0.0, 0.0)
        tx, ty, tz = ny * az - nz * ay, nz * ax - nx * az, nx * ay - ny * ax
        l = np.sqrt(tx * tx + ty * ty + tz * tz)
        tx, ty, tz = tx / l, ty / l, tz / l
        bx, by, bz = ny * tz - nz * ty, nz * tx - nx * tz, nx * ty - ny * tx
        got = 0.0
        for k in range(rays):
            a, b, c = dirs[k]
            dx, dy, dz = tx * a + bx * b + nx * c, ty * a + by * b + ny * c, tz * a + bz * b + nz * c
            t, free = 0.012, 1.0
            while t < reach:
                x, y, z = p[i, 0] + nx * 0.004 + dx * t, p[i, 1] + ny * 0.004 + dy * t, p[i, 2] + nz * 0.004 + dz * t
                if y < floor:
                    free = 0.75
                    break
                e = clay._tri(d, (abs(x) - lo[0]) / step, (y - lo[1]) / step, (z - lo[2]) / step)
                if e < 0.001:
                    free = (t / reach) ** 0.7
                    break
                t += max(e, 0.004)
            got += free
        out[i] = got / rays
    return out


@nb.njit(cache=True)
def spread(uv, tri, attr, w, h):
    """attributes of points over a picture; uv in dots"""
    m = attr.shape[1]
    out = np.zeros((h, w, m), np.float32)
    full = np.zeros((h, w), np.uint8)
    for t in range(len(tri)):
        a, b, c = tri[t]
        ax, ay, bx, by, cx, cy = uv[a, 0], uv[a, 1], uv[b, 0], uv[b, 1], uv[c, 0], uv[c, 1]
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9:
            continue
        for y in range(max(int(min(ay, by, cy) - 1.5), 0), min(int(max(ay, by, cy) + 2), h)):
            for x in range(max(int(min(ax, bx, cx) - 1.5), 0), min(int(max(ax, bx, cx) + 2), w)):
                gx, gy = x + 0.5, y + 0.5
                l0 = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / den
                l1 = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / den
                l2 = 1 - l0 - l1
                if min(l0, l1, l2) > -0.04 and (full[y, x] == 0 or min(l0, l1, l2) >= 0):
                    for k in range(m):
                        out[y, x, k] = l0 * attr[a, k] + l1 * attr[b, k] + l2 * attr[c, k]
                    full[y, x] = 1
    return out, full


_noise = {}


def grain(p, size, seed, octaves=3):
    """soft noise in space, 0..1, through three slices"""
    from tiles import noise
    if seed not in _noise:
        _noise[seed] = noise(256, 8, seed, octaves, 0.55)
    a = _noise[seed]
    k = 256 / (size * 8)
    q = [nd.map_coordinates(a, [(p[:, i] * k + 31 * i) % 256, (p[:, j] * k + 77 * j) % 256], order=1, mode="grid-wrap") for i, j in ((0, 1), (1, 2), (2, 0))]
    return (q[0] + q[1] * 1.5 + q[2]) / 3.5


VEINS = [  # on the side of the horse, (z, y)
    [(0.30, 0.86), (0.18, 0.905), (0.02, 0.900), (-0.14, 0.925), (-0.22, 0.965)], [(0.18, 0.905), (0.10, 0.955), (0.00, 0.975)], [(0.02, 0.900), (-0.05, 0.950), (-0.12, 1.010)],
    [(0.470, 0.89), (0.478, 0.77), (0.468, 0.64), (0.462, 0.56)], [(0.478, 0.77), (0.452, 0.70), (0.440, 0.62)],
    [(-0.400, 0.93), (-0.450, 0.83), (-0.540, 0.725), (-0.640, 0.640)], [(-0.450, 0.83), (-0.500, 0.800), (-0.590, 0.720)]]
FACE_VEINS = [[(0.235, -0.115), (0.300, -0.100), (0.365, -0.066), (0.430, -0.040)], [(0.300, -0.100), (0.355, -0.090), (0.420, -0.070)], [(0.365, -0.066), (0.380, -0.040), (0.395, -0.020)], [(0.200, -0.205), (0.240, -0.175), (0.262, -0.140)]]


def small(p):
    """what is too fine for the clay: veins, creases of skin, the unevenness of living hide"""
    from clay import line
    p = p.astype(np.float32)
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    s, o = shape.on_head(p)
    on_face = ease(0.05, 0.12, s) * (y > 1.45)
    h = np.zeros(len(p))
    for v in VEINS:
        h += line(z, y, v, 0.0042, 0.0017, 0.15) * (1 - on_face) * ease(0.05, 0.12, x)
    for v in FACE_VEINS:
        h += line(s, o, v, 0.0036, 0.0014, 0.15) * on_face * ease(0.02, 0.035, x)
    # skin gathers where the elbow, stifle and throat fold
    for c, d, n, gap, high in (((0.325, 0.955), (0.6, 0.8), 5, 0.017, 0.0016), ((-0.285, 1.035), (0.9, 0.4), 4, 0.022, 0.0020)):
        u = (z - c[0]) * d[0] + (y - c[1]) * d[1]
        v = -(z - c[0]) * d[1] + (y - c[1]) * d[0]
        h -= high * np.exp(-(u / (gap * n * 0.45)) ** 2 - (v / 0.055) ** 2) * (0.5 + 0.5 * np.cos(u / gap * 6.283 + v * 9)) * (x > 0.1)
    u = s - 0.12 - (o + 0.2) * 0.4
    h -= 0.0016 * np.exp(-((s - 0.055) / 0.035) ** 2 - ((o + 0.185) / 0.05) ** 2) * (0.5 + 0.5 * np.cos(u / 0.016 * 6.283)) * (y > 1.4)
    h += (grain(p, 0.06, 71) - 0.5) * 0.0012 + (grain(p, 0.022, 72) - 0.5) * 0.0005
    # rings on the horn of the hoof
    horn = is_horn(p)
    h += horn * (0.0004 * np.sin(y / 0.0085 * 6.283 + 3 * grain(p, 0.05, 73)))
    return h


def is_horn(p):
    """1 on the hoof, below the hairline"""
    y, z = p[:, 1], p[:, 2]
    fore = z > 0
    zf, zb = np.where(fore, 0.622, -0.548) - y / np.where(fore, 1.24, 1.36), np.where(fore, 0.468, -0.694) + y * 0.25
    top = 0.052 + 0.046 * np.clip((z - zb) / (zf - zb), 0, 1)
    return ease(0.004, -0.004, y - top + 0.004)


def coat(p, n):
    """what the colours of the coat follow. red: how dark a dark-legged horse is here. green: how near the middle of a white face, horn on the
    legs, dapples on the body. blue: lighter or darker than the rest, 0.5 neither"""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    s, o = shape.on_head(p.astype(np.float32))
    head = ease(-0.02, 0.03, s) * (y > 1.45) * (z > 0.75)
    rough = grain(p, 0.05, 81) - 0.5
    streak = grain(p * [1, 0.25, 1], 0.018, 82) - 0.5
    fore = z > 0.1
    # legs: black to the knee and hock, fading up the forearm and gaskin; muzzle, ear tips, the line of the mane and tail
    free = np.where(fore, ease(0.92, 0.85, y), ease(1.02, 0.92, y))
    dark = np.where(fore, ease(0.80, 0.44, y + rough * 0.13 + streak * 0.10), ease(0.90, 0.52, y + (z + 0.6) * 0.4 + rough * 0.13 + streak * 0.10)) * free
    dark = np.maximum(dark, ease(0.44, 0.58, s + rough * 0.06) * head * 0.85)
    dark = np.maximum(dark, 0.35 * ease(0.32, 0.47, s + rough * 0.10) * head)
    e = np.linalg.norm(np.stack([x, y, z], 1) - shape.EYE, axis=1)
    dark = np.maximum(dark, 0.75 * ease(0.052, 0.026, e))
    crest = (y - 1.235) * shape.CREST[0] + (z - 0.400) * shape.CREST[1]
    dark = np.maximum(dark, 0.7 * ease(0.055, 0.015, x) * ease(0.17, 0.21, crest) * ease(1.42, 1.50, y))
    # a blaze: how near the middle of the face
    white = head * ease(-0.045, -0.012, o) * np.clip(1 - (x + rough * 0.018 + streak * 0.012) / 0.060, 0, 1)
    white = np.maximum(white, is_horn(p))
    # light and dark: pale below and inside the flank, dark along the back, dapples over ribs and quarters
    tone = np.full(len(p), 0.5)
    tone += 0.20 * ease(0.2, -0.7, n[:, 1]) * ease(0.60, 0.80, y) + 0.10 * ease(1.02, 0.86, y) * ease(0.55, 0.75, y)
    tone -= 0.13 * ease(0.45, 0.95, n[:, 1]) * ease(1.1, 1.3, y)
    tone += 0.13 * np.exp(-((z + 0.27) / 0.07) ** 2 - ((y - 1.03) / 0.08) ** 2)
    tone += 0.10 * head * ease(0.30, 0.42, s) * (1 - ease(0.45, 0.50, s))
    where = np.exp(-((z + 0.50) / 0.30) ** 2 - ((y - 1.22) / 0.20) ** 2) + np.exp(-((z - 0.05) / 0.36) ** 2 - ((y - 1.08) / 0.17) ** 2) * 0.8 + np.exp(-((z - 0.55) / 0.20) ** 2 - ((y - 1.18) / 0.18) ** 2) * 0.6
    # his dapples lie where a face or a hoof is not, 0.5 is neither light nor dark
    body = (y > 0.5) & (y < 1.44) & (head < 0.01)
    white = np.where(body, 0.5 + 0.5 * np.clip(where, 0, 1) * dapple(p) * ease(0.05, 0.12, x) * ease(1.44, 1.38, y) * ease(0.5, 0.6, y), white)
    tone += rough * 0.10 + streak * 0.06
    return np.stack([np.clip(dark, 0, 1), np.clip(white, 0, 1), np.clip(tone, 0, 1)], 1)


def dapple(p, gap=0.052):
    """pale rounds in a darker net, -1..1, on the side view"""
    r = np.random.default_rng(5)
    a, b = p[:, 2] / gap, p[:, 1] / gap
    ia, ib = np.floor(a).astype(int), np.floor(b).astype(int)
    jit = r.random((64, 64, 3))
    best, second = np.full(len(p), 9.0), np.full(len(p), 9.0)
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            k = jit[(ia + i) % 64, (ib + j) % 64]
            d = np.hypot(ia + i + 0.15 + 0.7 * k[:, 0] - a, ib + j + 0.15 + 0.7 * k[:, 1] - b) * (0.85 + 0.4 * k[:, 2])
            second = np.where(d < best, best, np.minimum(second, d))
            best = np.minimum(best, d)
    return np.clip((second - best) * 2.2 - 0.55, -1, 1)


def flow(p, n):
    """which way the hair lies"""
    s, o = shape.on_head(p.astype(np.float32))
    head = (ease(-0.02, 0.05, s) * (p[:, 1] > 1.45) * (p[:, 2] > 0.75))[:, None]
    leg = np.where(p[:, 2] > 0.1, ease(1.02, 0.88, p[:, 1]), ease(1.12, 0.95, p[:, 1]))[:, None]
    d = np.array([0, -0.42, -0.90]) * (1 - leg) + np.array([0, -1.0, 0.0]) * leg
    d = d * (1 - head) + np.array([0, shape.DOWN[0], shape.DOWN[1]]) * head
    d = d - n * (d * n).sum(1, keepdims=True)
    return d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)


class Hide:
    """a part of the horse's skin: half of it laid flat once and used on both sides"""
    tile, slot, part, tone, twin = "hide", "coat", "body", 0.5, None

    def __init__(self, name, vol, v, n, tri, uv, size, density):
        # counter-clockwise from outside
        if (np.cross(v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]]) * n[tri[:, 0]]).sum() < 0:
            tri = tri[:, ::-1]
        self.name, self.vol, self.v, self.n, self.tri, self.uv, self.size, self.density = name, vol, v, n, tri, uv, np.asarray(size, float), density
        self.flat = np.array([[[0, 0], [size[0] / density, 0]], [[0, size[1] / density], [size[0] / density, size[1] / density]]], float)
        self.rect = None
        self.t = flesh.tangents(v, n, uv, tri)
        self.lay()

    def lay(self):
        """the hair's own places: each piece of hide turned so its hairs run down the picture"""
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        f = self.tri
        k = len(self.v)
        m, lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (k, k)), False)
        T, S = self.t[:, :3], self.t[:, 3:]
        Bi = np.cross(self.n, T) * S
        d = flow(self.v, self.n)
        a = np.stack([(d * T).sum(1), (d * Bi).sum(1)], 1)           # the hair's way in the picture
        self.uv2 = np.zeros((k, 2))
        for i in range(m):
            on = lab == i
            w = a[on].sum(0)
            w = w / max(np.linalg.norm(w), 1e-6)
            q = self.uv[on] / self.density
            self.uv2[on] = np.stack([q @ [w[1], -w[0]], q @ w], 1) + [i * 0.37 % 1, i * 0.61 % 1]

    def bake(self, w, h):
        """slopes, shade and colours for every dot"""
        k = np.array([w, h]) / self.size
        attr = np.concatenate([self.v, self.n, self.t], 1).astype(np.float32)
        img, full = spread((self.uv * k).astype(np.float32), self.tri, attr, w, h)
        on = full > 0
        a = img[on]
        n = a[:, 3:6] / np.linalg.norm(a[:, 3:6], axis=1, keepdims=True)
        p = a[:, :3].copy()
        for _ in range(3):                                          # from the light mesh to the clay
            p -= n * np.clip(self.vol.at(p), -0.03, 0.03)[:, None]
        E = np.eye(3, dtype=np.float32)
        fold = lambda q: np.concatenate([np.abs(q[:, :1]), q[:, 1:]], 1)
        e = 0.006
        g = np.stack([shape.horse(p + E[i] * e) - shape.horse(p - E[i] * e) for i in range(3)], 1) / (2 * e)
        g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        e = 0.0018
        g -= np.stack([small(fold(p + E[i] * e)) - small(fold(p - E[i] * e)) for i in range(3)], 1) / (2 * e)
        g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        t = a[:, 6:9] - n * (a[:, 6:9] * n).sum(1, keepdims=True)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        b = np.cross(n, t) * np.sign(a[:, 9:10])
        c = np.maximum((g * n).sum(1), 0.25)
        q = np.stack([(g * t).sum(1), (g * b).sum(1), c], 1)
        q /= np.linalg.norm(q, axis=1, keepdims=True)
        shade = sky(self.vol.d, self.vol.lo, self.vol.step, p.astype(np.float32), g.astype(np.float32), 0.45, 48, 0.0)
        out = np.zeros((h, w, 4), np.float32)
        out[on, 0], out[on, 1], out[on, 2], out[on, 3] = q[:, 0] * 0.5 + 0.5, q[:, 1] * 0.5 + 0.5, np.clip(shade * 1.06, 0, 1), 1
        look = np.zeros((h, w, 4), np.float32)
        look[on, :3], look[on, 3] = coat(p, g), 1
        return out, look

    def bared(self):
        """the same skin without what a trapper hides"""
        import copy
        x, y, z = np.abs(self.v[:, 0]), self.v[:, 1], self.v[:, 2]
        up = (y - 1.235) * shape.UPWARD[0] + (z - 0.400) * shape.UPWARD[1]
        tail = np.hypot(np.hypot(x, y - 1.36), z + 0.82)
        hid = (y > 0.72) & (((z < -0.27) & (tail > 0.13)) | ((z > 0.235) & (up < 0.56)))
        b = copy.copy(self)
        b.tri, b.twin = self.tri[~hid[self.tri].all(1)], self
        return b

    def mesh(self):
        layer, x0, y0, w, h = self.rect
        k = np.array([w, h]) / self.size
        uv = (self.uv * k + [x0, y0]) / grid.PAGE
        m = np.array([-1.0, 1, 1])
        V = np.concatenate([self.v, self.v * m])
        W = weights(np.concatenate([self.v + [1e-6, 0, 0], self.v * m - [1e-6, 0, 0]]))
        # each leg is a part of its own, so it can have a white foot
        legs = [[B[b + s] for b in names] for s in ("_r", "_l") for names in (("gaskin", "cannon", "foot"), ("fore", "shank", "toe"))]
        part = np.zeros(len(V), np.uint8)
        for i, own in enumerate(legs):
            part[(W[:, own].sum(1) > 0.5) & (V[:, 1] < 0.8)] = 8 + i
        return dict(v=V, n=np.concatenate([self.n, self.n * m]), t=np.concatenate([self.t, self.t * [-1, 1, 1, -1]]), uv=np.concatenate([uv, uv]),
                    uv2=np.concatenate([self.uv2, self.uv2]), tri=np.concatenate([self.tri, self.tri[:, ::-1] + len(self.v)]), w=W,
                    sway=np.zeros(len(V)), layer=layer, tile=self.tile, slot=self.slot, part=part, tone=self.tone)


def round_the_head(p):
    """places on a head unrolled about its own length: across (0 the edge of the jaw, 1 the ridge of the face) and along"""
    s, o = shape.on_head(p.astype(np.float32))
    at = np.array([t for t, _ in shape.HEAD])
    mid = np.interp(s, at, [(k[0][1] + k[-1][1]) / 2 for _, k in shape.HEAD])
    return np.stack([np.arctan2(o - mid, np.maximum(p[:, 0], 0)) / np.pi + 0.5, s], 1)


def skin_of(density=560, triangles=5200):
    """the whole skin as a body and a head"""
    vol, v, f = fine()
    v = settle(v, f)
    n = vol.slope(v, 0.006)
    # the head and the joints of the legs keep more of their shape than the barrel does
    s, o = shape.on_head(v.astype(np.float32))
    face = ease(-0.05, 0.10, s) * (v[:, 2] > 0.7) * (v[:, 1] > 1.4)
    big = v + face[:, None] * (v - [0, 1.8, 1.15]) * 0.9
    low = ease(0.75, 0.5, v[:, 1])
    big[:, 0] += low * (v[:, 0] - 0.135) * 0.4
    big[:, 2] += low * (v[:, 2] - np.where(v[:, 2] > 0, 0.46, -0.70)) * 0.4
    key = {tuple(np.round(b, 7)): i for i, b in enumerate(big)}
    lv, _, lf = lighter(big, n, f, triangles)
    ids = np.array([key[tuple(np.round(b, 7))] for b in lv])
    v, n = v[ids], n[ids]
    s, o = shape.on_head(v.astype(np.float32))
    # the seam runs behind the jaw and the ears
    mine = (s - np.clip((-o - 0.05) / 0.20, 0, 1) * 0.050 > 0.012) & (v[:, 1] > 1.45) & (v[:, 2] > 0.75)
    on = mine[lf].sum(1) >= 2
    out = []
    used, g = np.unique(lf[on], return_inverse=True)
    q = round_the_head(v[used])
    lo, hi = q[:, 1].min(), q[:, 1].max()
    size = np.array([0.36, hi - lo + 0.02]) * density * 1.35
    uv = np.stack([0.02 + 0.96 * q[:, 0], (q[:, 1] - lo + 0.01) / (hi - lo + 0.02)], 1) * size
    out.append(Hide("face", vol, v[used], n[used], g.reshape(-1, 3), uv, size, density * 1.35))
    used, g = np.unique(lf[~on], return_inverse=True)
    who, tri, uv, size, charts = unfold(v[used], n[used], g.reshape(-1, 3), density)
    out.append(Hide("body", vol, v[used][who], n[used][who], tri, uv, size, density))
    print("skin: face %d triangles, body %d in %d pieces, %s dots" % (on.sum(), (~on).sum(), charts, size.round()))
    return vol, out


if __name__ == "__main__":
    from PIL import Image
    t0 = time.time()
    _, parts = skin_of()
    print("%.1f s" % (time.time() - t0))
    for p in parts:
        w, k = [int(x) for x in p.size]
        im, look = p.bake(w, k)
        Image.fromarray((np.clip(np.concatenate([im[..., :3], look[..., :3]], 1), 0, 1) * 255).astype(np.uint8)).save(OUT + "/hide_%s.png" % p.name)
        print("baked", p.name, "%.1f s" % (time.time() - t0))
