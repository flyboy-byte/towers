"""Skin pictures for the men, from MakeHuman's CC0 system skins, with eyes added, and a mask saying where hair grows.
usage: skins.py SKINS_DIR OUT"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import clothes
import flesh
import pack
import tiles

N = 512
EYE_AT = (0.03, 0.02, 0.28, 0.145)               # where the eyes are kept: over the soles, which nobody sees


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def places():
    """where on the head each dot of the picture lies"""
    v, _ = clothes.body()
    ids, p, n, tri, uv = flesh.cut(v, flesh.HEAD)
    px = np.stack([uv[:, 0] * N, (1 - uv[:, 1]) * N], 1)
    img, full = flesh.raster(px, tri, np.concatenate([p, n], 1), N, N)
    return img, full


def eyes(img, seed=0, iris=(0.30, 0.24, 0.16)):
    x0, y0, x1, y1 = [int(round(k * N)) for k in (EYE_AT[0], 1 - EYE_AT[3], EYE_AT[2], 1 - EYE_AT[1])]
    w, h = (x1 - x0) // 2, y1 - y0
    yy, xx = np.mgrid[0:h, 0:w]
    for k in range(2):
        r = np.hypot((xx + 0.5) / w - 0.5, (yy + 0.5) / h - 0.5) * 2
        a = np.arctan2(yy - h / 2, xx - w / 2)
        white = np.array([0.74, 0.69, 0.65]) * (1 - 0.25 * smoothstep(0.55, 1.0, r))[..., None] + np.array([0.10, 0, 0]) * smoothstep(0.5, 0.9, r)[..., None]
        ray = 0.8 + 0.2 * np.sin(a * 23 + 3 * np.sin(a * 5))
        ring = np.array(iris) * ray[..., None] * (1.25 - 0.8 * smoothstep(0.36, 0.49, r))[..., None]
        c = np.where((r < 0.49)[..., None], ring, white)
        c = c * (1 - 0.97 * (1 - smoothstep(0.18, 0.22, r)))[..., None]
        img[y0:y0 + h, x0 + k * w:x0 + (k + 1) * w] = c


def masks():
    P, full = places()
    x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
    az = np.degrees(np.arctan2(x, z - 0.045))               # 0 at the nose, 180 at the nape
    st, fine = tiles.noise(N, 60, 401, 2, 0.6, (1.0, 0.7)), tiles.noise(N, 12, 402, 3)
    wob = (fine - 0.5) * 0.010 + (st - 0.5) * 0.012
    # beard
    top = np.interp(az, [0, 14, 24, 45, 62, 78, 90, 180], [1.591, 1.590, 1.578, 1.574, 1.590, 1.628, 1.60, 1.40])
    low = np.interp(az, [0, 40, 80, 100, 180], [1.508, 1.512, 1.530, 1.60, 1.70])
    b = smoothstep(-0.006, 0.006, top + wob - y) * smoothstep(-0.008, 0.008, y - low + wob)
    lips = ((x / 0.027) ** 2 + ((y - 1.5665) / 0.0095) ** 2) < 1
    b = b * (1 - nd.gaussian_filter(lips.astype(float), 1.0))
    # scalp
    line = np.interp(az, [0, 25, 48, 60, 72, 86, 100, 125, 180], [1.703, 1.702, 1.690, 1.672, 1.640, 1.612, 1.560, 1.535, 1.530])
    s = smoothstep(-0.006, 0.006, y - line + wob * 1.3)
    ear = (x > 0.0755) & (y > 1.578) & (y < 1.662) & (z < 0.075) & (z > -0.005)
    s = s * (1 - nd.gaussian_filter(ear.astype(float), 1.2))
    # brows
    arch = 1.6528 + 0.0080 * np.sin(np.clip((x - 0.010) / 0.050, 0, 1) * np.pi * 0.78)
    thick = np.interp(x, [0.010, 0.022, 0.045, 0.058], [0.0052, 0.0066, 0.0050, 0.0014])
    e = np.exp(-((y - arch) / thick) ** 2) * smoothstep(0.008, 0.015, x) * (1 - smoothstep(0.052, 0.060, x)) * (z > 0.08) * (0.75 + 0.5 * (st - 0.5))
    m = np.stack([b * (0.80 + 0.4 * (st - 0.5)), s * (0.88 + 0.3 * (st - 0.5)), e], 2) * full[..., None]
    return np.clip(m, 0, 1), P, full


if __name__ == "__main__":
    src, out = sys.argv[1], sys.argv[2]
    m, P, full = masks()
    pack.picture(m, out + "/hairline.jpg", 90)
    names = ["young_caucasian_male/textures/young_lightskinned_male_diffuse2.png", "middleage_caucasian_male/textures/middleage_lightskinned_male_diffuse.png",
             "old_caucasian_male/textures/old_lightskinned_male_diffuse.png"]
    irises = [(0.24, 0.30, 0.34), (0.30, 0.22, 0.13), (0.27, 0.29, 0.22)]
    x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
    for k, n in enumerate(names):
        a = np.asarray(Image.open(src + "/" + n).convert("RGB").resize((N, N), Image.LANCZOS)).astype(np.float32) / 255
        # weather: sun and wind on nose, cheekbones, ears and forehead; soot in the creases
        ruddy = np.exp(-(((x - 0.0) / 0.018) ** 2 + ((y - 1.607) / 0.02) ** 2)) * (z > 0.12) + 0.8 * np.exp(-(((x - 0.042) / 0.018) ** 2 + ((y - 1.602) / 0.014) ** 2)) * (z > 0.09)
        ruddy = nd.gaussian_filter(ruddy * full, 1.5)[..., None]
        a = a * (1 - ruddy * np.array([0.02, 0.16, 0.18]))
        g = tiles.noise(N, 9, 411 + k, 4)[..., None]
        a = a * (0.90 + 0.14 * g)
        eyes(a, k, irises[k])
        pack.picture(a, out + "/skin%d.jpg" % k, 92)
    print("skins done", m.mean((0, 1)))
