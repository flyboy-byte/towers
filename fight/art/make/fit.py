"""Clothes are cut one at a time, each over the plainest thing it can go over. Here every outfit the game can make is put
on, from the skin out, and whatever sinks into the layer below is pushed clear of it. The game gets the moved points."""
import numpy as np
from scipy.spatial import cKDTree
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import pack
import rig

ARMS = [[rig.B[k + s] for k in ("upperarm", "forearm", "hand")] for s in ("_l", "_r")]
STIFF = ("scabbard", "dagger", "pouch", "pouch_r", "bolts", "saw", "pots")          # hang as they are: moved whole
APART = ("w_", "h_", "s_", "head_", "hands", "torso", "shins", "back_pavise", "drum")
MADE = ("belt", "under_", "rope_belt")         # cut over the very thing they lie on; only an apron comes between
STRAPS = ("sash", "baldric", "satchel", "boards", "javelins", "quiver", "banner", "rope_coil")       # keep their width: a strap moves as a whole across
CLEAR = 0.0035
LOOSE = {"cloak": 0.012}                    # swings by itself, so it hangs further off
COATS = ("surcoat", "tabard", "tunic", "gambeson", "mailshirt", "under_", "cuirass", "brigandine", "jack")          # what gives way under
COVER = ("coif", "hood", "fur", "bear", "bascinet", "bascinet_visor", "cuirass", "brigandine", "jack", "apron", "apron_linen")      # these
TUCK = 0.011


def side_of(d):
    """how much of each point belongs to the left and the right arm"""
    b, w = d["b"].reshape(-1, 4), d["w"].reshape(-1, 4)
    return np.stack([(w * np.isin(b, a)).sum(1) for a in ARMS], 1)


def trees(v, tri, arm):
    """the surface seen by the trunk, the left arm and the right arm"""
    a = arm[tri].mean(1)
    out = []
    for keep in (a.max(1) < 0.8, a[:, 0] > 0.15, a[:, 1] > 0.15):
        f = tri[keep]
        out.append((BVHTree.FromPolygons([Vector(p) for p in v], f.tolist()), keep.nonzero()[0]) if len(f) else (None, None))
    return out


def smooth(x, links, n, times):
    i, j = links
    for _ in range(times):
        s, c = np.zeros_like(x), np.zeros(n)
        np.add.at(s, i, x[j])
        np.add.at(c, i, 1)
        x = 0.5 * x + 0.5 * s / np.maximum(c, 1)[:, None]
    return x


def welded(v):
    _, k = np.unique(np.round(v * 4096).astype(np.int64), axis=0, return_inverse=True)
    return k.reshape(-1)


def lifted(d, below, strap=False, clear=CLEAR):
    """how far each point of a piece has to move to lie clear of the layers below it"""
    v, tri = d["v"].astype(float), d["i0"].reshape(-1, 3)[:, ::-1]
    one = welded(v)
    m = one.max() + 1
    first = np.zeros(m, int)
    first[one[::-1]] = np.arange(len(v))[::-1]
    P = v[first]
    f = one[tri]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e = np.unique(np.concatenate([e, e[:, ::-1]]), axis=0)
    arm = side_of(d)[first]
    group = np.where(arm.max(1) > 0.5, 1 + arm.argmax(1), 0)
    D = np.zeros((m, 3))
    near = cKDTree(P).query_ball_point(P, 0.055) if strap else None
    for turn in range(3):
        push, way = np.zeros(m), np.zeros((m, 3))
        for b in below:
            for i in range(m):
                t = b["trees"][group[i]][0]
                if t is None:
                    continue
                p = P[i] + D[i]
                q, n, _, _ = t.find_nearest(Vector(p), 0.07)
                if q is None:
                    continue
                off = p - np.array(q)
                n = np.array(n)
                s = off @ n
                if s > clear:
                    continue
                aside = np.linalg.norm(off - n * s)
                want = (clear - s) * np.clip(1.4 - aside / 0.022, 0, 1)
                if want > push[i]:
                    push[i], way[i] = want, n
        # points below that come up through the middle of a wide triangle
        mine = BVHTree.FromPolygons([Vector(p) for p in P + D], f.tolist())
        for b in below:
            for u, g in zip(b["v"][::2], b["group"][::2]):
                q, n, k, _ = mine.find_nearest(Vector(u), 0.03)
                if q is None:
                    continue
                n = np.array(n)
                off = u - np.array(q)
                s = off @ n
                if s < -0.001 or np.linalg.norm(off - n * s) > 0.003:
                    continue
                for c in f[k]:
                    if group[c] == g and s + 0.002 > push[c]:
                        push[c], way[c] = s + 0.002, n
        if push.max() < 0.0012:
            break
        step = way * push[:, None]
        if strap:
            most = np.array([k[int(np.argmax(push[k]))] for k in near])
            step = step[most]
            for _ in range(2):
                step = np.array([step[k].mean(0) for k in near])
            D += step
            continue
        soft = smooth(step, (e[:, 0], e[:, 1]), m, 4)
        # never less than it needs
        short = np.maximum(push - (soft * way).sum(1), 0)
        D += soft + way * short[:, None]
    if np.abs(D).max() < 0.0015:
        return None
    if np.linalg.norm(D, axis=1).max() > 0.07:
        D *= np.minimum(1, 0.07 / np.maximum(np.linalg.norm(D, axis=1), 1e-9))[:, None]
    return D[one]


