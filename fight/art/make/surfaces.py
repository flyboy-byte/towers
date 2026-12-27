"""Small tiling surfaces for the men: red and green hold the normal, blue the tone. usage: surfaces.py TEX OUT"""
import sys

import numpy as np
from PIL import Image

import pack

SIZE = 512


def load(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float32) / 255


def small(a):
    k = a.shape[0] // SIZE
    return a.reshape(SIZE, k, SIZE, k, -1).mean((1, 3))


def grime():
    """red: broad blotches. green: specks and dust. blue: streaks running down"""
    import tiles
    r = tiles.noise(1024, 4, 501, 7, 0.62)
    r = tiles.norm01(r + 0.35 * tiles.noise(1024, 11, 502, 5, 0.6))
    f = tiles.noise(1024, 60, 503, 4, 0.75)
    g = np.clip((f - 0.52) * 5, 0, 1) * tiles.norm01(tiles.noise(1024, 7, 504, 4))
    b = tiles.norm01(tiles.noise(1024, 3, 505, 5, 0.6, (1, 9)) * 0.7 + 0.3 * tiles.noise(1024, 9, 506, 4))
    return small(np.stack([r, g, b], 2))


if __name__ == "__main__":
    src, out = sys.argv[1], sys.argv[2]
    pack.picture(grime(), out + "/grime.jpg", 88)
    for name in pack.TILES:
        if name in ("skin", "straw"):
            continue
        n = load("%s/%s_n.png" % (src, name)) * 2 - 1
        c = load("%s/%s_c.png" % (src, name)).mean(2, keepdims=True)
        ao = load("%s/%s_orm.png" % (src, name))[..., :1]
        n = small(n)
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        t = small(c * (0.35 + 0.65 * ao))
        pack.picture(np.concatenate([n[..., :1] * 0.5 + 0.5, -n[..., 1:2] * 0.5 + 0.5, t], 2), "%s/%s.jpg" % (out, name), 90)
        print(name, t.mean())
