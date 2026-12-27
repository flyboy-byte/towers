"""Sculpting with distances: shapes swept along lines, joined softly, pushed out and in where muscles and bones lie,
and cut into triangles at the end. Half a beast is enough: x is the distance from the middle."""
import math

import numba as nb
import numpy as np
from scipy.interpolate import PchipInterpolator

TURN = 240                      # directions a section is kept in


def section(points):
    """radius by direction of a closed half section given as (side, up) points from the bottom to the top of the middle line"""
    p = np.asarray(points, float)
    a = np.arctan2(p[:, 1], p[:, 0])
    r = np.hypot(p[:, 0], p[:, 1])
    o = np.argsort(a)
    a, r = a[o], r[o]
    a[0], a[-1] = -np.pi / 2, np.pi / 2
    # round the middle line and on, so the curve comes in level there
    A = np.concatenate([-np.pi - a[1:4][::-1], a, np.pi - a[-4:-1][::-1]])
    R = np.concatenate([r[1:4][::-1], r, r[-4:-1][::-1]])
    f = PchipInterpolator(A, R)
    t = np.arange(TURN) / TURN * 2 * np.pi
    t = np.arctan2(np.sin(t), np.abs(np.cos(t)))
    return f(t)


def oval(front, back, out, inner, n=2.0):
    """radius by direction of an oval with its own reach to each side; n over 2 makes it boxy"""
    t = np.arange(TURN) / TURN * 2 * np.pi
    c, s = np.cos(t), np.sin(t)
    return ((np.abs(c) / np.where(c > 0, out, inner)) ** n + (np.abs(s) / np.where(s > 0, front, back)) ** n) ** (-1 / n)


class Stack:
    """sections stacked along a straight line, each with its own middle. along, up: unit vectors in (y, z); stations: (how far along,
    how far aside its middle lies, how far up, radii)"""

    def __init__(self, start, along, up, stations, dense=420):
        t = np.array([s[0] for s in stations], float)
        c = np.array([s[1:3] for s in stations], float)
        R = np.array([s[3] for s in stations], float)
        T = np.linspace(t[0], t[-1], dense)
        self.t0, self.step = float(t[0]), float((t[-1] - t[0]) / (dense - 1))
        self.c = PchipInterpolator(t, c, axis=0)(T).astype(np.float32)
        self.R = np.maximum(PchipInterpolator(t, R, axis=0)(T), 1e-3).astype(np.float32)
        self.o, self.a, self.u = (np.asarray(k, np.float32) for k in (start, along, up))

    def __call__(self, p):
        return _stack(p, self.o, self.a, self.u, self.t0, self.step, self.c, self.R)

    def middle(self, t):
        """the middle of the section at t, in the game's axes"""
        f = np.clip((np.asarray(t, float) - self.t0) / self.step, 0, len(self.c) - 1)
        c = np.stack([np.interp(f, np.arange(len(self.c)), self.c[:, k]) for k in (0, 1)], -1)
        yz = self.o + np.asarray(t, float)[..., None] * self.a + c[..., 1:] * self.u
        return np.concatenate([c[..., :1], yz], -1)


@nb.njit(parallel=True, fastmath=True, cache=True)
def _stack(p, o, a, u, t0, step, c, R):
    n, m, T = len(p), len(c), R.shape[1]
    out = np.empty(n, np.float32)
    turn = 2 * math.pi / T
    for i in nb.prange(n):
        y, z = p[i, 1] - o[0], p[i, 2] - o[1]
        t = y * a[0] + z * a[1]
        f = (t - t0) / step
        over = max(-f, f - (m - 1), 0.0) * step
        f = min(max(f, 0.0), m - 1.0)
        j = min(int(f), m - 2)
        w = f - j
        sx = abs(p[i, 0]) - (c[j, 0] * (1 - w) + c[j + 1, 0] * w)
        ux = y * u[0] + z * u[1] - (c[j, 1] * (1 - w) + c[j + 1, 1] * w)
        g = math.atan2(ux, sx) / turn
        if g < 0:
            g += T
        k0 = int(g) % T
        tw = g - int(g)
        k1 = (k0 + 1) % T
        r0 = R[j, k0] * (1 - w) + R[j + 1, k0] * w
        r1 = R[j, k1] * (1 - w) + R[j + 1, k1] * w
        r = r0 * (1 - tw) + r1 * tw
        rho = math.sqrt(sx * sx + ux * ux)
        ga = (r1 - r0) / turn / max(r, 1e-3)
        gl = ((R[j + 1, k0] - R[j, k0]) * (1 - tw) + (R[j + 1, k1] - R[j, k1]) * tw) / step
        if rho > 1e-5:
            gl += ((c[j + 1, 0] - c[j, 0]) * sx + (c[j + 1, 1] - c[j, 1]) * ux) / rho / step
        e = (rho - r) / math.sqrt(1 + min(ga * ga, 4.0) + min(gl * gl, 16.0))
        if over > 0:
            e = math.sqrt(max(e, 0.0) ** 2 + over * over)
        out[i] = e
    return out


