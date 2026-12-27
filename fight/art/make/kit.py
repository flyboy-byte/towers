"""What the odd trades carry: the drummer's drum, the surgeon's bag, the carpenter's boards, spare javelins, a plume."""
import numpy as np

import arms
import limbs
import rig
from arms import along, along_z, fine, grain, ring, turned, wrap
from forge import smoothstep
from grid import Grid, noise_at
from plate import HIP, baldric, laid, pouch, rigid, tufts
from wear import stiff

BACK = (("chest", 1.0),)


def drum():
    a, b = np.array([0.055, 0.68, 0.345]), np.array([0.095, 1.00, 0.300])
    L = np.linalg.norm(b - a)
    up = (0, 0.0, 1)

    def ropes(u, v):
        k = u / 0.112
        z = np.abs((k % 1) * 2 - 1)
        return 0.0045 * np.exp(-((v / L - (0.10 + 0.80 * z)) / 0.022) ** 2)
    rows = [(0.0, 0.198), (0.004, 0.203)] + [(L * t, 0.203) for t in np.linspace(0.06, 0.94, 12)] + [(L - 0.004, 0.203), (L, 0.198)]
    shell = rigid("drum", laid(turned(rows, "z", 32), a, b, up), None, HIP, tile="wood", slot="team", relief=ropes, density=330, steps=((1, 1), (3, 2), (15, 4)))
    parts = [shell]
    for k, z in enumerate((0.0, L)):
        s = -1 if k == 0 else 1
        hoop = [(z - 0.020, 0.205), (z - 0.020, 0.214), (z + 0.018, 0.214), (z + 0.018, 0.205)]
        parts.append(rigid("hoop%d" % k, laid(turned(hoop, "z", 32), a, b, up), None, HIP, tile="wood", slot="wood", relief=grain, density=300, steps=((1, 1), (1, 2), (3, 4))))
        head = [(z + s * 0.012, r) for r in (0.206, 0.15, 0.09, 0.04, 0.001)]
        g = rigid("skin%d" % k, laid(turned(head, "z", 32), a, b, up), None, HIP, tile="leather", slot="linen", density=220, steps=((1, 1), (2, 2), (4, 4)))
        d = (b - a) / L * s
        if (g.N * d).sum() < 0:
            g.out = -g.out
            g.N = g.normals(g.P)
        parts.append(g)
    return parts


def satchel():
    bag = pouch((-0.235, 0.86, 0.02), (0.110, 0.095, 0.045), -1.45, "satchel")
    return [bag, baldric("tunic", side=1, name="satchel_strap", wide=0.028)]


def box(at, size, spin, name, joints=BACK, tile="wood", slot="wood", relief=grain, density=260):
    """a plank: size (across, along, thick), spin about the line of sight from behind"""
    y = np.linspace(-0.5, 0.5, 6) * size[1]
    P = np.array([np.stack([ring(8, size[0] / 2, size[2] / 2, 0.9)[:, 0], np.full(9, k), ring(8, size[0] / 2, size[2] / 2, 0.9)[:, 1]], 1) for k in y])
    P = np.concatenate([P[:1] * [0, 1, 0], P, P[-1:] * [0, 1, 0]], 0)
    c, s = np.cos(spin), np.sin(spin)
    P = np.stack([P[..., 0] * c - P[..., 1] * s, P[..., 0] * s + P[..., 1] * c, P[..., 2]], 2)
    return rigid(name, P, at, joints, tile=tile, slot=slot, relief=relief, density=density, steps=((1, 1), (3, 2), (7, 2)))


def boards():
    out = [box((0.02 * k - 0.02, 1.24 + 0.03 * k, -0.232 - 0.026 * k), (0.155, 1.25 - 0.12 * k, 0.021), 0.42 + 0.05 * k, "board%d" % k) for k in range(3)]
    return out + [baldric("tunic", side=-1, name="board_rope", slot="linen", wide=0.016, off=0.010)]


