"""What a horse wears: saddle, bridle, straps, cloths and armour. All of it is laid on the sculpted body, half of it made
once and used on both sides; the big cloths are let fall by Blender's cloth solver."""
import hashlib
import os

import numpy as np
from scipy import ndimage as nd

import arms
import grid
import horse as shape
import plate
import steed
import tailor
import trappings as tr
from arms import FULL
from grid import Grid, noise_at
from steed import B, ease
from trappings import follow, hang, mirrored, onto, out_of, rigid
from where import KEEP

UP, CREST = np.array([0, *shape.UPWARD]), np.array([0, *shape.CREST])
BASE = np.array([0, 1.235, 0.400])
X = np.array([1.0, 0, 0])


def vol():
    return tr.VOL


def cast(origin, way, off, far=0.75):
    """from inside the horse along each way to where the hide lies off behind for the first time"""
    way = np.asarray(way, float)
    origin = np.broadcast_to(np.asarray(origin, float), way.shape)
    r = np.linspace(0, far, 260)
    d = np.stack([vol().at(origin + way * k) for k in r]) - off
    first = np.maximum(np.argmax(d > 0, 0), 1)
    a, b = np.take_along_axis(d, first[None] - 1, 0)[0], np.take_along_axis(d, first[None], 0)[0]
    t = np.clip(-a / np.where(np.abs(b - a) < 1e-6, 1, b - a), 0, 1)
    return origin + way * (r[first - 1] + t * r[1])[:, None]


def spine(z, off):
    """the top of the back"""
    z = np.asarray(z, float)
    return cast(np.stack([0 * z, 0 * z + 1.2, z], 1), np.tile([0, 1.0, 0], (len(z), 1)), off, 0.42)


def pins(P, bone):
    return rigid(P, bone)


def steady(P, k=0.0):
    """moves with the ribs and croup, k of it as the hide beneath does"""
    W = np.zeros(P.shape[:2] + (len(steed.BONES),))
    c = ease(-0.18, -0.46, P[..., 2])
    W[..., B["croup"]], W[..., B["trunk"]] = c, 1 - c
    return W * (1 - k) + follow(P) * k if k else W


def level_out(g, way=None):
    """turns the grid's outside away from the horse"""
    p = g.P.reshape(-1, 3)
    n = vol().slope(p, 0.02).reshape(g.P.shape) if way is None else way
    if (g.N * n).sum() < 0:
        g.out, g.N = -g.out, -g.N
    return g


def thing(name, P, W, tile, slot, density=420, steps=((1, 1), (2, 2), (4, 4)), relief=None, crease=0.0, tone=0.5, sway=None, seams=False, way=None, flat=None, **k):
    g = Grid(name, P, flat=flat, W=W, tile=tile, slot=slot, density=density, steps=steps, relief=relief, crease=crease, tone=tone, sway=sway, seams=seams, **k)
    return level_out(g, way)


