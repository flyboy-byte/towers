"""Heads and hands cut from the MakeHuman body, with their own places on the pages and on the skin pictures."""
import numpy as np
from scipy import ndimage as nd

import clothes
import grid
import human
import rig
import tailor
import where

# Local changes only, so every head sits on the same neck.
FACES = {
    "lean": {"head/head-rectangular": 0.5, "nose/nose-hump-incr": 0.6, "cheek/l-cheek-volume-decr": 0.5, "cheek/r-cheek-volume-decr": 0.5, "chin/chin-prominent-incr": 0.3,
             "eyebrows/eyebrows-trans-down": 0.5, "nose/nose-scale-depth-incr": 0.3},
    "broad": {"head/head-square": 0.6, "head/head-fat-incr": 0.35, "nose/nose-scale-horiz-incr": 0.5, "chin/chin-width-incr": 0.5, "chin/chin-cleft-incr": 0.4,
              "eyebrows/eyebrows-trans-down": 0.3, "mouth/mouth-scale-horiz-incr": 0.3},
    "old": {"head/head-age-incr": 0.75, "head/head-oval": 0.4, "nose/nose-point-down": 0.5, "nose/nose-scale-vert-incr": 0.4, "mouth/mouth-angles-down": 0.4,
            "cheek/l-cheek-bones-incr": 0.5, "cheek/r-cheek-bones-incr": 0.5, "mouth/mouth-upperlip-volume-decr": 0.5, "mouth/mouth-lowerlip-volume-decr": 0.5},
    "young": {"head/head-age-decr": 0.35, "head/head-oval": 0.5, "nose/nose-curve-concave": 0.2, "chin/chin-width-decr": 0.3, "mouth/mouth-scale-horiz-decr": 0.2},
}
SCOWL = {"expression/units/caucasian/eyebrows-left-down": 0.35, "expression/units/caucasian/eyebrows-right-down": 0.35,
         "expression/units/caucasian/mouth-compression": 0.2, "expression/units/caucasian/eye-left-slit": 0.12, "expression/units/caucasian/eye-right-slit": 0.12}


def man(face=None):
    d = {}
    if face:
        d = dict(FACES[face])
        for k, x in SCOWL.items():
            d[k] = d.get(k, 0) + x
    return rig.man(details=d, **clothes.BODY)


def _uv(k):
    return human.VT[human.FUV[k]]


def _regions():
    w = rig.weights()
    v, _ = clothes.body()
    head, hands = [], {"l": [], "r": []}
    b = rig.bind(v)
    hw = w[:, rig.B["head"]] + w[:, rig.B["neck"]]
    for k in human.group_faces("body"):
        f = human.FACES[k]
        c = v[f].mean(0)
        uv = _uv(k).mean(0)
        inner = (uv[0] < 0.17 and 0.53 < uv[1] < 0.65) or (uv[0] > 0.75 and uv[1] < 0.145)       # eye sockets, mouth
        if inner:
            continue
        if hw[f].mean() > 0.12 or (c[1] > 1.415 and abs(c[0]) < 0.125):
            head.append(k)
        for s in "lr":
            if w[f][:, rig.B["hand_" + s]].mean() + 0.8 * w[f][:, rig.B["forearm_" + s]].mean() > 0.45:
                along = (c - b["forearm_" + s][0]) @ -b["forearm_" + s][1][:, 1]
                if along > 0.10:
                    hands[s].append(k)
    return head, hands


HEAD, HANDS = _regions()
EYES = human.group_faces("helper-l-eye") + human.group_faces("helper-r-eye")