def saw():
    y = np.linspace(0, 1, 9)
    P = np.array([np.stack([np.full(9, 0), 0.92 - 0.46 * k + ring(8, 0.002, 0.002)[:, 0], np.linspace(-1, 1, 9) * (0.055 - 0.022 * k)], 1) for k in y])
    P[..., 0] = ring(8, 0.0022, 1)[:, 0][None]
    P[..., 2] = np.array([(0.055 - 0.022 * k) * ring(8, 1, 1)[:, 1] for k in y])
    P[..., 1] = (0.94 - 0.46 * y)[:, None]
    bladeg = rigid("saw", P, (-0.232, 0, 0.03), HIP, tile="steel", slot="steel", relief=arms.nicked, density=420, steps=((1, 1), (3, 2), (8, 4)))
    h = rigid("sawgrip", along(np.array([[0, 0.93, 0.02], [0, 0.975, 0.005], [0, 1.02, -0.02]]), [(0.018, 0.012), (0.014, 0.012), (0.018, 0.012)], 8), (-0.232, 0, 0.03), HIP, tile="wood", slot="wood", density=300, steps=((1, 1), (1, 2), (2, 4)))
    return [bladeg, h]


def pots():
    out = []
    for k, (x, z) in enumerate(((-0.215, 0.095), (-0.255, -0.045), (0.225, 0.085))):
        r = [(-0.085, 0.002), (-0.080, 0.036), (-0.055, 0.058), (-0.01, 0.066), (0.03, 0.056), (0.055, 0.034), (0.072, 0.030), (0.080, 0.034)]
        out.append(rigid("pot%d" % k, turned(fine(r, 13), "y", 14), (x, 0.875 - 0.02 * k, z), HIP, tile="leather", slot="straw", relief=arms.thrown, density=360, steps=((1, 1), (3, 2), (6, 4))))
        out.append(rigid("stopper%d" % k, turned([(0.070, 0.028), (0.085, 0.032), (0.100, 0.022), (0.106, 0.002)], "y", 10), (x, 0.875 - 0.02 * k, z), HIP, tile="linen", slot="linen", crease=1.0, density=360, steps=((1, 1), (2, 2), (3, 5))))
    return out