@nb.njit(parallel=True, fastmath=True, cache=True)
def join(a, b, k):
    """the two as one, with the crease between them filled over a width k"""
    o = np.empty(len(a), np.float32)
    for i in nb.prange(len(a)):
        h = max(k - abs(a[i] - b[i]), 0.0) / k
        o[i] = min(a[i], b[i]) - h * h * k * 0.25
    return o


@nb.njit(parallel=True, fastmath=True, cache=True)
def carve(a, b, k):
    """b taken out of a"""
    o = np.empty(len(a), np.float32)
    for i in nb.prange(len(a)):
        h = max(k - abs(a[i] + b[i]), 0.0) / k
        o[i] = max(a[i], -b[i]) + h * h * k * 0.25
    return o


def blob(p, at, r, axes=None):
    q = p - np.asarray(at, np.float32)
    if axes is not None:
        q = q @ np.asarray(axes, np.float32).T
    r = np.asarray(r, np.float32)
    k0 = np.linalg.norm(q / r, axis=1)
    k1 = np.linalg.norm(q / (r * r), axis=1)
    return (k0 * (k0 - 1) / np.maximum(k1, 1e-5)).astype(np.float32)


# ---------------------------------------------------------------- painting muscles on a side view
def line(a, b, pts, wide, high, ends=0.18):
    """a ridge or, below zero, a groove along a bent line in the plane of a and b, fading at its ends"""
    pts = np.asarray(pts, float)
    run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pts, axis=0).T))])
    t = np.linspace(0, run[-1], 32)
    c = PchipInterpolator(run, pts, axis=0)(t) if len(pts) > 2 else pts[0] + (pts[1] - pts[0]) * (t / run[-1])[:, None]
    return _line(np.asarray(a, np.float32), np.asarray(b, np.float32), c.astype(np.float32), float(wide), float(high), float(ends))


@nb.njit(parallel=True, fastmath=True, cache=True)
def _line(a, b, c, wide, high, ends):
    o = np.zeros(len(a), np.float32)
    m = len(c)
    for i in nb.prange(len(a)):
        best, at = 1e9, 0.0
        for j in range(m - 1):
            dx, dy = c[j + 1, 0] - c[j, 0], c[j + 1, 1] - c[j, 1]
            t = ((a[i] - c[j, 0]) * dx + (b[i] - c[j, 1]) * dy) / (dx * dx + dy * dy + 1e-12)
            t = min(max(t, 0.0), 1.0)
            q = (a[i] - c[j, 0] - dx * t) ** 2 + (b[i] - c[j, 1] - dy * t) ** 2
            if q < best:
                best, at = q, j + t
        if best < 9 * wide * wide:
            t = at / (m - 1)
            e = min(1.0, min(t, 1 - t) / ends) if ends > 0 else 1.0
            o[i] = high * math.exp(-best / (wide * wide)) * e * e * (3 - 2 * e)
    return o


def patch(a, b, at, r, lean, high, flat=1.0):
    """a soft swelling: at its middle, r its reach along and across, lean the way its length runs (radians from the first axis)"""
    c, s = math.cos(lean), math.sin(lean)
    u = ((a - at[0]) * c + (b - at[1]) * s) / r[0]
    v = (-(a - at[0]) * s + (b - at[1]) * c) / r[1]
    q = (u * u + v * v) ** flat
    return (high * np.exp(-q * 1.2)).astype(np.float32)


