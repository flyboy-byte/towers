"""Packs the photographs bake_far.gd takes of the trees: one page a tree, eight sides by two heights.
usage: faraway.py SHOTS OUT kind ..."""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import pack
from land import to_light, to_screen

shots, out = sys.argv[1:3]
SMALL = 3
for kind in sys.argv[3:]:
    c = np.asarray(Image.open("%s/%s-c.png" % (shots, kind)).convert("RGBA")).astype(np.float32) / 255
    n = np.asarray(Image.open("%s/%s-n.png" % (shots, kind)).convert("RGBA")).astype(np.float32) / 255
    h, w = c.shape[:2]
    small = lambda x: x.reshape(h // SMALL, SMALL, w // SMALL, SMALL, -1).mean((1, 3))
    a = small(c[..., 3:])
    light = small(to_light(c[..., :3]) * c[..., 3:]) / np.maximum(a, 1e-3)
    s = small((n[..., :3] * 2 - 1) * n[..., 3:]) / np.maximum(a, 1e-3)
    a = a[..., 0]
    near = nd.distance_transform_edt(a < 0.25, return_distances=False, return_indices=True)
    light, s = light[near[0], near[1]], s[near[0], near[1]]
    s /= np.maximum(np.linalg.norm(s, axis=2, keepdims=True), 1e-3)
    # shot four across and four down; kept eight across and two down
    b = h // SMALL // 4
    for i in range(5):
        a[max(i * b - 2, 0):i * b + 2] = 0
        a[:, max(i * b - 2, 0):i * b + 2] = 0
    wide = lambda x: np.concatenate([np.concatenate([x[r * b:(r + 1) * b] for r in (i, i + 1)], 1) for i in (0, 2)], 0)
    pack.picture(to_screen(wide(light)), "%s/far_%s.jpg" % (out, kind), 84)
    pack.picture(np.dstack([wide(s[..., :1]) * 0.5 + 0.5, wide(s[..., 1:2]) * 0.5 + 0.5, wide(a[..., None])]), "%s/far_%s_r.jpg" % (out, kind), 84)
print("packed", len(sys.argv) - 3)