def back_pavise():
    out = []
    for g in arms.board("pavise"):
        if g.name.startswith("strap"):
            continue
        g.P = g.P * [-1, 1, -1] + np.array([0.0, 1.10, -0.265])
        W = np.zeros(g.P.shape[:2] + (len(rig.BONES),))
        W[..., rig.B["chest"]] = 1
        g.W, g.part, g.name = W, "gear", "back_" + g.name
        g.N = g.normals(g.P)
        if g.name == "back_front" and g.N[g.R // 2, g.C // 2, 2] > 0 or g.name == "back_back" and g.N[g.R // 2, g.C // 2, 2] < 0:
            g.out = -g.out
            g.N = g.normals(g.P)
        out.append(g)
    return out


def bolts():
    foot, mouth = np.array([-0.235, 0.66, -0.050]), np.array([-0.215, 0.98, 0.020])
    L = np.linalg.norm(mouth - foot)
    rows = [(0, 0.001, 0.001)] + [(k * L, 0.052 - 0.016 * k, 0.030 - 0.006 * k) for k in np.linspace(0, 1, 9)] + [(L - 0.002, 0.030, 0.018), (L - 0.05, 0.028, 0.016)]
    bag = rigid("boltcase", laid(along_z(rows, 14, 0.2), foot, mouth, (0, 0, 1)), None, HIP, tile="leather", slot="leather", relief=wrap(0.11, 0.002), density=420, steps=((1, 1), (3, 2), (11, 4)))
    out = [bag]
    d = (mouth - foot) / L
    rng = np.random.default_rng(5)
    for k in range(6):
        o = np.array([rng.uniform(-0.012, 0.012), 0, rng.uniform(-0.022, 0.022)])
        P = along_z([(0, 0.0050, 0.0050), (0.10, 0.0050, 0.0050), (0.10, 0.0005, 0.0005)], 6)
        out.append(rigid("bolt%d" % k, laid(P, mouth + o - d * 0.05, mouth + o + d * (0.05 + 0.01 * k % 0.03), (0, 0, 1)), None, HIP, tile="wood", slot="wood", density=160, steps=((1, 1), (2, 2), (2, 3))))
    return out


def javelins():
    """three spare ones slung across the back"""
    out = []
    for k in range(3):
        a = np.array([0.16 + 0.018 * k, 0.70 - 0.02 * k, -0.205 - 0.010 * k])
        b = np.array([-0.20 + 0.022 * k, 1.83 + 0.02 * k, -0.200 - 0.008 * k])
        for g in arms.javelin():
            if g.name == "grip":
                continue
            P = laid(g.P * 1.0 + np.array([0, 0, 0.62]), a, b, (1, 0, 0))
            q = rigid("%s_s%d" % (g.name, k), P, None, BACK, tile=g.tile, slot=g.slot, density=200, steps=g.steps)
            out.append(q)
    return out + [baldric("tunic", side=-1, name="javelin_strap", wide=0.026)]


def plume(slot="team"):
    """a crest of horsehair falling back from the crown"""
    n = 17
    t = np.linspace(0, 1, n)
    c = np.stack([0 * t, 1.800 + 0.075 * np.sin(np.pi * np.minimum(t * 1.15, 1) * 0.72) - 0.17 * t ** 2.2, 0.052 + 0.055 * (1 - t) - 0.200 * t], 1)
    r = [(0.012 + 0.022 * np.sin(np.pi * min(k * 1.05, 1)) ** 0.7 * (1 - 0.35 * k), 0.012 + 0.036 * np.sin(np.pi * min(k * 0.95 + 0.05, 1)) ** 0.7) for k in t]
    r[-1] = (0.002, 0.004)
    P = along(c, r, 14, up=(0, 1, 0.2))
    P = np.concatenate([P[:1] * 0 + c[0], P], 0)
    g = Grid("plume", P, out=limbs.outward(P), W=stiff(P, "head"), relief=lambda u, v: 0.0050 * (noise_at(u * 5, v * 0.5, 0.4, 24, 741, 3) - 0.5), tile="hair", slot=slot, part="helmet", density=420, steps=((1, 1), (3, 2), (8, 4)), seams=False)
    g.flat = g.flat[..., ::1]
    g.sway = np.repeat(np.linspace(0, 1, n + 1)[:, None] ** 1.5, 15, 1) * 0.35
    return [g]


def bear(slot="hood"):
    """a bear's mask and pelt worn over the head"""
    from wear import hood
    h = hood("hood", tile="fur", slot=slot, relief=tufts(3, 0.012, 0.05))
    h.name, h.crease = "pelt", 0.0
    h.P = h.P + h.N * 0.012
    h.N = h.normals(h.P)
    out = [h]
    # the snout over the brow, and two ears
    t = np.linspace(0, 1, 9)
    c = np.stack([0 * t, 1.768 - 0.034 * t ** 1.5, 0.070 + 0.150 * t], 1)
    r = [(0.068 - 0.034 * k ** 0.8, 0.036 - 0.013 * k) for k in t]
    P = along(c, r, 14, up=(0, 1, 0.1))
    P = np.concatenate([P, P[-1:] * 0.5 + c[-1] * 0.5 + [0, 0, 0.014], P[-1:] * 0 + c[-1] + [0, 0, 0.017]], 0)
    out.append(Grid("snout", P, out=limbs.outward(P), W=stiff(P, "head"), relief=tufts(4, 0.005, 0.03), tile="fur", slot=slot, part="hood", density=420, steps=((1, 1), (2, 2), (5, 4)), seams=False))
    nose = turned([(-0.013, 0.002), (-0.008, 0.013), (0.002, 0.016), (0.010, 0.010), (0.013, 0.001)], "z", 10, (0, 1.738, 0.232))
    out.append(Grid("nose", nose, out=limbs.outward(nose), W=stiff(nose, "head"), tile="leather", slot="shoe", part="hood", density=300, steps=((1, 1), (2, 2), (4, 5)), seams=False))
    # laid back where the pelt goes over the crown
    mid = np.array([0, 1.68, 0.02])
    skin = h.P.reshape(-1, 3)
    ways = (skin - mid) / np.linalg.norm(skin - mid, axis=1, keepdims=True)
    for s in (-1, 1):
        d = np.array([s * 0.62, 0.76, -0.10])
        d /= np.linalg.norm(d)
        root = skin[np.argmax(ways @ d)] - d * 0.016
        lean = d + np.array([s * 0.10, 0.10, -0.45])
        lean /= np.linalg.norm(lean)
        wide = np.cross(lean, [0, 0, 1.0])
        wide /= np.linalg.norm(wide)
        e = turned([(0.0, 0.030), (0.016, 0.031), (0.032, 0.025), (0.043, 0.012), (0.047, 0.001)], "y", 12) * [1, 1, 0.42]
        e = root + e[..., :1] * wide + e[..., 1:2] * lean + e[..., 2:] * np.cross(wide, lean)
        out.append(Grid("ear%d" % s, e, out=limbs.outward(e), W=stiff(e, "head"), relief=tufts(5, 0.004, 0.02), tile="fur", slot=slot, part="hood", density=360, steps=((1, 1), (2, 2), (4, 4)), seams=False))
    return out


def sash(over="tunic", slot="team"):
    g = baldric(over, side=1, name="sash", slot=slot, wide=0.085, off=0.006)
    g.tile, g.crease, g.density = "linen", 1.0, 420
    return [g]


def armband(slot="team"):
    from plate import sleeve_of
    knot = sleeve_of(1, 0.24, 0.34, 0.034, rows=6, name="armband", tile="linen", slot=slot, joints=["upperarm_l"], relief=None)
    knot.crease = 0.8
    return [knot]


def bandage():
    """the medics' linen, round an arm and a wrist: on everybody, and hidden until they have wound it"""
    from plate import sleeve_of
    from wear import wraps
    out = []
    for side, a, b, pad in ((1, 0.36, 0.52, 0.022), (-1, 0.70, 0.84, 0.014)):
        s = "l" if side > 0 else "r"
        g = sleeve_of(side, a, b, pad, rows=9, name="bandage", tile="linen", slot="linen", relief=wraps(0.034, 0.36, 0.0030), joints=["upperarm_" + s, "forearm_" + s], density=520, steps=((1, 1), (2, 3), (4, 6)))
        g.crease, g.part = 0.7, 12
        out.append(g)
    return out


def banner():
    """the company's flag on a tall pole, stepped in a socket on his back"""
    x, z = 0.0, -0.185
    pole = rigid("pole", turned([(0.80, 0.001)] + [(y, 0.0175 - 0.004 * k) for k, y in zip(np.linspace(0, 1, 16), np.linspace(0.80, 3.80, 16))] + [(3.80, 0.001)], "y", 10, (x, 0, z)), None, BACK,
                 tile="wood", slot="wood", relief=grain, density=130, steps=((1, 1), (3, 2), (17, 3)))
    socket = rigid("socket", turned([(0.98, 0.022), (0.98, 0.027), (1.34, 0.027), (1.34, 0.022)], "y", 12, (x, 0, z)), None, BACK, tile="leather", slot="leather", relief=wrap(0.09, 0.0016), density=300, steps=((1, 1), (1, 2), (3, 4)))
    tip = rigid("finial", turned([(3.76, 0.018), (3.80, 0.022), (3.83, 0.014), (3.88, 0.030), (3.95, 0.022), (4.08, 0.001)], "y", 8, (x, 0, z)) , None, BACK, tile="steel", slot="trim", density=300, steps=((1, 1), (1, 2), (2, 2)))
    R, C = 13, 25
    V, U = np.meshgrid(np.linspace(0, 1, R), np.linspace(0, 1, C), indexing="ij")
    fly, tall = 1.24, 0.86
    notch = (1 - np.abs(V * 2 - 1)) * 0.27 * smoothstep(0.72, 1, U)
    Z = z - 0.016 - U * fly + notch
    X = x + np.sin(U * 6.6 + V * 0.8) * (0.02 + 0.10 * U)
    Y = 3.70 - V * tall * (1 - 0.06 * U) - 0.09 * U ** 2
    flag = Grid("flag", np.stack([X, Y, Z], 2), np.stack([U * fly - fly * 0.42, V * tall - tall / 2], 2), out=1, W=None, tile="linen", slot="arms", part="gear", density=330,
                steps=((1, 1), (2, 3), (4, 6)), crease=0.6, seams=False, relief=lambda u, v: 0.0016 * np.exp(-((np.abs(v) - tall / 2 + 0.012) / 0.006) ** 2), tone=1.0)
    W = np.zeros((R, C, len(rig.BONES)))
    W[..., rig.B["chest"]] = 1
    flag.W = W
    flag.sway = U ** 1.3
    flag.field = (1, -1, 0, 0)
    straps = [baldric("tunic", side=s, name="banner_strap%d" % s, wide=0.026) for s in (1, -1)]
    return [pole, socket, tip, flag] + straps