def drawn_in(d, D, below, rest=0.010):
    """a bib was hung over a padded coat; over anything thinner it comes down until it lies on it"""
    v, tri = d["v"].astype(float), d["i0"].reshape(-1, 3)[:, ::-1]
    P = v + (0 if D is None else D)
    one = welded(v)
    m = one.max() + 1
    first = np.zeros(m, int)
    first[one[::-1]] = np.arange(len(v))[::-1]
    f = one[tri]
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e = np.unique(np.concatenate([e, e[:, ::-1]]), axis=0)
    arm = side_of(d)[first]
    group = np.where(arm.max(1) > 0.5, 1 + arm.argmax(1), 0)
    step = np.zeros((m, 3))
    for i, p in enumerate(P[first]):
        if p[1] > 1.53:
            continue
        gap, way = 9.0, None
        for b in below:
            for g in {0, group[i]}:
                t = b["trees"][g][0]
                q = t.find_nearest(Vector(p), 0.10) if t is not None else (None,)
                if q[0] is None:
                    continue
                off = p - np.array(q[0])
                s = np.linalg.norm(off) * np.sign(off @ np.array(q[1]))
                if s < gap:
                    gap, way = s, off
        if way is not None and gap > rest:
            step[i] = -way / np.linalg.norm(way) * (gap - rest) * np.clip((1.53 - p[1]) / 0.06, 0, 1)
    if np.linalg.norm(step, axis=1).max() < 0.004:
        return D
    step = smooth(step, (e[:, 0], e[:, 1]), m, 6)
    return step[one] + (0 if D is None else D)


def moved_whole(d, below):
    v = d["v"].astype(float)
    best = np.zeros(3)
    for b in below:
        t = b["trees"][0][0]
        if t is None:
            continue
        for p in v[::3]:
            q, n, _, _ = t.find_nearest(Vector(p), 0.05)
            if q is None:
                continue
            n = np.array(n)
            s = (p - np.array(q)) @ n
            if s < 0.002 and 0.002 - s > np.linalg.norm(best):
                best = n * [1, 0, 1] * (0.002 - s)
    ln = np.linalg.norm(best)
    if ln < 0.003:
        return None
    return np.tile(best * min(1, 0.035 / ln), (len(v), 1))


def edge_of(v, tri):
    """points along the open edges of a mesh"""
    one = welded(v)
    f = one[tri]
    first = np.zeros(one.max() + 1, int)
    first[one[::-1]] = np.arange(len(v))[::-1]
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
    e, n = np.unique(e[e[:, 0] != e[:, 1]], axis=0, return_counts=True)
    e = e[n == 1]
    if not len(e):
        return None
    a, b = v[first[e[:, 0]]], v[first[e[:, 1]]]
    return cKDTree(np.concatenate([a + (b - a) * t for t in (0, 0.33, 0.67)]))


