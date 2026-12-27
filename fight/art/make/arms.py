"""What a man carries. A weapon's grip is at the origin and it points along +Z with its edge down (-Y);
a shield faces +Z; a bow or crossbow hangs from the left forearm, whose hand is GRIP below the elbow."""
import numpy as np

import clothes  # noqa: F401  (brings Blender in first)
import limbs
import rig
from grid import Grid, noise_at

GRIP = 0.340
FULL = 2 * np.pi


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def solid(name, P, joint="weapon", tile="wood", slot="wood", relief=None, density=420, steps=((1, 1), (2, 2), (4, 4)), flat=None, out=None, seams=False, part="arm", tone=0.5, crease=0.0):
    P = np.asarray(P, float)
    W = np.zeros(P.shape[:2] + (len(rig.BONES),))
    W[..., rig.B[joint]] = 1
    return Grid(name, P, flat=flat, out=out or limbs.outward(P), W=W, relief=relief, tile=tile, slot=slot, density=density, steps=steps, seams=seams, part=part, tone=tone, crease=crease)


def ring(cols, rx, ry, square=0.0, spin=0.0):
    """a closed loop in a plane: an ellipse, or squarer"""
    a = np.linspace(0, FULL, cols + 1) + spin
    c, s = np.cos(a), np.sin(a)
    k = 1.0 / np.maximum((np.abs(c) ** (2 + 6 * square) + np.abs(s) ** (2 + 6 * square)) ** (1 / (2 + 6 * square)), 1e-6)
    p = np.stack([rx * c * k, ry * s * k], 1)
    p[-1] = p[0]
    return p


def along_z(rows, cols=10, square=0.0, spin=0.0):
    """rows: (z, rx, ry[, x, y]) from the butt to the point"""
    P = []
    for r in rows:
        z, rx, ry = r[:3]
        x, y = (r[3], r[4]) if len(r) > 3 else (0, 0)
        q = ring(cols, rx, ry, square, spin)
        P.append(np.stack([q[:, 0] + x, q[:, 1] + y, np.full(cols + 1, z)], 1))
    return np.array(P)