# ---------------------------------------------------------------- volumes
class Volume:
    def __init__(self, lo, hi, step):
        self.lo, self.step = np.asarray(lo, np.float32), step
        self.n = tuple(int(math.ceil((b - a) / step)) + 1 for a, b in zip(lo, hi))
        self.d = None

    def points(self, every=1):
        ax = [self.lo[k] + np.arange(0, self.n[k], every, dtype=np.float32) * self.step for k in range(3)]
        g = np.meshgrid(*ax, indexing="ij")
        return np.stack([a.ravel() for a in g], 1), g[0].shape

    def fill(self, shape, band=0.05, coarse=4):
        """the shape's distances, worked out finely only near its skin"""
        from scipy import ndimage as nd
        p, s = self.points(coarse)
        rough = shape(p).reshape(s)
        idx = [np.arange(self.n[k]) / coarse for k in range(3)]
        G = np.meshgrid(*idx, indexing="ij")
        d = nd.map_coordinates(rough, G, order=1, mode="nearest").astype(np.float32)
        near = np.abs(d) < band
        p, _ = self.points()
        d[near] = shape(p[near.ravel()])
        self.d = d
        return self

    def at(self, p):
        """distance at points"""
        return _at(self.d, np.asarray(p, np.float32), self.lo, self.step)

    def slope(self, p, h=None):
        """the way out at points"""
        h = h or self.step
        p = np.asarray(p, np.float32)
        g = np.stack([self.at(p + np.eye(3, dtype=np.float32)[k] * h) - self.at(p - np.eye(3, dtype=np.float32)[k] * h) for k in range(3)], 1)
        return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)

    def skin(self):
        from skimage import measure
        v, f, _, _ = measure.marching_cubes(self.d, 0.0, spacing=(self.step,) * 3)
        return v + self.lo, f[:, ::-1]


@nb.njit(fastmath=True, cache=True)
def _tri(d, x, y, z):
    nx, ny, nz = d.shape
    x = min(max(x, 0.0), nx - 1.001)
    y = min(max(y, 0.0), ny - 1.001)
    z = min(max(z, 0.0), nz - 1.001)
    i, j, k = int(x), int(y), int(z)
    u, v, w = x - i, y - j, z - k
    return ((d[i, j, k] * (1 - u) + d[i + 1, j, k] * u) * (1 - v) + (d[i, j + 1, k] * (1 - u) + d[i + 1, j + 1, k] * u) * v) * (1 - w) + \
           ((d[i, j, k + 1] * (1 - u) + d[i + 1, j, k + 1] * u) * (1 - v) + (d[i, j + 1, k + 1] * (1 - u) + d[i + 1, j + 1, k + 1] * u) * v) * w


@nb.njit(parallel=True, fastmath=True, cache=True)
def _at(d, p, lo, step):
    o = np.empty(len(p), np.float32)
    for i in nb.prange(len(p)):
        o[i] = _tri(d, (abs(p[i, 0]) - lo[0]) / step, (p[i, 1] - lo[1]) / step, (p[i, 2] - lo[2]) / step)
    return o


