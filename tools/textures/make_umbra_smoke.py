"""Paints art/textures/umbra_smoke.png, the one texture the effects of the Shadow Dragon are torn by. It tiles both ways.

Red: billows, soft lumps of smoke. Green: wisps, long torn threads that run along v. Blue: a web of cracks, bright on the
lines. Alpha: fine grain. Run from the project root: python tools/textures/make_umbra_smoke.py
"""
import os

import numpy as np
from PIL import Image

SIZE = 256
dice = np.random.default_rng(17)
v, u = np.mgrid[0:SIZE, 0:SIZE] / SIZE


def lattice(cells_u, cells_v, x=u, y=v):
    """Smooth noise on a grid that meets itself at the edges."""
    grid = dice.random((cells_v, cells_u))
    a, b = x * cells_u, y * cells_v
    i, j = np.floor(a).astype(int), np.floor(b).astype(int)
    f, g = a - i, b - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    at = lambda n, m: grid[(j + m) % cells_v, (i + n) % cells_u]
    return (at(0, 0) * (1 - f) + at(1, 0) * f) * (1 - g) + (at(0, 1) * (1 - f) + at(1, 1) * f) * g


def layers(first_u, first_v, count, x=u, y=v, keep=0.55):
    out, gain, whole = 0, 1.0, 0
    for k in range(count):
        out = out + gain * lattice(first_u << k, first_v << k, x, y)
        whole += gain
        gain *= keep
    return out / whole


def stretch(a):
    low, high = np.percentile(a, 1), np.percentile(a, 99)
    return np.clip((a - low) / (high - low), 0, 1)


bend_u, bend_v = layers(3, 3, 3) - 0.5, layers(3, 3, 3) - 0.5
billows = 1 - np.abs(layers(4, 4, 5, u + bend_u * 0.35, v + bend_v * 0.35) * 2 - 1) ** 0.8
billows = stretch(0.6 * billows + 0.4 * layers(5, 5, 4, u + bend_v * 0.3, v + bend_u * 0.3))
threads = 1 - np.abs(layers(9, 2, 4, u + bend_u * 0.22, v + bend_v * 0.2) * 2 - 1)
wisps = stretch(threads ** 2.2 * (0.45 + 0.55 * layers(4, 3, 3)))

# One spot in each cell of a grid, so no two lie on each other.
spots = (np.stack(np.mgrid[0:6, 0:6], -1).reshape(-1, 2) + dice.uniform(0.14, 0.86, (36, 2))) / 6
near = np.full((SIZE, SIZE, 2), 9.0)
wu, wv = u + bend_u * 0.09, v + bend_v * 0.09
for x, y in spots:
    du, dv = np.abs(wu - x) % 1, np.abs(wv - y) % 1
    gap = np.hypot(np.minimum(du, 1 - du), np.minimum(dv, 1 - dv))
    first, second = near[..., 0].copy(), near[..., 1].copy()
    near[..., 0] = np.minimum(first, gap)
    near[..., 1] = np.where(gap < first, first, np.minimum(second, gap))
cracks = np.clip(1 - (near[..., 1] - near[..., 0]) / 0.028, 0, 1) ** 1.3 * (0.5 + 0.5 * layers(6, 6, 2))
grain = stretch(layers(24, 24, 3))
out = os.path.join(os.path.dirname(__file__), "..", "..", "art", "textures", "umbra_smoke.png")
Image.fromarray((np.dstack([billows, wisps, stretch(cracks), grain]) * 255).astype(np.uint8), "RGBA").save(out)
print("written", os.path.getsize(out) // 1024, "KB")
