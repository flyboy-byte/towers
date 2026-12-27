"""MakeHuman's CC0 body (from the `anny` wheel), shaped into grown medieval men.

Everything is in metres, Y up, facing +Z, feet on the ground: the game's own axes.
"""
import gzip

import numpy as np

import where

DATA = where.IN + "/anny/anny/data/mpfb2"


def _obj():
    v, vt, faces, uvs, groups = [], [], [], [], []
    group = ""
    for line in open(DATA + "/3dobjs/base.obj"):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            group = p[1]
        elif p[0] == "f":
            a = [q.split("/") for q in p[1:]]
            faces.append([int(q[0]) - 1 for q in a])
            uvs.append([int(q[1]) - 1 for q in a] if len(a[0]) > 1 and a[0][1] else None)
            groups.append(group)
    return np.array(v), np.array(vt), faces, uvs, groups


V0, VT, FACES, FUV, FGROUP = _obj()
_targets = {}


def target(name):
    """a MakeHuman morph as a full set of offsets"""
    if name not in _targets:
        d = np.zeros_like(V0)
        with gzip.open(DATA + "/targets/" + name + ".target.gz", "rt") as f:
            for line in f:
                p = line.split()
                if len(p) == 4 and not line.startswith("#"):
                    d[int(p[0])] = [float(x) for x in p[1:4]]
        _targets[name] = d
    return _targets[name]


def macro(muscle=0.65, weight=0.5, age=0.5, height=0.55, proportion=0.6, race=(0.0, 0.0, 1.0)):
    """MakeHuman's own mixing of its big shape targets, for men only. age: 0.5 is 25 years, 1 is 90."""
    out = np.zeros_like(V0)
    ages = {"young": max(0.0, 1 - abs(age - 0.5) * 2), "old": max(0.0, (age - 0.5) * 2)}
    mus = {"minmuscle": max(0, 1 - muscle * 2), "averagemuscle": 1 - abs(muscle - 0.5) * 2, "maxmuscle": max(0, muscle * 2 - 1)}
    wei = {"minweight": max(0, 1 - weight * 2), "averageweight": 1 - abs(weight - 0.5) * 2, "maxweight": max(0, weight * 2 - 1)}
    hei = {"minheight": max(0, 1 - height * 2), "maxheight": max(0, height * 2 - 1)}
    pro = {"uncommonproportions": max(0, 1 - proportion * 2), "idealproportions": max(0, proportion * 2 - 1)}
    for a, wa in ages.items():
        for r, wr in zip(("african", "asian", "caucasian"), race):
            if wa * wr > 0:
                out += target("macrodetails/%s-male-%s" % (r, a)) * wa * wr
        for m, wm in mus.items():
            for w, ww in wei.items():
                k = wa * wm * ww
                if k <= 0:
                    continue
                out += target("macrodetails/universal-male-%s-%s-%s" % (a, m, w)) * k
                for h, wh in hei.items():
                    if wh > 0:
                        out += target("macrodetails/height/male-%s-%s-%s-%s" % (a, m, w, h)) * k * wh
                for p, wp in pro.items():
                    if wp > 0:
                        out += target("macrodetails/proportions/male-%s-%s-%s-%s" % (a, m, w, p)) * k * wp
    return out


def joint(v, name):
    """centre of one of the base mesh's joint cubes"""
    ids = sorted({i for f, g in zip(FACES, FGROUP) if g == "joint-" + name for i in f})
    return v[ids].mean(0)


def group_faces(name):
    return [k for k, g in enumerate(FGROUP) if g == name]


def shaped(details=None, **how):
    v = V0 + macro(**how)
    for name, k in (details or {}).items():
        v = v + target(name) * k
    v = v * 0.1
    v[:, 1] -= joint(v, "ground")[1]
    return v


if __name__ == "__main__":
    print(len(V0), len(VT), len(FACES), sorted({len(f) for f in FACES}))
    v = shaped()
    body = sorted({i for k in group_faces("body") for i in FACES[k]})
    print("height", v[body][:, 1].max(), "low", v[body][:, 1].min(), "body verts", len(body), "faces", len(group_faces("body")))
    for j in ["pelvis", "l-upper-leg", "l-knee", "l-ankle", "l-foot-1", "l-foot-2", "spine-1", "spine-2", "spine-3", "neck", "head", "head-2", "l-clavicle", "l-scapula", "l-shoulder", "l-elbow", "l-hand", "l-hand-2", "l-hand-3", "r-shoulder", "l-finger-3-1", "l-eye"]:
        print("%-14s" % j, np.round(joint(v, j), 3))