def cut(v, faces):
    """triangles with one vertex per (point, uv) pair"""
    n = clothes.normals(v, [human.FACES[k] for k in human.group_faces("body")] if faces[0] not in EYES else [human.FACES[k] for k in faces])
    keys, tri = {}, []
    for k in faces:
        c = [keys.setdefault((a, b), len(keys)) for a, b in zip(human.FACES[k], human.FUV[k])]
        p = v[list(human.FACES[k])]
        if len(c) == 4 and np.linalg.norm(p[0] - p[2]) > np.linalg.norm(p[1] - p[3]):
            tri += [[c[0], c[1], c[3]], [c[1], c[2], c[3]]]
        else:
            tri += [[c[0], c[1], c[2]], [c[0], c[2], c[3]]]
    ids = np.array([a for a, _ in keys])
    uv = human.VT[[b for _, b in keys]]
    return ids, v[ids], n[ids], np.array(tri), uv


def raster(uv, tri, attr, w, h):
    """spread vertex attributes over a picture; uv in pixels, v down"""
    out = np.zeros((h, w, attr.shape[1]))
    full = np.zeros((h, w), bool)
    for t in tri:
        a, b, c = uv[t]
        x0, x1 = int(np.floor(min(a[0], b[0], c[0]) - 0.5)), int(np.ceil(max(a[0], b[0], c[0]) + 0.5))
        y0, y1 = int(np.floor(min(a[1], b[1], c[1]) - 0.5)), int(np.ceil(max(a[1], b[1], c[1]) + 0.5))
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, w - 1), min(y1, h - 1)
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9 or x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        l0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        l1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        l2 = 1 - l0 - l1
        m = (l0 > -0.02) & (l1 > -0.02) & (l2 > -0.02)
        if m.any():
            ys, xs = gy[m].astype(int), gx[m].astype(int)
            out[ys, xs] = l0[m][:, None] * attr[t[0]] + l1[m][:, None] * attr[t[1]] + l2[m][:, None] * attr[t[2]]
            full[ys, xs] = True
    return out, full


def tangents(p, n, uv, tri):
    e1, e2 = p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]]
    d1, d2 = uv[tri[:, 1]] - uv[tri[:, 0]], uv[tri[:, 2]] - uv[tri[:, 0]]
    r = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    r = np.where(np.abs(r) < 1e-12, 1e-12, r)
    t = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / r[:, None]
    b = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / r[:, None]
    T, B = np.zeros_like(p), np.zeros_like(p)
    for k in range(3):
        np.add.at(T, tri[:, k], t)
        np.add.at(B, tri[:, k], b)
    T = T - n * (T * n).sum(1, keepdims=True)
    ln = np.linalg.norm(T, axis=1, keepdims=True)
    alt = np.cross(n, [0.0, 1.0, 0.1])
    T = np.where(ln > 1e-9, T / np.maximum(ln, 1e-12), alt / np.maximum(np.linalg.norm(alt, axis=1, keepdims=True), 1e-9))
    s = np.sign((np.cross(n, T) * B).sum(1))
    return np.concatenate([T, np.where(s == 0, 1, s)[:, None]], 1)