def ribbon(name, path, wide, off=0.005, tile="leather", slot="leather", W=None, density=420, thick=0.0035, free=None, n=None, relief=None, steps=((1, 1), (2, 2), (4, 4)), tone=0.5, taut=0):
    """a strap along a line of points lying on the hide, or hanging free and facing `free`. taut: rounds of pulling it tight"""
    path = np.asarray(path, float)
    if n:
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        t = np.linspace(0, run[-1], n)
        path = np.stack([np.interp(t, run, path[:, c]) for c in range(3)], 1)
        for _ in range(3):
            path[1:-1] = path[1:-1] * 0.5 + (path[:-2] + path[2:]) * 0.25
    if free is None:
        path = onto(path, off)
        for _ in range(taut):
            path[1:-1] = path[1:-1] * 0.4 + (path[:-2] + path[2:]) * 0.3
            path = out_of(path, off)
        N = vol().slope(path, 0.030 if taut else 0.012)
        if taut:
            for _ in range(4):
                N[1:-1] = N[1:-1] * 0.4 + (N[:-2] + N[2:]) * 0.3
            N /= np.linalg.norm(N, axis=1, keepdims=True)
    else:
        N = np.broadcast_to(np.asarray(free, float), path.shape)
    T = np.gradient(path, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    S = np.cross(T, N)
    S /= np.linalg.norm(S, axis=1, keepdims=True)
    N = np.cross(S, T)
    rows = [(-0.5, -thick), (-0.46, 0.0), (0.0, thick * 0.35), (0.46, 0.0), (0.5, -thick)]
    P = np.stack([path + S * a * wide + N * b for a, b in rows], 1)
    if free is None:
        q = P[:, 1:4].reshape(-1, 3)
        P[:, 1:4] = out_of(q, off * 0.75).reshape(-1, 3, 3)
    return thing(name, P, follow(P) if W is None else W, tile, slot, density, (steps[0], (steps[1][0], 4), (steps[2][0], 4)), relief, tone=tone, way=np.repeat(N[:, None], 5, 1))


def stitched(wide):
    return lambda u, v: 0.0007 * np.exp(-((np.abs(u) - wide * 0.40) / 0.0012) ** 2) * (np.sin(v / 0.0052 * FULL) > -0.2)


# ---------------------------------------------------------------- saddle
def saddle():
    R, C = 21, 37
    z = np.linspace(0.215, -0.315, R)
    u = np.linspace(-1, 1, C)
    out = []
    # how far the leather comes down his sides, and how high the seat stands over his back
    down = np.interp(z, [-0.315, -0.24, -0.17, -0.06, 0.08, 0.17, 0.215], [0.24, 0.27, 0.40, 0.49, 0.50, 0.40, 0.27])
    high = np.interp(z, [-0.315, -0.25, -0.12, 0.0, 0.12, 0.215], [0.115, 0.080, 0.052, 0.050, 0.066, 0.100])
    n = 60
    top = spine(z, 0.028)
    left = hang(top, np.tile(X, (R, 1)), 0.6 / n, n + 1, 0.028, 0.72)          # n x R x 3
    run = np.linspace(0, 0.6, n + 1)
    P = np.zeros((R, C, 3))
    for j in range(R):
        w = np.abs(u) * down[j]
        for c in range(3):
            P[j, :, c] = np.interp(w, run, left[:, j, c])
        P[j, :, 0] *= np.sign(u)
        lift = high[j] - 0.028
        P[j, :, 1] += lift * np.exp(-(w / 0.115) ** 2) + 0.006 * ease(0.25, 0.10, w)
    # flaps stand a little off at the bottom
    P[..., 0] += np.sign(u)[None] * 0.006 * ease(0.30, 0.45, np.abs(u)[None] * down[:, None])
    pad = lambda a, b: 0.0028 * np.cos(np.clip(a / 0.020, -99, 99) * np.pi) * ease(0.075, 0.05, np.abs(a)) + 0.0010 * (noise_at(a, b, 0.4, 7, 911) - 0.5)
    out.append(thing("seat", P, steady(P), "leather", "leather", 520, ((1, 1), (2, 2), (4, 4)), pad, 0.5, tone=0.4))
    # bows before and behind: wood under leather
    m = 23
    a = np.linspace(-1, 1, m)

    def bow(name, rim, foot, thick, slot):
        E, I = np.stack([rim(k) for k in a]), np.stack([foot(k) for k in a])
        I = out_of(I, 0.012)
        f = np.array([0, 0, 1.0])
        loop = [(0.0, 0.5), (0.5, 0.55), (0.90, 0.52), (1.0, 0.22), (1.0, -0.22), (0.90, -0.52), (0.5, -0.55), (0.0, -0.5)]
        P = np.stack([I + (E - I) * h + f * d * thick for h, d in loop], 0)
        g = thing(name, P, steady(P), "leather", slot, 420, ((1, 1), (2, 2), (3, 4)), lambda u, v: 0.0012 * (noise_at(u, v, 0.4, 6, 912) - 0.5), 0.3, tone=0.6, way=(P - P.mean(0, keepdims=True)))
        edge = np.stack([arms.ring(6, 0.0062, 0.0062)] * m)
        T = np.gradient(E, axis=0)
        T /= np.linalg.norm(T, axis=1, keepdims=True)
        S = np.cross(T, f)
        S /= np.linalg.norm(S, axis=1, keepdims=True)
        Q = E[:, None] + edge[..., :1] * S[:, None] + edge[..., 1:] * f * 1.9
        r = thing(name + "_rim", Q, steady(Q), "steel", "trim", 260, ((1, 1), (2, 2), (4, 3)), way=Q - E[:, None])
        return [g, r]

    out += bow("pommel", lambda k: np.array([0.165 * k, 1.385 + 0.285 * (1 - abs(k) ** 2.4), 0.262 - 0.060 * k * k + 0.03 * (1 - k * k)]), lambda k: np.array([0.135 * k, 1.36 + 0.13 * (1 - k * k), 0.215 - 0.035 * k * k]), 0.026, "leather")
    out += bow("cantle", lambda k: np.array([0.235 * np.sin(k * 1.45) / np.sin(1.45), 1.395 + 0.335 * (1 - abs(k) ** 3.2), -0.352 + 0.150 * k * k]), lambda k: np.array([0.175 * k, 1.36 + 0.10 * (1 - k * k), -0.300 + 0.060 * k * k]), 0.026, "leather")
    # girth
    ang = np.linspace(1.15, FULL - 1.15, 41)
    way = np.stack([np.sin(ang), np.cos(ang), 0 * ang], 1)
    mid = cast([0, 1.10, 0.125], way, 0.006)
    out.append(ribbon("girth", mid, 0.075, 0.007, W=None, taut=30, tile="linen", slot="linen", density=300, tone=0.3))
    # stirrups on their leathers
    foot = np.array([0.332, 0.804, 0.345])
    path = [(0.262, 1.22, 0.105), (0.292, 1.10, 0.215), (foot[0] - 0.002, foot[1] + 0.150, foot[2])]
    hung = ribbon("stirrup_strap", path, 0.028, free=(0.9, 0.1, -0.25), n=9, density=360, W=np.zeros((9, 5, len(steed.BONES))), relief=stitched(0.028))
    hung.W[..., B["trunk"]] = 1
    loop = np.array([(-0.060, 0.0), (-0.030, -0.002), (0.0, -0.003), (0.030, -0.002), (0.060, 0.0), (0.068, 0.022), (0.066, 0.060), (0.050, 0.105), (0.022, 0.140), (0.0, 0.150), (-0.022, 0.140), (-0.050, 0.105), (-0.066, 0.060), (-0.068, 0.022), (-0.060, 0.0)])
    c = foot + np.stack([loop[:, 0], loop[:, 1], 0 * loop[:, 0]], 1)
    T = np.gradient(c, axis=0)
    T[0] = T[-1] = c[1] - c[-2]
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    f = np.array([0, 0, 1.0])
    S = np.cross(T, f)
    broad = np.where(np.arange(len(c)) < 5, 0.019, 0.0062)
    broad[-1] = 0.019
    q = arms.ring(6, 1, 1)
    P = c[:, None] + q[None, :, :1] * S[:, None] * 0.0042 + q[None, :, 1:] * f * broad[:, None, None]
    iron = thing("stirrup", P, None, "steel", "steel", 260, ((1, 1), (2, 1), (3, 2)), way=P - c[:, None])
    iron.W = np.zeros(P.shape[:2] + (len(steed.BONES),))
    iron.W[..., B["trunk"]] = 1
    return out + [hung, iron, mirrored(hung), mirrored(iron)]


# ---------------------------------------------------------------- bridle
def on_face(points):
    return np.array([shape.head_point(s, o, x) for s, o, x in points])


def head_ring(s, o, off, m=33, lean=0.0, start=0.0, stop=FULL):
    """a strap's line round the head. lean: how much further down his face it runs under the jaw"""
    a = np.linspace(start, stop, m)
    axis = shape.head_point(1.0, 0, 0) - shape.head_point(0.0, 0, 0)
    axis /= np.linalg.norm(axis)
    brow = shape_out()
    down = -brow + axis * lean
    down /= np.linalg.norm(down)
    way = np.sin(a)[:, None] * X + np.cos(a)[:, None] * -down
    return cast(shape.head_point(s, o, 0), way, off, 0.30)


shape_out = tr.shape_out


def bridle():
    H = lambda P: rigid(P, "head")
    out = []
    band = lambda name, path, wide, n=None, off=0.0045: out.append(ribbon(name, path, wide, off, n=n, density=520, thick=0.003, relief=stitched(wide), steps=((1, 1), (2, 2), (4, 4))))
    cheek = on_face([(0.006, -0.012, 0.0), (0.008, -0.022, 0.035), (0.018, -0.050, 0.072), (0.060, -0.098, 0.092), (0.135, -0.128, 0.108), (0.235, -0.128, 0.100), (0.330, -0.105, 0.070), (0.410, -0.088, 0.052), (0.462, -0.080, 0.050)])
    band("cheek_strap", cheek, 0.021, 22)
    out.append(mirrored(out[-1]))
    band("nose_band", head_ring(0.345, -0.065, 0.0045, 29), 0.024)
    band("brow_band", on_face([(0.070, -0.100, 0.092), (0.066, -0.055, 0.086), (0.062, -0.015, 0.060), (0.060, 0.004, 0.0), (0.062, -0.015, -0.060), (0.066, -0.055, -0.086), (0.070, -0.100, -0.092)]), 0.020, 21)
    poll, throat = shape.head_point(0.012, -0.02, 0), np.array([0, 1.637, 1.003])
    d = (throat - poll) / np.linalg.norm(throat - poll)
    a = np.linspace(0, FULL, 41)
    band("throat_strap", cast((poll + throat) / 2, np.sin(a)[:, None] * X + np.cos(a)[:, None] * d, 0.0045, 0.30), 0.015)
    for g in out:
        g.W = H(g.P)
    # a long-cheeked bit, its rein ring, and the rein back over the withers
    bit = shape.head_point(0.465, -0.080, 0.062)
    end = shape.head_point(0.520, -0.205, 0.066)
    top = shape.head_point(0.440, -0.045, 0.062)
    P = arms.along([top, bit + (top - bit) * 0.3, bit, bit + (end - bit) * 0.5, end], [(0.0035, 0.0060), (0.0045, 0.0085), (0.0050, 0.0100), (0.0036, 0.0060), (0.0036, 0.0060)], 6)
    shank = thing("bit", P, H(P), "steel", "steel", 300, ((1, 1), (2, 1), (4, 2)), way=P - P.mean(1, keepdims=True))
    a = np.linspace(0, FULL, 11)
    down, brow = np.array([0, *shape.DOWN]), shape_out()
    c = end + np.cos(a)[:, None] * down * 0.014 + np.sin(a)[:, None] * brow * 0.014
    q = arms.ring(5, 0.0028, 0.0028)
    r = np.cos(a)[:, None] * down + np.sin(a)[:, None] * brow
    P = c[:, None] + q[None, :, :1] * r[:, None] + q[None, :, 1:] * X
    hoop = thing("bit_ring", P, H(P), "steel", "steel", 300, ((1, 1), (2, 1), (5, 2)), way=P - c[:, None])
    # the rein: out along the neck to the pommel, sagging a little
    n = 23
    t = np.linspace(0, 1, n)
    tail = np.array([0.030, 1.668, 0.262])
    line = end[None] * (1 - t)[:, None] + tail[None] * t[:, None]
    line[:, 1] -= 0.115 * np.sin(np.pi * t) ** 1.2 * (1 - 0.35 * t)
    line[:, 0] += 0.045 * np.sin(np.pi * t)
    line = out_of(line, 0.010)
    for _ in range(4):
        line[1:-1] = line[1:-1] * 0.5 + (line[:-2] + line[2:]) * 0.25
    W = np.zeros((n, 5, len(steed.BONES)))
    e = t[:, None]
    W[..., B["head"]] = 1 - ease(0, 1, e)
    W[..., B["trunk"]] = ease(0, 1, e)
    rein = ribbon("rein", line, 0.018, free=(1.0, 0.25, 0), W=W, density=320, thick=0.002)
    out += [shank, hoop, rein, mirrored(shank), mirrored(hoop), mirrored(rein)]
    return out


# ---------------------------------------------------------------- straps before and behind
def straps():
    half = [(0.262, 1.235, 0.120), (0.262, 1.215, 0.24), (0.245, 1.185, 0.38), (0.215, 1.150, 0.52), (0.150, 1.115, 0.64), (0.070, 1.095, 0.70), (0.0, 1.090, 0.72)]
    path = np.array(half + [(-x, y, z) for x, y, z in half[-2::-1]])
    breast = ribbon("breast_strap", path, 0.040, 0.007, n=41, taut=30, relief=lambda u, v: stitched(0.040)(u, v) + 0.0025 * np.exp(-((np.abs((v % 0.09) - 0.045)) / 0.007) ** 2 - (u / 0.007) ** 2))
    half = [(0.250, 1.300, -0.250), (0.268, 1.215, -0.40), (0.262, 1.165, -0.54), (0.228, 1.135, -0.67), (0.150, 1.120, -0.80), (0.060, 1.115, -0.86), (0.0, 1.115, -0.865)]
    path = np.array(half + [(-x, y, z) for x, y, z in half[-2::-1]])
    back = ribbon("breeching", path, 0.034, 0.007, n=41, taut=30, relief=stitched(0.034))
    path = np.stack([np.zeros(12), np.full(12, 1.5), np.linspace(-0.33, -0.735, 12)], 1)
    crup = ribbon("crupper", spine(path[:, 2], 0.005), 0.026, 0.005, relief=stitched(0.026))
    over = ribbon("hip_strap", [(0.0, 1.50, -0.50), (0.12, 1.44, -0.52), (0.215, 1.34, -0.55), (0.255, 1.22, -0.565), (0.255, 1.165, -0.57)], 0.024, 0.0055, n=11, taut=10, relief=stitched(0.024))
    a = np.linspace(0, FULL, 13)
    c = onto(np.array([[0, 1.088, 0.72]]), 0.012)[0]
    disc = [(0.0, 0.010), (0.012, 0.009), (0.024, 0.004), (0.026, -0.002)]
    N = vol().slope(c[None], 0.02)[0]
    S = np.cross([1.0, 0, 0], N)
    P = np.stack([c + np.cos(a)[:, None] * X * r + np.sin(a)[:, None] * S * r + N * h for r, h in disc])
    stud = thing("roundel", P, None, "steel", "trim", 420, ((1, 1), (1, 2), (3, 4)), way=np.broadcast_to(N, P.shape))
    stud.W = follow(P)
    return [breast, stud], [back, crup, over, mirrored(over)]


# ---------------------------------------------------------------- cloths
def body_mesh(low=0.0):
    _, v, f = steed.fine()
    lv, _, lf = steed.lighter(v, vol().slope(v, 0.006), f, 9000)
    V = np.concatenate([lv, lv * [-1, 1, 1]])
    F = np.concatenate([lf, lf[:, ::-1] + len(lv)])
    return V, F


def let_fall(name, P, pin, frames=45, **cloth):
    """Blender lets it hang. pin: how firmly each point is held"""
    key = hashlib.md5(P.astype(np.float32).tobytes() + pin.astype(np.float32).tobytes() + repr((frames, sorted(cloth.items()))).encode()).hexdigest()[:12]
    path = KEEP + "/cloth_%s_%s.npy" % (name, key)
    if os.path.exists(path):
        return np.load(path)
    import show
    show.clear()
    R, C = P.shape[:2]
    net = tailor.Net()
    net.v = P.reshape(-1, 3)
    net.grid(name, np.arange(R * C).reshape(R, C), np.zeros((R, C, 2)))
    how = dict(mass=0.5, bend=0.4, stretch=30, shear=8, friction=8, gap=0.004, body_gap=0.007, quality=7)
    how.update(cloth)
    d = tailor.drape(net, [body_mesh()], frames=frames, pin={int(i): float(w) for i, w in enumerate(pin.reshape(-1)) if w > 0.01}, **how).reshape(R, C, 3)
    np.save(path, d)
    return d


def cut(threads, run, hem, R):
    """threads (n x C x 3) cut off at a height and divided evenly. hem: height by column"""
    n, C = threads.shape[:2]
    P = np.zeros((R, C, 3))
    for c in range(C):
        y = threads[:, c, 1]
        k = np.argmax(y < hem[c]) or n - 1
        end = run[k - 1] + (y[k - 1] - hem[c]) / max(y[k - 1] - y[k], 1e-6) * (run[k] - run[k - 1])
        t = np.linspace(0, end, R)
        for a in range(3):
            P[:, c, a] = np.interp(t, run, threads[:, c, a])
    return P


def full(P, middle, grow, waves, seed, deep=0.035, start=0.35):
    """more cloth than he needs: pushed out from the middle line, more toward the hem, so it has folds to fall into"""
    R, C = P.shape[:2]
    r = np.random.default_rng(seed)
    t = np.linspace(0, 1, R)[:, None]
    s = ease(start, 1.0, t) * t
    out = P - middle
    out[..., 1] = 0
    out /= np.maximum(np.linalg.norm(out, axis=2, keepdims=True), 1e-6)
    run = np.linalg.norm(np.diff(P[-1], axis=0), axis=1)
    at = np.concatenate([[0], np.cumsum(run)])
    wave = np.sin(at / waves * FULL + 1.2 * np.sin(at / 0.37 * FULL + r.uniform(0, 6)) + r.uniform(0, 6))
    return P + out * (s * (grow + deep * wave[None]))[..., None]


def cloth_weights(P):
    """near the body it goes with the hide, below with the bones that let it swing"""
    W = follow(P)
    calm = steady(P)
    # legs push it along, but never carry it
    legs = [B[k] for k in steed.BONES if k[:3] in ("arm", "for", "sha", "toe", "thi", "gas", "can", "foo")]
    k = W[..., legs].sum(-1, keepdims=True)
    W[..., legs] *= 0.85
    W += calm * (k * 0.15)
    return W


def field_of(P, flat, mid):
    """places the arms so that they sit in the middle of his side"""
    d = np.linalg.norm(P - np.asarray(mid), axis=2)
    j, i = np.unravel_index(np.argmin(d), d.shape)
    return flat[j, i]


def saddle_cloth(wide=True):
    if wide:
        z, hem_y, R, C, off = np.linspace(0.300, -0.640, 40), 0.90, 30, 40, 0.010
    else:
        z, hem_y, R, C, off = np.linspace(0.245, -0.375, 28), 1.06, 20, 28, 0.010
    top = spine(z, off)
    n = 90
    run = np.linspace(0, 1.25, n + 1)
    th = hang(top, np.tile(X, (C, 1)), run[1], n + 1, off, 0.72)
    k = np.abs(np.linspace(-1, 1, C))
    P = cut(th, run, hem_y + 0.03 * k ** 8 + (0.05 * np.linspace(0, 1, C) if wide else 0), R)
    t = np.linspace(0, 1, R)[:, None]
    if wide:
        mid = np.array([0, 1.1, 0]) * 1.0 + np.stack([0 * z, 0 * z, z], 1)[None]
        P = full(P, mid, 0.055, 0.21, 41, 0.030, 0.45)
        pin = np.where(t < 0.22, 1.0, np.where(t < 0.42, 0.25, 0.0)) * np.ones((1, C))
        P = let_fall("wide", P, pin, 40, bend=0.6)
    P[0, :, 0] = 0
    g = thing("cloth_wide" if wide else "cloth_narrow", P, steady(P, 0.35), "wool" if not wide else "linen", "arms" if wide else "team", 420, ((1, 1), (2, 2), (4, 4)),
              None, 0.35 if wide else 0.15, sway=np.repeat(0.12 * ease(0.5, 1, t), C, 1), seams=True)
    v0 = g.flat[-1, 0, 1]
    u0, u1 = g.flat[0, 0, 0], g.flat[0, -1, 0]
    g.relief = lambda u, v: 0.0016 * np.maximum(ease(v0 - 0.040, v0 - 0.036, v), np.maximum(ease(u0 + 0.040, u0 + 0.036, u), ease(u1 - 0.040, u1 - 0.036, u)))
    c = field_of(P, g.flat, (0.30, 1.12, -0.42))
    g.field = (1, -1, -c[0], c[1])
    return both([g] + trim_of(g, 0.034))


def both(gs):
    out = list(gs)
    for g in gs:
        m = mirrored(g)
        m.field = g.field
        out.append(m)
    return out


def trim_of(g, wide):
    """a braid along the hem, sewn on"""
    v = np.linalg.norm(np.diff(g.P, axis=0), axis=2).mean(1)[::-1]
    J = np.linspace(g.R - 1 - wide / v[0], g.R - 1, 3)
    I = np.arange(g.C)
    up = lambda a: np.stack([nd.map_coordinates(a[..., c], np.meshgrid(J, I, indexing="ij"), order=1) for c in range(a.shape[2])], 2)
    N = grid.unit(up(g.N))
    P = up(g.P) + N * 0.0036
    h = Grid("braid", P, W=up(g.W), N=N, out=g.out, tile="linen", slot="trim", density=420, steps=((1, 1), (2, 2), (2, 4)), seams=False, sway=np.repeat(g.sway[-1:], 3, 0),
             relief=lambda u, v: 0.0010 * np.sin(u / 0.016 * FULL) * np.sin(v / 0.034 * np.pi), tone=0.7)
    return [h]


def trapper_back():
    """from behind the saddle over the croup to the hocks, open round the tail"""
    C, R, off = 46, 40, 0.012
    c = np.linspace(0, 1, C)
    fan = ease(0.50, 1.0, c) * np.pi / 2
    z = np.interp(c, [0, 0.64, 0.80, 1.0], [-0.200, -0.720, -0.775, -0.800])
    side = np.interp(c, [0, 0.60, 0.72, 0.85, 1.0], [0.0, 0.0, 0.040, 0.052, 0.0])
    y = np.interp(c, [0, 0.64, 0.80, 0.90, 1.0], [1.45, 1.44, 1.42, 1.36, 1.300])
    start = spine(z, off)
    late = c > 0.62
    start[late] = onto(np.stack([side, y, np.where(c > 0.78, z - 0.03, z)], 1)[late], off)
    for _ in range(3):
        start[1:-1] = start[1:-1] * 0.5 + (start[:-2] + start[2:]) * 0.25
    start[:, 0] = np.where(c < 0.6, 0, start[:, 0])
    start[-1, 0] = 0
    way = np.stack([np.cos(fan), -0.35 * np.sin(fan), -np.sin(fan)], 1)
    n = 110
    run = np.linspace(0, 1.45, n + 1)
    th = hang(start, way, run[1], n + 1, off, 0.70)
    hem = 0.56 + 0.05 * ease(0.12, 0.0, c) + 0.03 * ease(0.7, 1, c)
    P = cut(th, run, hem, R)
    P[:, -1, 0] = 0
    mid = np.array([0, 1.0, -0.42])
    P = full(P, mid, 0.115, 0.24, 51, 0.040, 0.30)
    P[:, -1, 0] = 0
    t = np.linspace(0, 1, R)[:, None]
    pin = np.where(t < 0.12, 1.0, np.where(t < 0.30, 0.35, 0.0)) * np.ones((1, C))
    whole = np.concatenate([P, (P * [-1, 1, 1])[:, -2::-1]], 1)
    pinned = np.concatenate([pin, pin[:, -2::-1]], 1)
    P = let_fall("back", whole, pinned, 45)[:, :C]
    return P, "trapper_back", (0.27, 1.10, -0.50)


def neck_ring(up, off, lean, m):
    """points round the neck from the crest to the throat, on the left. lean: how far the throat end lies further down"""
    a = np.linspace(0, np.pi, m)
    d = -CREST - UP * lean
    d /= np.linalg.norm(d)
    # the way turns from the crest side to the throat side
    way = np.where((a < np.pi / 2)[:, None], np.cos(a)[:, None] * CREST, -np.cos(a)[:, None] * d) + np.sin(a)[:, None] * X
    return cast(BASE + UP * up + CREST * np.interp(up, [0.0, 0.3, 0.7], [0.06, 0.055, 0.02]), way, off, 0.55)


def trapper_front():
    """round his neck from behind the jaw, down over shoulder and chest to the knees"""
    C, off = 46, 0.011
    ups = np.linspace(0.640, 0.085, 17)
    lean = np.interp(ups, [0.085, 0.35, 0.64], [0.10, 0.12, 0.30])
    tube = np.stack([neck_ring(u, off, k, C) for u, k in zip(ups, lean)])
    c = np.linspace(0, 1, C)
    start = tube[-1]
    k = ease(0.62, 0.0, c)[:, None]
    way = -UP[None] * (1 - k) + X[None] * k
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    n = 110
    run = np.linspace(0, 1.35, n + 1)
    th = hang(start, way, run[1], n + 1, off, 0.80)
    R = 34
    hem = 0.58 + 0.05 * ease(0.12, 0.0, c)
    low = cut(th, run, hem, R)
    low[:, -1, 0] = 0
    low[:, 0, 0] = np.where(np.arange(R) == 0, 0, low[:, 0, 0])
    low = full(low, np.array([0, 1.0, 0.40]), 0.110, 0.24, 61, 0.040, 0.30)
    P = np.concatenate([tube, low[1:]], 0)
    P[:, -1, 0] = 0
    P[:17, 0, 0] = 0
    T = len(ups)
    pin = np.zeros((len(P), C))
    pin[:T - 3], pin[T - 3:T], pin[T:T + 4] = 0.9, 0.6, 0.2
    pin[:T + 6, :6] = 1.0
    whole = np.concatenate([P, (P * [-1, 1, 1])[:, -2::-1]], 1)
    pinned = np.concatenate([pin, pin[:, -2::-1]], 1)
    P = let_fall("front", whole, pinned, 45)[:, :C]
    return P, "trapper_front", (0.25, 1.14, 0.40)


def trapper():
    out = []
    for make in (trapper_back, trapper_front):
        P, name, mid = make()
        # the middle seam lies in the middle again
        w = np.clip((np.arange(P.shape[1]) - (P.shape[1] - 5)) / 4, 0, 1)
        P[..., 0] *= 1 - w
        g = thing(name, P, cloth_weights(P), "linen", "arms", 380, ((1, 1), (2, 2), (4, 4)), None, 0.45, seams=False)
        y = P[..., 1]
        g.sway = 0.16 * ease(1.05, 0.60, y)
        c = field_of(P, g.flat, mid)
        g.field = (1, -1, -c[0], c[1])
        out += [g] + trim_of(g, 0.045)
    return both(out)


# ---------------------------------------------------------------- armour
def chanfron():
    R, C = 27, 25
    s = np.linspace(-0.012, 0.452, R)
    a = np.linspace(-1, 1, C)
    half = np.interp(s, [-0.012, 0.05, 0.12, 0.17, 0.20, 0.24, 0.30, 0.40, 0.452], [0.95, 1.12, 1.18, 0.98, 0.88, 1.05, 1.25, 1.18, 0.98])
    P = np.zeros((R, C, 3))
    brow = shape_out()
    for j in range(R):
        ang = a * half[j]
        way = np.sin(ang)[:, None] * X + np.cos(ang)[:, None] * brow
        q = cast(shape.head_point(s[j], -0.075, 0), way, 0.010 + 0.007 * np.exp(-(ang / 0.10) ** 2), 0.26)
        lip = ease(0.84, 1.0, np.abs(a))[:, None]
        P[j] = q + way * 0.006 * lip
    for _ in range(2):
        P[1:-1] = P[1:-1] * 0.6 + (P[:-2] + P[2:]) * 0.2
    face = thing("chanfron", P, rigid(P, "head"), "steel", "steel", 620, ((1, 1), (2, 2), (4, 4)), lambda u, v: 0.0016 * np.exp(-((v % 0.115 - 0.02) / 0.0025) ** 2) + plate.studs(0.05, 0.115, 0.004, 0.002)(u, v), seams=True, way=np.broadcast_to(brow, P.shape))
    c = shape.head_point(0.112, 0.012, 0)
    axis = np.array([0, *shape.DOWN])
    disc = [(0.044, -0.006), (0.043, 0.001), (0.030, 0.004), (0.014, 0.010), (0.009, 0.030), (0.005, 0.070), (0.0004, 0.115)]
    t = np.linspace(0, FULL, 15)
    Q = np.stack([c + np.cos(t)[:, None] * X * r + np.sin(t)[:, None] * axis * r + brow * h for r, h in disc])
    boss = thing("chanfron_boss", Q, rigid(Q, "head"), "steel", "trim", 420, ((1, 1), (1, 2), (3, 4)), way=np.broadcast_to(brow, Q.shape) + (Q - c) * 8)
    return [face, boss]


def crinet():
    R, C = 34, 25
    ups = np.linspace(0.665, 0.070, R)
    a = np.linspace(-1, 1, C)
    P = np.zeros((R, C, 3))
    for j, u in enumerate(ups):
        ang = a * np.interp(u, [0.07, 0.3, 0.66], [1.05, 1.35, 1.45])
        way = np.sin(ang)[:, None] * X + np.cos(ang)[:, None] * CREST
        P[j] = cast(BASE + UP * u + CREST * np.interp(u, [0.0, 0.3, 0.7], [0.06, 0.055, 0.02]), way, 0.026 + 0.010 * np.exp(-(ang / 0.10) ** 2), 0.55)
    return [thing("crinet", P, follow(P), "steel", "steel", 520, ((1, 1), (2, 2), (4, 4)), plate.lames(0.072, 0.0075), seams=True)]


def peytral():
    R, C = 19, 53
    y = np.linspace(1.330, 0.925, R)
    a = np.linspace(-1, 1, C)
    P = np.zeros((R, C, 3))
    for j in range(R):
        t = j / (R - 1)
        ang = a * np.interp(t, [0, 0.4, 1], [1.62, 1.72, 1.55])
        way = np.stack([np.sin(ang), 0 * ang - 0.10, np.cos(ang)], 1)
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        q = cast([0, y[j], 0.30], way, 0.030, 0.62)
        q += way * (0.055 * ease(0.62, 1.0, t) * np.ones(C))[:, None]
        q[:, 1] -= 0.05 * np.cos(ang) * (1 - t) * 0.5
        P[j] = q
    # it is one stiff plate: smooth where the legs and the neck made it wander
    for _ in range(10):
        Q = np.pad(P, ((1, 1), (1, 1), (0, 0)), mode="edge")
        P[1:-1, 1:-1] = (P * 0.4 + (Q[:-2, 1:-1] + Q[2:, 1:-1] + Q[1:-1, :-2] + Q[1:-1, 2:]) * 0.15)[1:-1, 1:-1]
    W = np.zeros((R, C, len(steed.BONES)))
    W[..., B["trunk"]] = 1
    g = thing("peytral", P, W, "steel", "steel", 420, ((1, 1), (2, 2), (4, 4)), None, seams=True)
    v1 = g.flat[-1, 0, 1]
    g.relief = lambda u, v: 0.0030 * np.exp(-((np.abs(np.abs(u) - 0.33)) / 0.003) ** 2) + plate.rolled(0.0, 0.006, 0.003, 1)(u, v) + plate.studs(0.075, v1 - 0.03, 0.0045, 0.0024)(u, v) + 0.0035 * np.exp(-((np.abs(u) - 0.17) / 0.055) ** 2 - ((v - 0.18) / 0.055) ** 2)
    rim = trim_of(g, 0.030)
    rim[0].tile = "steel"
    rim[0].relief = None
    return [g] + rim
