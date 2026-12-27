"""The skin of a stream: a square of small waves that meets itself at every edge. red, green: slope along +u and +v,
blue: height. water.py OUT.jpg"""
import sys
import numpy as np
from PIL import Image

N = 512
r = np.random.default_rng(7)
k = np.fft.fftfreq(N, 1.0 / N)
kx, ky = np.meshgrid(k, k)
size = np.hypot(kx, ky)
way = np.arctan2(ky, kx)
# waves from a hand's breadth to half the square, most of them running downstream, none favoured enough to show a pattern
power = np.where(size > 3.5, (size + 1e-9) ** -1.9, 0.0) * np.exp(-(size / 90.0) ** 2)
power *= 0.35 + np.cos(way) ** 2
noise = r.normal(size=(N, N)) + 1j * r.normal(size=(N, N))
wave = noise * power
h = np.fft.ifft2(wave).real
# crests are sharper than troughs
h = h / h.std()
h = h + 0.10 * (h * h - 1.0)
h = h / h.std()
du = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
dv = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
k = 0.30 / max(du.std(), dv.std())
print("slopes", du.std() * k, dv.std() * k, "beyond", np.mean(np.abs(du * k) > 1.0))
o = np.stack([0.5 - 0.5 * du * k, 0.5 - 0.5 * dv * k, 0.5 + h / 7.0], -1)
Image.fromarray((np.clip(o, 0, 1) * 255.0 + 0.5).astype(np.uint8)).save(sys.argv[1], quality=90, subsampling=0)