def hidden(me, over):
    """how surely each point lies under a cover, whatever he does: nothing near its hem, all of it well inside"""
    if over["edge"] is None:
        return 0.0
    t = over["trees"][0][0]
    out = np.zeros(len(me["v"]))
    if t is None:
        return out
    near = np.linalg.norm(np.maximum(np.maximum(over["box"][0] - me["v"], me["v"] - over["box"][1]), 0), axis=1) < 0.03
    one = me["one"]
    done = {}
    for i in np.where(near)[0]:
        if one[i] not in done:
            p, n = me["v"][i], me["n"][i]
            got = 0.0
            for tilt in (0.0, 0.5):
                d = n + np.array([0, tilt, 0])
                q = t.ray_cast(Vector(p - n * 0.02), Vector(d / np.linalg.norm(d)), 0.075)[0]
                if q is None:
                    break
                got = over["edge"].query(np.array(q))[0] if not tilt else min(got, over["edge"].query(np.array(q))[0])
            else:
                k = np.clip((got - 0.010) / 0.030, 0, 1)
                got = k * k * (3 - 2 * k)
                done[one[i]] = got
                out[i] = got
                continue
            done[one[i]] = 0.0
        out[i] = done[one[i]]
    return out


def ready(d, D):
    v = d["v"].astype(float) + (0 if D is None else D)
    arm = side_of(d)
    tri = d["i0"].reshape(-1, 3)[:, ::-1]
    return {"v": v, "n": d["n"].astype(float), "one": welded(v), "box": (v.min(0), v.max(0)), "edge": edge_of(v, tri), "trees": trees(v, tri, arm),
            "group": np.where(arm.max(1) > 0.5, 1 + arm.argmax(1), 0)}


def worn(outfit):
    """from the skin out"""
    return sorted([p for p in outfit if not p.startswith(APART)], key=lambda p: (pack.layer_of(p) if p not in STIFF else 6.5, p))


def reach(a, b):
    return bool((a[:3] < b[3:] + 0.02).all() and (b[:3] < a[3:] + 0.02).all())


_got, _ready, _under = {}, {}, {}


def put_on(pieces, outfit):
    """piece -> how its points move, for one outfit"""
    out, on = {}, []
    for p in worn(outfit):
        d = pieces[p]
        layer = pack.layer_of(p) if p not in STIFF else 6.5
        low = [k for k in on if (pack.layer_of(k[0]) if k[0] not in STIFF else 99) < layer and reach(pieces[k[0]]["box"], d["box"])]
        if p.startswith(MADE):
            low = [k for k in low if k[0].startswith("apron") and p not in ("belt_apron", "belt_linen")]
        key = (p, tuple(low))
        if key not in _got:
            if layer < 4 or not low:
                _got[key] = None
            else:
                b = [_ready[k] for k in low]
                _got[key] = moved_whole(d, b) if p in STIFF else lifted(d, b, p in STRAPS, LOOSE.get(p, CLEAR))
                if p in ("hood", "coif", "fur"):
                    _got[key] = drawn_in(d, _got[key], b, 0.022 if p == "fur" else 0.010)
        me = (p, low and hash(tuple(low)) if _got[key] is not None else 0)
        if me not in _ready:
            _ready[me] = ready(d, _got[key])
        on.append(me)
        if _got[key] is not None:
            out[p] = (me, _got[key])
    # coats draw in under what covers them, so nothing comes through when he moves
    for me in on:
        p = me[0]
        if not p.startswith(COATS):
            continue
        most, who = 0.0, []
        for k in on:
            if k[0] in COVER and pack.layer_of(k[0]) > pack.layer_of(p):
                if (me, k) not in _under:
                    _under[me, k] = hidden(_ready[me], _ready[k])
                w = _under[me, k]
                if np.max(w) > 0:
                    most = np.maximum(most, w)
                    who.append(k)
        if who:
            D = -pieces[p]["n"].astype(float) * (most * TUCK)[:, None]
            out[p] = ((me, tuple(who)), D + (out[p][1] if p in out else 0))
    return out
