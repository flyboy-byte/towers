"""Writes the pieces, pages and surfaces in a shape the game can read in one gulp."""
import ctypes
import struct
import zlib

import numpy as np
from PIL import Image

import grid

TILES = ["skin", "linen", "wool", "mail", "steel", "leather", "wood", "fur", "hair", "straw", "hide"]
SLOTS = ["skin", "hair", "coat", "team", "hose", "leather", "linen", "trim", "steel", "hood", "shoe", "wood", "arms", "blade", "straw"]
PARTS = ["body", "helmet", "hood", "hair", "shield", "arm", "visor", "gear"]


# ---------------------------------------------------------------- Godot's own way of writing values
def _s(x):
    b = x.encode()
    return struct.pack("<I", len(b)) + b + b"\0" * (-len(b) % 4)


def var(x):
    if x is None:
        return struct.pack("<I", 0)
    if isinstance(x, bool):
        return struct.pack("<II", 1, int(x))
    if isinstance(x, (int, np.integer)):
        return struct.pack("<Iq", 2 | 1 << 16, int(x))
    if isinstance(x, (float, np.floating)):
        return struct.pack("<Id", 3 | 1 << 16, float(x))
    if isinstance(x, str):
        return struct.pack("<I", 4) + _s(x)
    if isinstance(x, dict):
        return struct.pack("<II", 27, len(x)) + b"".join(var(k) + var(v) for k, v in x.items())
    if isinstance(x, (list, tuple)):
        return struct.pack("<II", 28, len(x)) + b"".join(var(v) for v in x)
    if isinstance(x, np.ndarray):
        if x.dtype == np.uint8:
            b = x.tobytes()
            return struct.pack("<II", 29, len(b)) + b + b"\0" * (-len(b) % 4)
        if x.dtype == np.int32:
            return struct.pack("<II", 30, x.size) + x.tobytes()
        if x.ndim == 1:
            return struct.pack("<II", 32, x.size) + x.astype("<f4").tobytes()
        kind = {2: 35, 3: 36, 4: 38}[x.shape[1]]
        return struct.pack("<II", kind, len(x)) + x.astype("<f4").tobytes()
    raise TypeError(type(x))


def save(path, x):
    raw = var(x)
    with open(path, "wb") as f:
        f.write(struct.pack("<I", len(raw)) + zlib.compress(raw, 9))
    return len(raw)


def neat(a, step):
    """round so the file packs small"""
    return (np.round(np.asarray(a) / step) * step).astype(np.float32)


# ---------------------------------------------------------------- weights of mesh
def _fast():
    from meshoptimizer.simplifier import lib
    f = lib.meshopt_simplifyWithAttributes
    p, z = ctypes.c_void_p, ctypes.c_size_t
    f.argtypes = [p, p, z, p, z, z, p, z, p, z, p, z, ctypes.c_float, ctypes.c_uint, p]
    f.restype = z
    return f


_simplify = _fast()


def simpler(v, n, uv, w, tri, target, error=0.05):
    """fewer triangles on the same points"""
    if len(tri) <= target:
        return tri
    idx = np.ascontiguousarray(tri, np.uint32).reshape(-1)
    pos = np.ascontiguousarray(v, np.float32)
    attr = np.ascontiguousarray(np.concatenate([n, uv * 2.0], 1), np.float32)
    k = np.array([0.35, 0.35, 0.35, 0.02, 0.02], np.float32)
    out = np.zeros_like(idx)
    lock = np.zeros(len(pos), np.uint8)
    got = _simplify(out.ctypes.data, idx.ctypes.data, len(idx), pos.ctypes.data, len(pos), 12, attr.ctypes.data, 20, k.ctypes.data, 5, lock.ctypes.data,
                    int(target) * 3, error, 0, None)
    return out[:got].reshape(-1, 3).astype(np.int32)


def joined(meshes):
    keys = ("v", "n", "t", "uv", "uv2", "w", "sway")
    out = {k: np.concatenate([m[k] for m in meshes]) for k in keys}
    tri, first = [], 0
    custom, tone, lift = [], [], []
    for m in meshes:
        tri.append(m["tri"] + first)
        c = len(m["v"])
        first += c
        custom.append(np.tile(np.array([TILES.index(m["tile"]), m["layer"], SLOTS.index(m["slot"]), 0], np.uint8), (c, 1)))
        custom[-1][:, 3] = PARTS.index(m["part"]) if isinstance(m["part"], str) else m["part"]
        tone.append(np.full(c, m["tone"]))
        lift.append(np.full(c, -1.0 if m.get("lift") is None else m["lift"]))
    out["tri"] = np.concatenate(tri)
    out["custom"] = np.concatenate(custom)
    out["tone"] = np.concatenate(tone)
    out["lift"] = np.concatenate(lift)
    return out


def four(w):
    """the four strongest joints of every point"""
    i = np.argsort(-w, 1)[:, :4]
    x = np.take_along_axis(w, i, 1)
    x[x < 0.02] = 0
    x = x / x.sum(1, keepdims=True)
    i[x == 0] = 0
    return i.astype(np.int32), x