def along(path, radii, cols=8, up=(1, 0, 0), square=0.0):
    """a tube along any line of points. radii: (across `up`, along `up`) per point"""
    c = np.asarray(path, float)
    d = np.gradient(c, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    P = []
    up = np.asarray(up, float)
    for k in range(len(c)):
        u = up - d[k] * (up @ d[k])
        u /= np.linalg.norm(u)
        w = np.cross(d[k], u)
        q = ring(cols, radii[k][1], radii[k][0], square)
        P.append(c[k] + q[:, :1] * u + q[:, 1:] * w)
    return np.array(P)


def fine(rows, n):
    """more rows, gently rounded"""
    rows = np.asarray(rows, float)
    t = np.linspace(0, len(rows) - 1, n)
    return np.stack([np.interp(t, np.arange(len(rows)), rows[:, k]) for k in range(rows.shape[1])], 1)


def turned(rows, about="z", cols=12, at=(0, 0, 0)):
    """a lathe: rows of (along, radius)"""
    P = []
    for a, r in rows:
        q = ring(cols, r, r)
        z = np.full(cols + 1, a)
        P.append(np.stack({"z": [q[:, 0], q[:, 1], z], "x": [z, q[:, 0], q[:, 1]], "y": [q[:, 1], z, q[:, 0]]}[about], 1) + np.array(at))
    return np.array(P)


# ---------------------------------------------------------------- surfaces
def grain(u, v):
    return 0.0007 * (noise_at(u, v * 0.12, 0.25, 9, 401, 3) - 0.5)


def wrap(pitch=0.009, high=0.0014):
    return lambda u, v: high * np.abs(np.sin(np.pi * (v + u * 0.12) / pitch)) ** 0.6


def beaten(u, v):
    """hammered and nicked"""
    return 0.0006 * (noise_at(u, v, 0.18, 12, 411, 2) - 0.5) - 0.0010 * smoothstep(0.70, 0.78, noise_at(u, v, 0.30, 16, 412, 2))


def nicked(u, v):
    return -0.0004 * smoothstep(0.66, 0.72, noise_at(u, v * 0.3, 0.2, 14, 413, 2))


# ---------------------------------------------------------------- pieces shared by many arms
def haft(z0, z1, r=0.015, name="haft", knots=0.0012, cols=8, rows=14, joint="weapon", taper=1.0, x=0.0, y=0.0):
    z = np.linspace(z0, z1, rows)
    wob = knots * np.interp(z, np.linspace(z0, z1, 9), np.sin(np.arange(9) * 2.3))
    rr = r * np.interp(z, [z0, z1], [1.0, taper])
    P = along_z([(z[0], 0.001, 0.001, x, y)] + [(a, q + 0.4 * w, q, x + w, y) for a, q, w in zip(z, rr, wob)] + [(z[-1], 0.001, 0.001, x, y)], cols)
    return solid(name, P, joint, "wood", "wood", grain, density=300, steps=((1, 1), (3, 2), (20, 2)))


def grip(z0, z1, rx=0.012, ry=0.016, name="grip"):
    z = np.linspace(z0, z1, 8)
    swell = 1 + 0.12 * np.sin(np.linspace(0, np.pi, 8))
    return solid(name, along_z([(a, rx * s, ry * s) for a, s in zip(z, swell)], 10), tile="leather", slot="leather", relief=wrap(), density=900, steps=((1, 1), (3, 2), (7, 2)))


def blade(length, wide=0.025, thick=0.0036, z0=0.095, name="blade", fuller=0.62, tip=0.14, taper=0.62, cols=24):
    """double edged; wide is half of it"""
    a = np.linspace(0, FULL, cols + 1)
    P = []
    ts = np.concatenate([np.linspace(0, 1 - tip, 12), 1 - tip * (1 - np.linspace(0, 1, 9)[1:]) ** 1.0])
    for t in ts:
        w = wide * (1 - (1 - taper) * min(t / (1 - tip), 1))
        if t > 1 - tip:
            k = (t - (1 - tip)) / tip
            w *= np.sqrt(max(1 - k ** 1.7, 0)) * (1 - 0.0 * k)
        w = max(w, 0.0004)
        y = -np.cos(a)
        flat = np.sign(np.sin(a)) * (1 - np.abs(y)) ** 0.62
        th = thick * (1 - 0.45 * t) * (w / wide) ** 0.4
        x = flat * th
        groove = smoothstep(fuller + 0.05, fuller - 0.03, t) * np.exp(-(y / 0.34) ** 4)
        x = x * (1 - 0.55 * groove)
        P.append(np.stack([x, y * w, np.full(cols + 1, z0 + length * t)], 1))
    P = np.array(P)
    P[:, -1] = P[:, 0]
    return solid(name, P, tile="steel", slot="blade", relief=nicked, density=620, steps=((1, 2), (4, 4), (10, 6)))


def cross(z=0.088, span=0.095, r=0.0075, droop=0.012, slot="steel"):
    y = np.linspace(-1, 1, 11)
    path = np.stack([np.zeros(11), y * span, z + droop * y * y], 1)
    rad = [(r * (0.8 + 0.35 * abs(k)), r * (0.85 + 0.45 * abs(k))) for k in y]
    P = along(path, rad, 8, square=0.35)
    P = np.concatenate([P[:1] * 0 + P[0].mean(0), P, P[-1:] * 0 + P[-1].mean(0)], 0)
    return solid("cross", P, tile="steel", slot=slot, density=700, steps=((1, 1), (3, 2), (12, 2)))


def pommel(z=-0.092, r=0.023, thick=0.0125, slot="steel"):
    t = np.linspace(-1, 1, 9)
    rows = [(k * thick, r * (1 - abs(k) ** 3.2) ** 0.5 + 0.0002) for k in t]
    return solid("pommel", turned(rows, "x", 14, (0, 0, z)), tile="steel", slot=slot, density=700, steps=((1, 1), (2, 2), (4, 4)))


def socket(z0, z1, r0, r1, slot="steel", name="socket", cols=10):
    rows = [(z0, 0.6 * r0, 0.6 * r0), (z0, r0, r0), (z0 + 0.006, r0 * 1.08, r0 * 1.08), (z0 + 0.012, r0, r0), ((z0 + z1) / 2, (r0 + r1) / 2, (r0 + r1) / 2), (z1, r1, r1)]
    return solid(name, along_z(rows, cols), tile="steel", slot=slot, relief=beaten, density=500, steps=((1, 1), (2, 2), (5, 5)))


def leaf(z0, z1, wide, thick, broad=0.3, slot="blade", name="leaf", neck=0.008, flat="y"):
    """a spear head with a ridge down the middle: flat across y"""
    n = 13
    cols = 16
    a = np.linspace(0, FULL, cols + 1)
    P = []
    for t in np.linspace(0, 1, n):
        if t < broad:
            k = smoothstep(0, 1, t / broad)
            w = neck + (wide - neck) * k
        else:
            w = wide * (1 - ((t - broad) / (1 - broad)) ** 1.35)
        w = max(w, 0.0005)
        th = thick * (1 - t) ** 0.6 + 0.0004
        th = max(th, neck * (1 - smoothstep(0, broad, t)))
        c, s = np.cos(a), np.sin(a)
        tri = np.sign(s) * (1 - np.abs(c)) ** 0.8
        mix = smoothstep(0, broad * 0.8, t)
        x = (tri * mix + s * (1 - mix)) * th
        P.append(np.stack([x, -c * w, np.full(cols + 1, z0 + (z1 - z0) * t)], 1))
    P = np.array(P)
    P[:, -1] = P[:, 0]
    if flat == "x":
        P = P[..., [1, 0, 2]] * [1, -1, 1]
    return solid(name, P, tile="steel", slot=slot, relief=nicked, density=620, steps=((1, 2), (3, 4), (6, 4)))


def cutter(name, sections, slot="blade", cols=16, density=560, bow=0.0, bevel=0.020):
    """an axe head. sections go from the haft out to the edge: (y, z of the lower side, z of the upper side, half thickness).
    bow: how far the corners of the edge lie behind its middle. Black from the forge but for the ground edge"""
    rows = fine(sections, max(8, len(sections) * 2 - 1))
    far = max(abs(rows[0][0]), abs(rows[-1][0]))
    P = []
    for y, lo, hi, th in rows:
        q = ring(cols, 1, 1, 0.5)
        bent = y - np.sign(y) * bow * smoothstep(0.25, 1.0, abs(y) / far) * q[:, 0] ** 2 if rows[-1][0] * y > 0 else np.full(cols + 1, y)
        P.append(np.stack([q[:, 1] * th, bent, (lo + hi) / 2 + q[:, 0] * (hi - lo) / 2], 1))
    first, last = P[0].mean(0), P[-1]
    P = [P[0] * 0 + first] + P + [last * [0, 1, 1]]
    g = solid(name, np.array(P), tile="steel", slot=slot, relief=beaten, density=density, steps=((1, 1), (2, 2), (4, 4)))
    # ground to an edge, and kept so
    end = g.flat[-2, :, 1].mean()
    g.relief = lambda u, v: beaten(u, v) - 0.0009 * np.clip((v - end + bevel) / bevel, 0, 1)
    if slot == "blade":
        g.dark = lambda u, v: np.where(v > end - bevel + 0.004 * (noise_at(u, v, 0.09, 9, 415, 2) - 0.5), 1.0, 0.44 + 0.22 * noise_at(u, v, 0.11, 14, 414, 3))
    return g


# ---------------------------------------------------------------- arms with a grip at the origin
def sword(length=0.74, wide=0.026, slot="steel"):
    return [grip(-0.074, 0.078), blade(length, wide), cross(slot=slot), pommel(slot=slot)]


def longsword():
    return [grip(-0.150, 0.082, 0.0125, 0.0165), blade(0.96, 0.026, 0.0042), cross(span=0.115), pommel(-0.172, 0.026, 0.014)]


def axe():
    head = [(0.022, 0.575, 0.625, 0.014), (-0.018, 0.572, 0.628, 0.013), (-0.038, 0.580, 0.628, 0.0070), (-0.075, 0.560, 0.640, 0.0036), (-0.112, 0.530, 0.668, 0.0022), (-0.138, 0.512, 0.684, 0.0013), (-0.150, 0.514, 0.682, 0.0003)]
    return [haft(-0.16, 0.655, 0.0135, rows=10), cutter("axehead", head, bow=0.020, bevel=0.016)]


def dane_axe():
    """broad and thin as a plate, its edge a bow"""
    head = [(0.024, 1.335, 1.395, 0.017), (-0.022, 1.330, 1.400, 0.016), (-0.046, 1.340, 1.402, 0.0075), (-0.092, 1.312, 1.428, 0.0036), (-0.138, 1.268, 1.470, 0.0024), (-0.176, 1.236, 1.502, 0.0014), (-0.192, 1.238, 1.500, 0.0003)]
    return [haft(-0.68, 1.45, 0.0165, rows=16), cutter("daneaxe", head, bow=0.034, bevel=0.022)]


def bearded():
    """the berserker's: broader still, its lower corner drawn down into a beard, a square hammer behind"""
    head = [(0.066, 1.135, 1.205, 0.0145), (0.060, 1.130, 1.210, 0.0165), (0.022, 1.125, 1.215, 0.0195), (-0.024, 1.125, 1.215, 0.0185), (-0.050, 1.138, 1.216, 0.0085), (-0.098, 1.090, 1.250, 0.0042), (-0.150, 1.010, 1.298, 0.0027), (-0.198, 0.952, 1.330, 0.0016), (-0.216, 0.954, 1.328, 0.0003)]
    return [haft(-0.60, 1.28, 0.0185, rows=14), cutter("great_axe", head, bow=0.036, bevel=0.024), grip(-0.09, 0.22, 0.021, 0.021, "wrapping")]


def mace(length=0.60, slot="steel"):
    parts = [haft(-0.13, length - 0.08, 0.0125, rows=8), grip(-0.09, 0.09, 0.016, 0.016)]
    core = [(length - 0.11, 0.016), (length - 0.08, 0.021), (length, 0.021), (length + 0.02, 0.014), (length + 0.045, 0.003)]
    parts.append(solid("macehead", turned(core, "z", 10), tile="steel", slot=slot, density=500, steps=((1, 1), (2, 2), (4, 5))))
    for k in range(6):
        a = k * FULL / 6
        t = np.linspace(0, 1, 7)
        rows = []
        for q in t:
            reach = 0.018 + 0.030 * np.sin(np.pi * min(q * 1.25, 1) ** 0.9) * (1 if q < 0.8 else (1 - q) / 0.2 * 0.9 + 0.1)
            rows.append([(0.0034 * np.cos(b), 0.010 + (reach - 0.010) * (0.5 - 0.5 * np.cos(b * 1.0)) if False else reach * (0.5 + 0.5 * np.sin(b)) + 0.012, length - 0.085 + 0.095 * q) for b in np.linspace(0, FULL, 9)])
        P = np.array(rows)
        P[..., 0] = 0.0034 * np.cos(np.linspace(0, FULL, 9))
        P[:, -1] = P[:, 0]
        c, s = np.cos(a), np.sin(a)
        P = np.stack([P[..., 0] * c - P[..., 1] * s, P[..., 0] * s + P[..., 1] * c, P[..., 2]], 2)
        parts.append(solid("flange%d" % k, P, tile="steel", slot=slot, density=500, steps=((1, 1), (2, 2), (6, 4))))
    return parts


def pike(length=2.62):
    return [haft(-0.95, length, 0.0165, rows=18, taper=0.82), socket(length - 0.16, length + 0.03, 0.0165, 0.012), leaf(length + 0.02, length + 0.30, 0.019, 0.007, 0.22, neck=0.010)]


def spear(back=0.85, length=1.75, wide=0.030, head=0.42, butt=True):
    parts = [haft(-back, length, 0.0155, rows=14, taper=0.9), socket(length - 0.06, length + 0.10, 0.0175, 0.011), leaf(length + 0.08, length + head + 0.03, wide, 0.0075, 0.26, neck=0.009)]
    if butt:
        parts.append(solid("butt", along_z([(-back - 0.10, 0.001, 0.001), (-back - 0.06, 0.007, 0.007), (-back + 0.02, 0.0165, 0.0165), (-back + 0.02, 0.012, 0.012)], 8), tile="steel", slot="steel", steps=((1, 1), (1, 2), (3, 2))))
    return parts


def javelin():
    return [haft(-0.62, 1.04, 0.0095, rows=9, taper=0.9), grip(-0.07, 0.07, 0.0125, 0.0125), socket(0.98, 1.08, 0.0110, 0.0070), leaf(1.07, 1.26, 0.017, 0.0050, 0.3, neck=0.006)]


def halberd():
    ax = [(0.0, 1.41, 1.59, 0.014), (0.032, 1.425, 1.585, 0.0085), (0.08, 1.405, 1.605, 0.0042), (0.13, 1.370, 1.650, 0.0026), (0.170, 1.338, 1.692, 0.0015), (0.184, 1.340, 1.690, 0.0003)]
    ax = [(-y, a, b, t) for y, a, b, t in ax]
    beak = [(0.0, 1.46, 1.56, 0.013), (0.05, 1.465, 1.53, 0.009), (0.11, 1.47, 1.50, 0.005), (0.165, 1.455, 1.462, 0.0010)]
    parts = [haft(-0.75, 1.42, 0.0175, rows=14), socket(1.30, 1.66, 0.0200, 0.0150), cutter("halberd_axe", ax, bow=0.022), cutter("beak", beak, slot="steel"), leaf(1.64, 2.03, 0.013, 0.009, 0.10, neck=0.012, slot="blade")]
    for s in (-1, 1):
        parts.append(solid("langet%d" % s, along_z([(0.95, 0.0002, 0.006, s * 0.0185, 0), (0.96, 0.0022, 0.0085, s * 0.0185, 0), (1.32, 0.0022, 0.0085, s * 0.0190, 0)], 6), tile="steel", slot="steel", steps=((1, 1), (1, 2), (2, 3))))
    return parts


def lance():
    z = [(-0.90, 0.026), (-0.60, 0.029), (-0.25, 0.031), (-0.08, 0.020), (0.07, 0.020), (0.20, 0.033), (0.8, 0.029), (1.7, 0.023), (2.55, 0.017)]
    P = along_z([(z[0][0], 0.001, 0.001)] + [(a, r, r) for a, r in fine(z, 18)], 10)
    parts = [solid("lance", P, tile="wood", slot="wood", relief=grain, density=260, steps=((1, 1), (3, 2), (19, 2)))]
    cone = [(0.10, 0.021), (0.095, 0.115), (0.105, 0.118), (0.15, 0.085), (0.21, 0.052), (0.28, 0.034)]
    parts.append(solid("vamplate", turned(cone, "z", 16), tile="steel", slot="steel", relief=beaten, density=420, steps=((1, 1), (2, 2), (5, 4))))
    parts += [socket(2.48, 2.60, 0.0185, 0.013), leaf(2.58, 2.86, 0.019, 0.008, 0.22, neck=0.011)]
    return parts


def pennon(z=2.46, fly=0.72, tall=0.32, slot="arms", split=0.24):
    """a forked flag below the shaft, streaming back"""
    R, C = 7, 15
    v = np.linspace(0, 1, R)
    u = np.linspace(0, 1, C)
    V, U = np.meshgrid(v, u, indexing="ij")
    notch = (1 - np.abs(V * 2 - 1)) * split * smoothstep(0.55, 1, U)
    Z = z - U * fly + notch
    Y = -0.012 - V * tall * (1 - 0.25 * U)
    X = np.sin(U * 7.2 + V * 0.9) * (0.008 + U * 0.055)
    P = np.stack([X, Y, Z], 2)
    flat = np.stack([U * fly - fly * 0.35, V * tall - tall / 2], 2)
    g = solid("pennon", P, tile="linen", slot=slot, density=420, steps=((1, 1), (2, 2), (3, 7)), flat=flat, out=1, crease=0.3)
    g.sway = U * 0.9
    g.field = (1, -1, 0, 0)
    return g


def pitchfork():
    parts = [haft(-0.55, 1.28, 0.0150, rows=12), socket(1.18, 1.33, 0.0175, 0.012)]
    for x in (-0.095, 0.0, 0.095):
        path = [(x * 0.25, 0, 1.31), (x * 0.8, 0.002, 1.36), (x, 0.010, 1.46), (x, 0.026, 1.60), (x * 0.95, 0.040, 1.74)]
        q = fine(path, 9)
        parts.append(solid("tine%.2f" % x, along(q, [(0.0058 * (1 - 0.75 * t), 0.0058 * (1 - 0.75 * t)) for t in np.linspace(0, 1, 9)], 6), tile="steel", slot="steel", density=300, steps=((1, 1), (2, 2), (8, 2))))
    return parts


def hayfork():
    parts = [haft(-0.55, 1.22, 0.0155, rows=12)]
    for s in (-1, 1):
        q = fine([(0, 0, 1.18), (s * 0.055, 0.006, 1.32), (s * 0.088, 0.020, 1.48), (s * 0.078, 0.048, 1.72)], 10)
        parts.append(solid("prong%d" % s, along(q, [(0.0125 * (1 - 0.6 * t), 0.0125 * (1 - 0.6 * t)) for t in np.linspace(0, 1, 10)], 6), tile="wood", slot="wood", relief=grain, density=300, steps=((1, 1), (3, 2), (9, 2))))
    return parts


def flail():
    parts = [haft(-0.25, 0.92, 0.0155, rows=10), socket(0.86, 0.95, 0.018, 0.016)]
    for k in range(4):
        z, y = 0.965 + 0.035 * k, -0.018 - 0.026 * k
        a = np.linspace(0, FULL, 9)
        turn = k % 2
        path = np.stack([np.sin(a) * 0.012 * (1 - turn), y + np.sin(a) * 0.012 * turn - np.cos(a) * 0.014, z + np.cos(a) * 0.018], 1)
        path[-1] = path[0]
        P = along(path, [(0.0032, 0.0032)] * 9, 6, up=(1, 0.2, 0.1))
        P[-1] = P[0]
        parts.append(solid("link%d" % k, P, tile="steel", slot="steel", density=300, steps=((1, 1), (2, 2), (4, 3))))
    a, b = np.array([0, -0.115, 1.11]), np.array([0, -0.36, 1.47])
    t = np.linspace(0, 1, 9)
    P = along(a + (b - a) * t[:, None], [(0.021 + 0.006 * k, 0.021 + 0.006 * k) for k in t], 9)
    P = np.concatenate([P[:1] * 0 + a, P, P[-1:] * 0 + b], 0)
    parts.append(solid("beater", P, tile="wood", slot="wood", relief=grain, density=300, steps=((1, 1), (3, 2), (10, 3))))
    return parts


def cleaver():
    s = [(0.022, 0.12, 0.62, 0.0045), (0.0, 0.12, 0.66, 0.0040), (-0.06, 0.16, 0.68, 0.0030), (-0.115, 0.20, 0.69, 0.0016), (-0.130, 0.23, 0.68, 0.0004)]
    return [haft(-0.12, 0.15, 0.0155, rows=6), cutter("cleaver", s, density=460)]


def eelspear():
    parts = [haft(-0.70, 1.30, 0.0160, rows=13), socket(1.20, 1.36, 0.0185, 0.015)]
    for x in (-0.075, 0.0, 0.075):
        tip = 1.86 if x == 0 else 1.72
        q = fine([(x * 0.2, 0, 1.33), (x, 0, 1.40), (x, 0, tip)], 10)
        parts.append(solid("tine%.2f" % x, along(q, [(0.0068 * (1 - 0.8 * t ** 2), 0.0068 * (1 - 0.8 * t ** 2)) for t in np.linspace(0, 1, 10)], 6), tile="steel", slot="steel", density=300, steps=((1, 1), (3, 2), (9, 3))))
        for s in ((-1, 1) if x == 0 else (-np.sign(x),)):
            q = fine([(x, 0, tip - 0.05), (x + s * 0.020, 0, tip - 0.075), (x + s * 0.028, 0, tip - 0.120)], 5)
            parts.append(solid("barb%.2f%d" % (x, s), along(q, [(0.0042 * (1 - 0.8 * t), 0.0042 * (1 - 0.8 * t)) for t in np.linspace(0, 1, 5)], 5, up=(0, 1, 0)), tile="steel", slot="steel", density=200, steps=((1, 1), (2, 2), (4, 5))))
    return parts


def hammer():
    parts = [haft(-0.12, 0.36, 0.0140, rows=7)]
    y = np.linspace(-0.075, 0.075, 9)
    P = np.array([np.stack([ring(10, 0.024 if abs(k) > 0.03 else 0.019, 0.026 if abs(k) > 0.03 else 0.021, 0.6)[:, 0], np.full(11, k), 0.345 + ring(10, 0.024 if abs(k) > 0.03 else 0.019, 0.026 if abs(k) > 0.03 else 0.021, 0.6)[:, 1]], 1) for k in y])
    P = np.concatenate([P[:1] * 0 + P[0].mean(0), P, P[-1:] * 0 + P[-1].mean(0)], 0)
    parts.append(solid("hammerhead", P, tile="steel", slot="steel", relief=beaten, density=460, steps=((1, 1), (2, 2), (5, 5))))
    return parts


def knife(length=0.20, wide=0.012):
    b = blade(length, wide, 0.0022, z0=0.07, name="knife", fuller=0.0, tip=0.35, taper=0.9, cols=12)
    return [haft(-0.06, 0.075, 0.0115, rows=5, name="knifehaft", cols=8), b]


def drumstick():
    parts = [haft(-0.10, 0.30, 0.0085, rows=6)]
    r = [(0.285, 0.004), (0.292, 0.020), (0.315, 0.030), (0.345, 0.030), (0.365, 0.019), (0.374, 0.002)]
    parts.append(solid("beater", turned(r, "z", 10), tile="leather", slot="linen", density=400, steps=((1, 1), (2, 2), (4, 5))))
    return parts


def thrown(u, v):
    """clay off the wheel: the potter's fingers, and a few knocks"""
    return 0.00028 * np.sin(v * FULL / 0.0085 + 2.0 * noise_at(u, v, 0.4, 3, 432)) + 0.0011 * (noise_at(u, v, 0.25, 8, 431) - 0.5) - 0.0010 * smoothstep(0.72, 0.80, noise_at(u, v, 0.30, 16, 433, 2))


def firepot():
    r = [(-0.105, 0.002), (-0.100, 0.045), (-0.075, 0.078), (-0.02, 0.096), (0.03, 0.090), (0.07, 0.062), (0.092, 0.042), (0.115, 0.044), (0.125, 0.048), (0.125, 0.030)]
    pot = solid("pot", turned(fine(r, 16), "y", 16), tile="leather", slot="straw", relief=thrown, density=420, steps=((1, 1), (2, 2), (5, 4)))
    rag = [(0.112, 0.028), (0.135, 0.030), (0.155, 0.020), (0.172, 0.013), (0.180, 0.002)]
    return [pot, solid("rag", turned(fine(rag, 8), "y", 10), tile="linen", slot="linen", crease=1.0, density=420, steps=((1, 1), (2, 2), (4, 5)))]


# ---------------------------------------------------------------- what hangs from the left forearm
def bow():
    half = 0.80
    t = np.linspace(-1, 1, 25)
    y = -GRIP - 0.030 + 0.125 * np.abs(t) ** 2.1
    path = np.stack([np.zeros(25), y, t * half], 1)
    r = [(0.0145 * (1 - 0.62 * abs(k) ** 1.3), 0.0125 * (1 - 0.60 * abs(k) ** 1.3)) for k in t]
    P = along(path, r, 8)
    stave = solid("stave", P, "held", "wood", "wood", grain, density=300, steps=((1, 1), (3, 2), (6, 2)))
    q = path[[1, -2]] + np.array([0, 0.008, 0])
    s = np.linspace(0, 1, 5)[:, None]
    string = solid("string", along(q[0] + (q[1] - q[0]) * s, [(0.0018, 0.0018)] * 5, 4), "held", "linen", "linen", density=60, steps=((1, 1), (4, 1), (4, 2)))
    g = np.stack([np.zeros(6), np.full(6, -GRIP - 0.030), np.linspace(-0.055, 0.055, 6)], 1)
    hold = solid("hold", along(g, [(0.0165, 0.0145)] * 6, 8), "held", "leather", "leather", wrap(0.007), density=700, steps=((1, 1), (5, 2), (5, 4)))
    return [stave, string, hold]


def crossbow():
    """points down the forearm; its top is +Z"""
    y = np.linspace(-0.16, -1.02, 14)
    rx = np.interp(-y, [0.16, 0.30, 0.45, 0.62, 1.02], [0.016, 0.017, 0.015, 0.023, 0.018])
    rz = np.interp(-y, [0.16, 0.30, 0.45, 0.62, 1.02], [0.036, 0.032, 0.020, 0.028, 0.024])
    zc = np.interp(-y, [0.16, 0.45, 0.62, 1.02], [0.012, 0.026, 0.030, 0.034])
    P = np.array([np.stack([ring(10, a, b, 0.45)[:, 0], np.full(11, k), z + ring(10, a, b, 0.45)[:, 1]], 1) for k, a, b, z in zip(y, rx, rz, zc)])
    P = np.concatenate([P[:1] * 0 + P[0].mean(0), P, P[-1:] * 0 + P[-1].mean(0)], 0)
    stock = solid("tiller", P, "held", "wood", "wood", grain, density=420, steps=((1, 1), (3, 2), (8, 2)))
    t = np.linspace(-1, 1, 21)
    path = np.stack([t * 0.40, -0.985 + 0.115 * np.abs(t) ** 1.9, 0.050 + 0 * t], 1)
    prod = solid("prod", along(path, [(0.0125 * (1 - 0.5 * abs(k)), 0.0085 * (1 - 0.35 * abs(k))) for k in t], 8, up=(0, 0, 1), square=0.4), "held", "steel", "steel", density=420, steps=((1, 1), (2, 2), (5, 2)))
    parts = [stock, prod]
    for s in (-1, 1):
        a, b = np.array([s * 0.385, -0.875, 0.052]), np.array([0, -0.60, 0.060])
        parts.append(solid("cord%d" % s, along(a + (b - a) * np.linspace(0, 1, 4)[:, None], [(0.0026, 0.0026)] * 4, 4, up=(0, 0, 1)), "held", "linen", "linen", density=60, steps=((1, 1), (3, 1), (3, 2))))
    a = np.linspace(0.25, FULL - 0.25, 13)
    path = np.stack([np.sin(a) * 0.062, -1.075 - 0.062 * -np.cos(a) - 0.0, np.full(13, 0.036)], 1)
    path[:, 1] = -1.065 + 0.075 * np.cos(a)
    parts.append(solid("stirrup", along(path, [(0.0055, 0.0055)] * 13, 6, up=(0, 0, 1)), "held", "steel", "steel", density=200, steps=((1, 1), (2, 2), (6, 3))))
    q = np.stack([np.zeros(6), np.linspace(-0.30, -0.62, 6), np.interp(np.linspace(0, 1, 6), [0, 1], [-0.035, -0.004])], 1)
    parts.append(solid("trigger", along(q, [(0.0045, 0.0045)] * 6, 5), "held", "steel", "steel", density=200, steps=((1, 1), (5, 1), (5, 2))))
    bolt = np.stack([np.zeros(6), np.linspace(-0.62, -1.02, 6), np.full(6, 0.066)], 1)
    parts.append(solid("bolt", along(bolt, [(0.0052, 0.0052)] * 6, 6), "held", "wood", "wood", density=200, steps=((1, 1), (5, 2), (5, 2))))
    return parts


# ---------------------------------------------------------------- shields: the front faces +Z, the middle is where the arm is
def _outline(shape):
    """rows of (y, half width) from the top"""
    if shape == "heater":
        y = np.linspace(0.31, -0.40, 23)
        t = np.clip((0.12 - y) / 0.52, 0, 1)
        w = 0.232 * np.sqrt(np.clip(1 - t ** 2.0, 0, 1))
        w = np.where(y > 0.12, 0.232, w)
        return y, np.maximum(w, 0.004), 0.052
    if shape == "kite":
        a = np.linspace(0, np.pi / 2, 8)
        top_y = 0.24 + 0.27 * np.cos(a)
        top_w = 0.285 * np.sin(a) ** 0.9
        y = np.linspace(0.24, -0.56, 18)[1:]
        t = (0.24 - y) / 0.80
        w = 0.285 * (1 - t ** 1.55) ** 0.92
        return np.concatenate([top_y, y]), np.maximum(np.concatenate([top_w, w]), 0.005), 0.075
    if shape in ("round", "buckler", "great_round"):
        r = {"round": 0.315, "buckler": 0.175, "great_round": 0.375}[shape]
        a = np.linspace(0, np.pi, 21)
        return r * np.cos(a), np.maximum(r * np.sin(a), 0.004), 0.030 if shape != "buckler" else 0.012
    if shape == "pavise":
        y = np.linspace(0.52, -0.58, 21)
        w = 0.255 + 0.012 * (y > 0) * 0
        w = np.where(y > 0.47, 0.255 - 0.045 * ((y - 0.47) / 0.05) ** 2, 0.255)
        return y, w, 0.040


def board(shape, front=("linen", "arms"), rim=("leather", "leather"), boss=False, thick=0.011):
    y, w, curve = _outline(shape)
    R = len(y)
    C = 21
    u = np.linspace(-1, 1, C)
    U = np.repeat(u[None], R, 0)
    # wood planks bend round one way only; the front of a round shield is a shallow dish
    X = U * w[:, None]
    Y = np.repeat(y[:, None], C, 1)
    wide = w.max()
    if shape in ("round", "great_round", "buckler"):
        Z = -curve * (X ** 2 + Y ** 2) / wide ** 2
    elif shape == "pavise":
        ridge = 0.055 * np.exp(-(X / 0.060) ** 4)
        Z = ridge - curve * (X / wide) ** 2
    else:
        Z = -curve * (X / wide) ** 2 - 0.020 * ((Y - 0.05) / 0.5) ** 2
    F = np.stack([X, Y, Z], 2)
    flat = np.stack([X, -Y], 2)

    def face(uu, vv):
        dent = 0.0022 * (noise_at(uu, vv, 0.9, 7, 441, 3) - 0.5)
        cut = -0.0016 * smoothstep(0.74, 0.80, noise_at(uu * 0.5 + vv * 0.3, vv * 1.6 - uu, 0.5, 11, 442, 2))
        return dent + cut
    st = ((2, 2), (4, 5), (10, 10))
    parts = [solid("front", F, "shield", front[0], front[1], face, density=640, steps=st, flat=flat, out=-1, part="shield")]
    parts[0].field = (1, -1, 0, 0)             # the coat of arms reads u across and v up
    parts[0].lift = 10                         # nothing worn shows through a shield
    back = F[:, ::-1] - np.array([0, 0, thick])

    def planks(uu, vv):
        k = uu / 0.082
        return -0.0016 * np.exp(-((k - np.round(k)) / 0.035) ** 2) + grain(uu, vv)
    fb = np.stack([-back[..., 0], -back[..., 1]], 2)
    parts.append(solid("back", back, "shield", "wood", "wood", planks, density=360, steps=((3, 2), (6, 5), (10, 10)), flat=fb, out=-1, part="shield"))
    # the edge: down one side, round the point and up the other, bound in hide or iron
    left, right = F[:, 0], F[:, -1]
    if shape in ("heater", "pavise"):
        top = F[0, ::2]
        path = np.concatenate([top[len(top) // 2:], right[1:], left[::-1], top[1:len(top) // 2 + 1]])
    else:
        path = np.concatenate([right, left[::-1][1:]])
    path = path - np.array([0, 0, thick / 2])
    keep = [0]
    for k in range(1, len(path)):
        if np.linalg.norm(path[k] - path[keep[-1]]) > 0.020:
            keep.append(k)
    path = path[keep]
    if np.linalg.norm(path[-1] - path[0]) > 1e-6:
        path = np.concatenate([path, path[:1]])
    n = len(path)
    P = np.zeros((n, 9, 3))
    d = np.roll(path[:-1], -1, 0) - np.roll(path[:-1], 1, 0)
    d = np.concatenate([d, d[:1]])
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    a = np.linspace(0, FULL, 9)
    for k in range(n):
        f = np.array([0, 0, 1.0])
        o = np.cross(d[k], f)
        o /= np.linalg.norm(o)
        f = np.cross(o, d[k])
        P[k] = path[k] + np.cos(a)[:, None] * o * 0.0075 + np.sin(a)[:, None] * f * (thick / 2 + 0.0035)
    parts.append(solid("rim", P, "shield", rim[0], rim[1], wrap(0.030, 0.0010) if rim[0] == "leather" else beaten, density=360, steps=((1, 1), (2, 2), (4, 4)), part="shield"))
    if boss:
        r = 0.082 if shape != "buckler" else 0.062
        rows = [(0.000, r + 0.020), (0.003, r + 0.020), (0.004, r), (0.022, r * 0.93), (0.042, r * 0.70), (0.056, r * 0.36), (0.060, 0.002)]
        def studs(uu, vv):
            return 0.0
        z0 = Z[R // 2, C // 2]
        parts.append(solid("boss", turned(fine(rows, 14), "z", 18, (0, 0, z0)), "shield", "steel", "steel", beaten, density=460, steps=((1, 1), (2, 2), (4, 3)), part="shield"))
        parts[-1].lift = 10
    # straps for the forearm
    for yy in ((0.06, -0.10) if shape != "buckler" else ()):
        t = np.linspace(-1, 1, 7)
        path = np.stack([t * 0.075, np.full(7, yy), -curve * 0.02 - thick - 0.050 * np.sqrt(np.clip(1 - t ** 2, 0, 1)) - 0.001], 1)
        parts.append(solid("strap%.2f" % yy, along(path, [(0.013, 0.0022)] * 7, 6, up=(0, 0, 1), square=0.5) if False else along(path, [(0.0135, 0.0022)] * 7, 6, up=(0, 0.02, 1), square=0.5), "shield", "leather", "leather", density=360, steps=((1, 1), (2, 3), (6, 3)), part="shield"))
    return parts


SHIELDS = {"heater": lambda: board("heater"), "kite": lambda: board("kite", boss=False), "round": lambda: board("round", rim=("leather", "leather"), boss=True),
           "great_round": lambda: board("great_round", boss=True), "buckler": lambda: board("buckler", front=("steel", "steel"), rim=("steel", "steel"), boss=True, thick=0.004), "pavise": lambda: board("pavise")}
WEAPONS = {"sword": sword, "sword_brass": lambda: sword(0.78, 0.024, "trim"), "riding_sword": lambda: sword(0.86, 0.025), "short_sword": lambda: sword(0.64, 0.028), "longsword": longsword, "axe": axe,
           "dane_axe": dane_axe, "great_axe": bearded, "mace": mace, "pike": pike, "halberd": halberd, "javelin": javelin, "lance": lambda: lance() + [pennon()], "pitchfork": pitchfork, "hayfork": hayfork,
           "flail": flail, "cleaver": cleaver, "spear": lambda: spear() + [pennon(1.70, 0.36, 0.20, "team", 0.10)], "eelspear": eelspear, "hammer": hammer, "knife": knife, "drumstick": drumstick, "firepot": firepot}
HELD = {"bow": bow, "crossbow": crossbow}
