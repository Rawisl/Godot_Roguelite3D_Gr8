"""Builds art/textures/boss_hide.png, the close detail of the hides of the dark point bosses (boss_hide.gdshaderinc).

Four greys that repeat without a seam: R broad stains, G creases and sinews that run down the picture (white on the
ridge), B plates of thick skin (dark in the cracks between them), A fine grain.

Run from the project root: python tools/textures/make_boss_hide.py
"""
import os

import numpy as np
from PIL import Image

SIZE = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "textures", "boss_hide.png")


def clouds(rng, across, down, octaves, fall=0.5):
    """Value noise in octaves, each on a grid that wraps round."""
    out, weight = np.zeros((SIZE, SIZE)), 1.0
    for k in range(octaves):
        cols, rows = across * 2 ** k, down * 2 ** k
        grid = rng.random((rows, cols))

        def steps(count):
            at = np.arange(SIZE) / SIZE * count
            i = at.astype(int)
            f = at - i
            return i, (i + 1) % count, f * f * f * (f * (f * 6 - 15) + 10)
        (x, x2, fx), (y, y2, fy) = steps(cols), steps(rows)
        a = grid[np.ix_(y, x)] * (1 - fx)[None, :] + grid[np.ix_(y, x2)] * fx[None, :]
        b = grid[np.ix_(y2, x)] * (1 - fx)[None, :] + grid[np.ix_(y2, x2)] * fx[None, :]
        out += (a * (1 - fy)[:, None] + b * fy[:, None]) * weight
        weight *= fall
    return out


def spread(grey):
    """Evened out over the whole range from black to white."""
    order = np.argsort(np.argsort(grey.ravel())) / (grey.size - 1)
    return order.reshape(grey.shape) * 0.75 + (grey - grey.min()) / np.ptp(grey) * 0.25


def bend(grey, dx, dy):
    """The picture pushed about by pixels, wrapping round."""
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    return grey[(y + dy.astype(int)) % SIZE, (x + dx.astype(int)) % SIZE]


def cells(rng, count):
    """How far each point is from the nearest and the second nearest of count x count points, and a number of its own."""
    spots = (np.stack(np.meshgrid(np.arange(count), np.arange(count)), -1).reshape(-1, 2) + rng.random((count * count, 2)) * 0.8) / count
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    near, second, own = np.full((SIZE, SIZE), 9.0), np.full((SIZE, SIZE), 9.0), np.zeros((SIZE, SIZE))
    for sx, sy in spots:
        dx, dy = np.abs(x - sx), np.abs(y - sy)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy)) * count
        second = np.where(d < near, near, np.minimum(second, d))
        own = np.where(d < near, rng.random(), own)
        near = np.minimum(near, d)
    return near, second, own


rng = np.random.default_rng(77)
sway_x, sway_y = (clouds(rng, 5, 5, 3) - 0.9) * 46, (clouds(rng, 5, 5, 3) - 0.9) * 46
stains = spread(clouds(rng, 4, 4, 5))
ridges = 1 - np.abs(clouds(rng, 14, 3, 1) * 2 - 1)
fine = 1 - np.abs(clouds(rng, 30, 5, 1) * 2 - 1)
creases = spread(bend(ridges ** 2.2 + 0.45 * fine ** 1.8, sway_x, sway_y))
near, second, own = cells(rng, 11)
gap = bend(np.clip((second - near) / 0.2, 0, 1), sway_x * 0.35, sway_y * 0.35)
plates = gap ** 0.7 * (0.72 + 0.28 * bend(own, sway_x * 0.35, sway_y * 0.35))
grain = spread(clouds(rng, 40, 40, 3, 0.7))
Image.fromarray((np.stack([stains, creases, plates, grain], -1) * 255).astype(np.uint8), "RGBA").save(OUT)
print("wrote", os.path.normpath(OUT))