# what goes over what: the later, the further out
LAYERS = [("head_", 0), ("torso", 0), ("shins", 0), ("hands", 1), ("hose", 1), ("mail_legs", 1), ("wraps", 3), ("shoes", 2), ("boots", 3), ("greaves", 3), ("plate_legs", 3), ("under_", 3), ("gambeson", 3),
          ("mailshirt", 3), ("tunic", 3), ("hauberk", 3), ("kilt", 3), ("cuirass", 4), ("brigandine", 4), ("jack", 4), ("surcoat", 4), ("tabard", 4), ("apron", 5), ("arm_plates", 5), ("vambraces", 5), ("bracer", 5), ("belt", 6),
          ("rope_belt", 6), ("pauldrons", 6), ("armband", 6), ("bandage", 8), ("gloves", 6), ("gauntlets", 6), ("hair_", 6), ("coif", 7), ("hood", 7), ("fur", 9), ("bear", 9), ("sash", 8), ("beard_", 8), ("moustache", 8),
          ("linencap", 8), ("feltcap", 8), ("headband", 8), ("straw", 8), ("kettle", 9), ("nasal", 9), ("sallet", 9), ("bascinet", 9), ("greathelm", 9), ("cloak", 9.5), ("plume", 10),
          ("mane", 2), ("horsecloth", 4), ("saddle", 6), ("bridle", 2), ("caparison", 5), ("barding", 6), ("baldric", 10), ("quiver", 10), ("satchel", 10), ("boards", 10), ("javelins", 10), ("banner", 10), ("rope_coil", 10)]


def layer_of(name):
    for k, n in LAYERS:
        if name == k or (k[-1] == "_" or k == "belt") and name.startswith(k) or name.startswith(k + "_"):
            return n
    return 0


def arrays(m, ids=None, layer=0):
    s = slice(None) if ids is None else ids
    b, x = four(m["w"][s])
    v = m["v"][s]
    color = np.stack([np.clip(v[:, 1] / 2.2, 0, 1), m["tone"][s], np.clip(m["sway"][s], 0, 1), np.where(m["lift"][s] >= 0, m["lift"][s], layer) / 10], 1)
    return {"v": neat(v, 1 / 8192), "n": neat(m["n"][s], 1 / 512), "t": neat(m["t"][s], 1 / 256).reshape(-1), "uv": neat(m["uv"][s], 1 / 16384), "uv2": neat(m["uv2"][s], 1 / 4096),
            "c0": m["custom"][s].reshape(-1).astype(np.uint8), "col": (color * 255 + 0.5).astype(np.uint8).reshape(-1), "b": b.reshape(-1), "w": neat(x, 1 / 255).reshape(-1)}


def piece(name, parts, budget, loose=()):
    """parts: Grids and Flesh worn as one thing. budget: triangles near, middle, far. The points a lighter weight needs
    come first, so the game takes a weight by cutting the arrays short"""
    ms = [grid.mesh(p, 0) if isinstance(p, grid.Grid) else p.mesh() for p in parts]
    m = joined(ms)
    near = simpler(m["v"], m["n"], m["uv"], m["w"], m["tri"], budget[0], 0.004)
    mid = simpler(m["v"], m["n"], m["uv"], m["w"], near, budget[1], 0.05)
    far = simpler(m["v"], m["n"], m["uv"], m["w"], mid, budget[2], 0.2)
    rank = np.full(len(m["v"]), 3)
    for k, t in ((2, near), (1, mid), (0, far)):
        rank[t.reshape(-1)] = k
    order = np.argsort(rank, kind="stable")[:(rank < 3).sum()]
    place = np.zeros(len(rank), np.int32)
    place[order] = np.arange(len(order))
    count = [int((rank == 0).sum()), int((rank <= 1).sum()), len(order)]
    out = arrays(m, order, layer_of(name))
    for k, t in (("i0", near), ("i1", mid), ("i2", far)):
        out[k] = turned(place[t]).astype(np.int32).reshape(-1)
    out["points"] = np.array(count, np.int32)
    far_b, far_w = four(m["w"][order[:count[0]]])
    out["b8"], out["w8"] = far_b.astype(np.uint8).reshape(-1), np.round(far_w * 255).astype(np.uint8).reshape(-1)
    v = m["v"][order]
    out["box"] = np.concatenate([v.min(0), v.max(0)]).astype(np.float32)
    if loose:
        k = joined(loose)
        more = arrays(k, None, layer_of(name))
        for a in ("v", "n", "t", "uv", "uv2", "c0", "col", "b", "w"):
            out["w" + a] = more[a]
        out["wi"] = turned(k["tri"]).astype(np.int32).reshape(-1)
    print("%-16s triangles %5d %5d %4d, points %5d %5d %4d" % (name, len(near), len(mid), len(far), count[2], count[1], count[0]), flush=True)
    return out


def turned(tri):
    """Godot winds its triangles clockwise"""
    return tri[:, ::-1]


def picture(rgb, path, quality=90):
    Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, quality=quality, subsampling=0)