class Flesh:
    """a triangle piece. box: the part of MakeHuman's picture it uses, scaled onto a page rectangle"""

    def __init__(self, name, v, faces, box, density, part, tile="skin", slot="skin", bones=None, pores=None, twin=None):
        self.name, self.part, self.tile, self.slot, self.twin = name, part, tile, slot, twin
        self.ids, self.v, self.n, self.tri, self.uv = cut(v, faces)
        self.box, self.density = box, density
        w = rig.weights()[self.ids]
        self.W = w
        self.pores = pores
        self.rect = None
        # a Grid's worth of size for the packer
        wide, tall = (box[2] - box[0]), (box[3] - box[1])
        self.flat = np.array([[[0, 0], [wide, 0]], [[0, tall], [wide, tall]]], float)
        self.ao = None

    def px(self):
        _, x0, y0, w, h = self.rect
        a = (self.uv - [self.box[0], self.box[1]]) / [self.box[2] - self.box[0], self.box[3] - self.box[1]]
        return np.stack([a[:, 0] * w, (1 - a[:, 1]) * h], 1)

    def paint(self, pages):
        layer, x0, y0, w, h = self.rect
        p = self.px()
        attr = np.concatenate([self.ao[:, None], self.uv], 1)
        img, full = raster(p, self.tri, attr, w, h)
        idx = nd.distance_transform_edt(~full, return_distances=False, return_indices=True)
        img = img[idx[0], idx[1]]
        nx, ny = np.zeros((h, w)), np.zeros((h, w))
        if self.pores is not None:
            H, W = self.pores.shape
            b = nd.map_coordinates(self.pores, [(1 - img[..., 2]) * H - 0.5, img[..., 1] * W - 0.5], order=1, mode="nearest")
            nx, ny = -np.gradient(b, axis=1), -np.gradient(b, axis=0)
        k = 1 / np.sqrt(nx ** 2 + ny ** 2 + 1)
        r = (slice(y0, y0 + h), slice(x0, x0 + w))
        pages[layer][r + (0,)] = nx * k * 0.5 + 0.5
        pages[layer][r + (1,)] = ny * k * 0.5 + 0.5
        pages[layer][r + (2,)] = np.clip(img[..., 0], 0, 1)
        pages[layer][r + (3,)] = 1

    def mesh(self):
        layer, x0, y0, w, h = self.rect
        p = (self.px() + [x0, y0]) / grid.PAGE
        t = tangents(self.v, self.n, p, self.tri)
        uv2 = np.stack([self.uv[:, 0], 1 - self.uv[:, 1]], 1)
        if self.name.startswith("eyes"):
            from skins import EYE_AT
            # looking straight ahead: the picture is thrown on from the front, left half for one eye, right for the other
            left = self.v[:, 0] > 0
            k = np.zeros((len(self.v), 2))
            for one, start in ((left, 0.0), (~left, 0.5)):
                ball = self.v[one]
                mid, r = (ball.min(0) + ball.max(0)) / 2, np.ptp(ball[:, 1]) / 2
                k[one, 0] = start + 0.25 + 0.245 * np.clip((ball[:, 0] - mid[0]) / r, -1, 1)
                k[one, 1] = 0.5 + 0.49 * np.clip((ball[:, 1] - mid[1]) / r, -1, 1)
            uv2 = np.stack([EYE_AT[0] + k[:, 0] * (EYE_AT[2] - EYE_AT[0]), 1 - (EYE_AT[1] + k[:, 1] * (EYE_AT[3] - EYE_AT[1]))], 1)
        return dict(v=self.v, n=self.n, t=t, uv=p, uv2=uv2, tri=self.tri, w=self.W, sway=np.zeros(len(self.v)),
                    layer=layer, tile=self.tile, slot=self.slot, part=self.part, tone=0.5)


def shade_flesh(pieces, others=()):
    trees = [tailor.tree(a, f) for a, f in others] + [tailor.tree(p.v, p.tri) for p in pieces]
    for p in pieces:
        p.ao = grid.shade(p.v, p.n, trees, rays=40, reach=0.25)


HEAD_BOX = (0.635, 0.145, 1.0, 0.822)
HAND_BOX = {"l": (0.0, 0.0, 0.78, 0.89), "r": (0.0, 0.0, 0.78, 0.89)}

if __name__ == "__main__":
    uv = np.concatenate([_uv(k) for k in HEAD])
    print("head", len(HEAD), "faces", uv.min(0), uv.max(0))
    for s in "lr":
        uv = np.concatenate([_uv(k) for k in HANDS[s]])
        print("hand", s, len(HANDS[s]), uv.min(0), uv.max(0))
    import show
    ims = []
    for i, name in enumerate(FACES):
        v = man(name)
        show.clear()
        for nm, fs, col in (("head", HEAD, (0.62, 0.45, 0.36)), ("eyes", EYES, (0.8, 0.8, 0.8)), ("hl", HANDS["l"], (0.62, 0.45, 0.36))):
            ids, p, n, t, _ = cut(v, fs)
            show.mesh(nm, p, t, color=col, rough=0.45)
        show.shoot(where.OUT + "/face%d.png" % i, target=(0, 1.62, 0.05), dist=1.1, yaw=0.55, size=(380, 460), samples=6)
