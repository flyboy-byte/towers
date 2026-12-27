"""A photographed sky, made to go with a lamp for the sun: the sun itself is put out, the mirror image below the horizon
becomes ground, and the light is squeezed into a plain picture (light / (1 + light), as the eye sees it).
usage: sky.py SKY.hdr OUT.jpg"""
import sys

import numpy as np
from PIL import Image

import land


def read(path):
    d = open(path, "rb").read()
    at = d.index(b"\n\n") + 2
    end = d.index(b"\n", at)
    _, h, _, w = d[at:end].split()
    h, w = int(h), int(w)
    buf = np.frombuffer(d[end + 1:], np.uint8)
    out = np.zeros((h, w, 4), np.uint8)
    p = 0
    for y in range(h):
        p += 4
        for c in range(4):
            x = 0
            while x < w:
                n = int(buf[p])
                p += 1
                if n > 128:
                    out[y, x:x + n - 128, c] = buf[p]
                    p += 1
                    x += n - 128
                else:
                    out[y, x:x + n, c] = buf[p:p + n]
                    p += n
                    x += n
    return out[..., :3] * np.exp2(out[..., 3:].astype(np.float32) - 136)


if __name__ == "__main__":
    a = read(sys.argv[1])
    h, w = a.shape[:2]
    lum = a.max(2, keepdims=True)
    top = 3.2
    a = a * np.minimum(1, top / np.maximum(lum, 1e-6)) ** 0.9
    a = np.minimum(a, top * 1.2)
    down = np.clip((np.arange(h) / h - 0.5) * 2, 0, 1)[:, None, None]
    ground = np.array([0.175, 0.185, 0.088], np.float32)
    k = np.clip((down - 0.004) / 0.05, 0, 1)
    row = a[h // 2 - 6:h // 2].mean((0, 1))
    a = np.where(down > 0, a * (1 - k) + (ground * 0.8 + 0.2 * row * (1 - down)) * k, a)
    print("sky's own light", (a[:h // 2] * np.cos((np.arange(h // 2) + 0.5) / h * np.pi - np.pi / 2)[:, None, None]).mean((0, 1)) / (2 / np.pi), "horizon", row)
    Image.fromarray((land.to_screen(a / (1 + a)) * 255 + 0.5).astype(np.uint8)).save(sys.argv[2], quality=94, subsampling=0)
