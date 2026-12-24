"""Builds art/textures/dragon_noise.png, the one texture the Black Dragon's fire, smoke, ground and hide are drawn from.

Four greys that repeat without a seam: R soft clouds, G thin cracks between cells (white on the crack), B scales (white in
the middle of each), A small torn clouds.

Run from the project root: python tools/textures/make_dragon_noise.py
"""
import os

import numpy as np
from PIL import Image

SIZE = 256
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "textures", "dragon_noise.png")


def clouds(rng, first, octaves, fall=0.5):
    """Value noise in octaves, each on a grid that wraps round."""
    out, weight = np.zeros((SIZE, SIZE)), 1.0
    for k in range(octaves):
        cells = first * 2 ** k
        grid = rng.random((cells, cells))
        at = np.arange(SIZE) / SIZE * cells
        i = at.astype(int)
        f = at - i
        f = f * f * f * (f * (f * 6 - 15) + 10)
        j = (i + 1) % cells
        a = grid[np.ix_(i, i)] * (1 - f)[None, :] + grid[np.ix_(i, j)] * f[None, :]
        b = grid[np.ix_(j, i)] * (1 - f)[None, :] + grid[np.ix_(j, j)] * f[None, :]
        out += (a * (1 - f)[:, None] + b * f[:, None]) * weight
        weight *= fall
    return out


def cells(rng, count):
    """Distances to the nearest and the second nearest of count x count points, wrapping round."""
    spots = (np.stack(np.meshgrid(np.arange(count), np.arange(count)), -1).reshape(-1, 2) + rng.random((count * count, 2)) * 0.85) / count
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    near = np.full((SIZE, SIZE), 9.0)
    second = near.copy()
    for sx, sy in spots:
        dx, dy = np.abs(x - sx), np.abs(y - sy)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy)) * count
        second = np.where(d < near, near, np.minimum(second, d))
        near = np.minimum(near, d)
    return near, second


def spread(grey):
    """Evened out over the whole range from black to white."""
    order = np.argsort(np.argsort(grey.ravel())) / (grey.size - 1)
    return order.reshape(grey.shape) * 0.7 + (grey - grey.min()) / np.ptp(grey) * 0.3


rng = np.random.default_rng(51)
soft = spread(clouds(rng, 4, 5))
near, second = cells(rng, 7)
wander = clouds(rng, 8, 3)
cracks = np.clip(1 - (second - near) * (2.2 + 2.0 * wander), 0, 1) ** 1.6
near, _ = cells(rng, 18)
scales = np.clip(1.05 - near, 0, 1)
torn = spread(clouds(rng, 9, 4, 0.62))
Image.fromarray((np.stack([soft, cracks, scales, torn], -1) * 255).astype(np.uint8), "RGBA").save(OUT)
print("wrote", os.path.normpath(OUT))