@nb.njit(parallel=True, fastmath=True, cache=True)
def _look(d, lo, step, eye, right, up, fwd, half, W, H, sun):
    im = np.zeros((H, W, 3), np.float32)
    far = 14.0
    for r in nb.prange(H):
        for c in range(W):
            a, b = (c + 0.5 - W / 2) / (H / 2) * half, (H / 2 - r - 0.5) / (H / 2) * half
            dx = fwd[0] + right[0] * a + up[0] * b
            dy = fwd[1] + right[1] * a + up[1] * b
            dz = fwd[2] + right[2] * a + up[2] * b
            l = math.sqrt(dx * dx + dy * dy + dz * dz)
            dx, dy, dz = dx / l, dy / l, dz / l
            t, hit = 0.0, False
            for _ in range(260):
                x, y, z = eye[0] + dx * t, eye[1] + dy * t, eye[2] + dz * t
                # off the block of distances: step to it
                ox = max(abs(x) - (lo[0] + (d.shape[0] - 1) * step), 0.0)
                oy = max(max(lo[1] - y, y - (lo[1] + (d.shape[1] - 1) * step)), 0.0)
                oz = max(max(lo[2] - z, z - (lo[2] + (d.shape[2] - 1) * step)), 0.0)
                off = math.sqrt(ox * ox + oy * oy + oz * oz)
                e = off + 0.004 if off > 0 else _tri(d, (abs(x) - lo[0]) / step, (y - lo[1]) / step, (z - lo[2]) / step)
                if e < 0.0006 and off == 0:
                    hit = True
                    break
                t += max(e * 0.75, 0.0008)
                if t > far:
                    break
            floor = (-eye[1]) / dy if dy < -1e-4 else 1e9
            if not hit and floor < 60:
                x, z = eye[0] + dx * floor, eye[2] + dz * floor
                y = 0.0
                n0, n1, n2, base = 0.0, 1.0, 0.0, 0.32
            elif hit:
                h = step
                n0 = (_tri(d, (abs(x + h) - lo[0]) / step, (y - lo[1]) / step, (z - lo[2]) / step) - _tri(d, (abs(x - h) - lo[0]) / step, (y - lo[1]) / step, (z - lo[2]) / step))
                n1 = (_tri(d, (abs(x) - lo[0]) / step, (y + h - lo[1]) / step, (z - lo[2]) / step) - _tri(d, (abs(x) - lo[0]) / step, (y - h - lo[1]) / step, (z - lo[2]) / step))
                n2 = (_tri(d, (abs(x) - lo[0]) / step, (y - lo[1]) / step, (z + h - lo[2]) / step) - _tri(d, (abs(x) - lo[0]) / step, (y - lo[1]) / step, (z - h - lo[2]) / step))
                l = math.sqrt(n0 * n0 + n1 * n1 + n2 * n2) + 1e-9
                n0, n1, n2, base = n0 / l, n1 / l, n2 / l, 0.55
            else:
                im[r, c, :] = 0.75
                continue
            # shade: open sky by feeling outwards, sun by feeling towards it
            occ, w = 0.0, 1.0
            for q in range(5):
                f = 0.015 + 0.055 * q
                e = _tri(d, (abs(x + n0 * f) - lo[0]) / step, (y + n1 * f - lo[1]) / step, (z + n2 * f - lo[2]) / step)
                occ += w * max(f - e, 0.0) / f
                w *= 0.7
            sky = max(1 - occ * 0.42, 0.12)
            lit, tt = 1.0, 0.012
            for _ in range(60):
                sx, sy, sz = x + n0 * 0.006 + sun[0] * tt, y + n1 * 0.006 + sun[1] * tt, z + n2 * 0.006 + sun[2] * tt
                if abs(sx) > 0.6 or sy > 2.4 or abs(sz) > 1.7:
                    break
                e = _tri(d, (abs(sx) - lo[0]) / step, (sy - lo[1]) / step, (sz - lo[2]) / step)
                lit = min(lit, max(e, 0.0) * 22 / tt)
                if lit < 0.02:
                    break
                tt += max(e, 0.006)
            nl = max(n0 * sun[0] + n1 * sun[1] + n2 * sun[2], 0.0)
            g = base * (0.42 * sky * (0.65 + 0.35 * n1) + 1.05 * nl * lit)
            im[r, c, 0], im[r, c, 1], im[r, c, 2] = g * 1.02, g, g * 0.97
    return im


def look(vol, path, views, size=(560, 520), sun=(0.45, 0.72, 0.42)):
    """pictures of the clay side by side. views: (yaw, pitch, distance, target, field of view); yaw 0 sees its face"""
    from PIL import Image
    s = np.asarray(sun, np.float32)
    s = s / np.linalg.norm(s)
    ims = []
    for yaw, pitch, dist, at, fov in views:
        f = -np.array([math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch)], np.float32)
        eye = np.asarray(at, np.float32) - f * dist
        r = np.cross(f, [0, 1, 0]).astype(np.float32)
        r /= np.linalg.norm(r)
        u = np.cross(r, f).astype(np.float32)
        im = _look(vol.d, vol.lo, vol.step, eye, r, u, f, math.tan(math.radians(fov) / 2), size[0], size[1], s)
        ims.append((np.clip(im, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8))
    Image.fromarray(np.concatenate(ims, 1)).save(path)
