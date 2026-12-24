"""Makes the textures of the blood effects in art/textures/: what gives the blood its uneven, wet surface. No photographs.

  blood_flow.png    tiles. RG the slope of thick liquid that is dragged along, B its height, A strings and clots in it
  blood_burst.png   4 x 4 frames of blood thrown out from a point. R thickness, G light on it, A how much is there
  blood_crown.png   4 x 4 frames of blood thrown up from the ground, seen from the side; the ground is the lower edge
  blood_wisp.png    2 x 2 shapes of mist. RG slope, B density

Usage: python tools/vfx/make_blood_textures.py
Needs numpy, scipy and Pillow. The same script always gives the same pictures.
"""

from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = Path(__file__).resolve().parents[2] / "art" / "textures"
FRAMES = 16
CELL = 160


def tile_noise(size, cells, seed):
    """Smooth noise that repeats."""
    rng = np.random.default_rng(seed)
    grid = rng.random((cells, cells))
    at = np.arange(size) * cells / size
    y, x = np.meshgrid(at, at, indexing="ij")
    return map_coordinates(grid, [y, x], order=3, mode="grid-wrap")


def cloud(size, cells, seed, octaves=4):
    total, weight = np.zeros((size, size)), 0.0
    for i in range(octaves):
        total += tile_noise(size, cells * 2 ** i, seed + i) * 0.5 ** i
        weight += 0.5 ** i
    return total / weight


def spread(x):
    low, high = np.percentile(x, 0.5), np.percentile(x, 99.5)
    return np.clip((x - low) / (high - low), 0, 1)


def warped(field, by_y, by_x):
    size = field.shape[0]
    y, x = np.meshgrid(np.arange(size), np.arange(size), indexing="ij")
    return map_coordinates(field, [y + by_y, x + by_x], order=1, mode="grid-wrap")


def slope(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    length = np.sqrt(dx * dx + dy * dy + 1.0)
    return 0.5 - 0.5 * dx / length, 0.5 - 0.5 * dy / length


def save(name, *channels):
    Image.fromarray((np.clip(np.dstack(channels), 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT / name, optimize=True)
    print(name, channels[0].shape)


def flow():
    size = 256
    # Folded over itself twice, as something thick is that is stirred.
    a, b = cloud(size, 3, 1, 3) - 0.5, cloud(size, 3, 11, 3) - 0.5
    body = warped(cloud(size, 4, 21, 4), a * 150, b * 150)
    body = warped(body, b * 60, a * 60)
    ridge = 1.0 - np.abs(warped(cloud(size, 5, 31, 4), b * 130, a * 130) - 0.5) * 2.0
    strings = spread(ridge) ** 5
    height = spread(body * 0.75 + strings * 0.16 + cloud(size, 16, 41, 2) * 0.1)
    rx, ry = slope(height, 15.0)
    save("blood_flow.png", rx, ry, height, strings)


def splash_frames(seed, throw, pull, count, spreads, low=0.0):
    """Drops thrown from a point, each drawn out on a string that thins until it breaks. Returns (thickness, light, alpha) of
    every frame. throw gives the way and speed of a drop, pull is its weight, low how far under the middle it sets off."""
    rng = np.random.default_rng(seed)
    at = (np.arange(CELL) + 0.5) / CELL * 2 - 1
    y, x = np.meshgrid(at - low, at, indexing="ij")
    drops = [(*throw(rng), rng.uniform(0.024, 0.07) * rng.choice([0.55, 1.0, 1.35]), rng.uniform(0.45, 1.05), rng.uniform(0.0, 0.16)) for _ in range(count)]
    torn = cloud(CELL, 9, seed + 5, 4)
    bent = cloud(CELL, 5, seed + 15, 3) - 0.5
    x, y = x + bent * 0.10, y + bent.T * 0.10
    links = 13
    out = []
    for f in range(FRAMES):
        t = (f + 0.8) / FRAMES
        field = np.zeros((CELL, CELL))
        for vx, vy, big, last, late in drops:
            own = np.clip((t - late) / (1 - late), 0, 1)
            age = own / last
            if own <= 0 or age > 1.15:
                continue
            go = 1 - (1 - own) ** 2.6
            foot = np.clip((own - 0.16) * 1.5, 0, 0.93)
            for i in range(links):
                # The string from the head back to its foot, which leaves the ground later and catches up.
                back = i / (links - 1)
                along = go * (1 - back * (1 - foot))
                size = big * (1 - 0.72 * back ** 0.6) * (1 - 0.5 * min(age, 1.0))
                # Drawn out it breaks into beads.
                if i and own > 0.42:
                    size *= 0.35 + 0.75 * (np.sin(i * 2.4 + vx * 30) > 0.35 * (own - 0.4) / 0.3 - 0.35)
                cx, cy = vx * along + 0.02 * np.sin(i * 0.9 + vx * 9) * own, vy * along + pull * own * own
                d = ((x - cx) ** 2 + (y - cy) ** 2) / (2.3 * size + 1e-6) ** 2
                field += np.clip(1 - d, 0, 1) ** 2 * 1.35
        # Between the strings a sheet of it, that tears at once.
        heart = spreads * (0.3 + 0.7 * (1 - (1 - t) ** 3))
        sheet = np.clip(1.0 - (x ** 2 + (y * (1.5 if low else 1.0)) ** 2) / heart ** 2, 0, 1)
        field += sheet * np.clip(1.5 - t * 3.0, 0, 1) * np.clip(torn * 2.6 - 0.35 - t * 1.6, 0, 1.2) * 1.5
        body = np.clip((field - 0.42) * 4.0, 0, 1)
        thick = gaussian_filter(np.clip(field - 0.42, 0, 4.0) ** 0.5, 1.0)
        gy, gx = np.gradient(thick * 7.0)
        nz = 1.0 / np.sqrt(gx * gx + gy * gy + 1)
        light = np.clip((-gx * 0.45 - gy * 0.75 + 0.5) * nz, 0, 1)
        shine = np.clip((-gx * 0.36 - gy * 0.6 + 0.72) * nz, 0, 1) ** 14
        edge = np.minimum(np.minimum(x + 1, 1 - x), np.minimum(y + low + 1, 1 - y - low))
        out.append((np.clip(thick / 1.2, 0, 1), np.clip(light * 0.62 + shine * 0.7, 0, 1), body * np.clip(edge * 12, 0, 1)))
    return out


def atlas(name, frames):
    rows = [[np.hstack([frames[r * 4 + c][k] for c in range(4)]) for r in range(4)] for k in range(3)]
    thick, light, body = (np.vstack(r) for r in rows)
    save(name, thick, light, np.zeros_like(thick), body)


def burst():
    def throw(rng):
        a, far = rng.uniform(0, 2 * np.pi), rng.uniform(0.25, 0.9) ** 0.8
        return np.cos(a) * far, np.sin(a) * far
    atlas("blood_burst.png", splash_frames(3, throw, 0.0, 64, 0.5))


def crown():
    def throw(rng):
        a = rng.uniform(-1.15, 1.15)
        far = rng.uniform(0.6, 1.75) * (1 - 0.25 * abs(a))
        return np.sin(a) * far * 0.8, -np.cos(a) * far
    atlas("blood_crown.png", splash_frames(9, throw, 0.7, 60, 0.42, 0.86))


def wisp():
    cells = []
    for i in range(4):
        size = 192
        at = (np.arange(size) + 0.5) / size * 2 - 1
        y, x = np.meshgrid(at, at, indexing="ij")
        a, b = cloud(size, 3, 60 + i * 9, 3) - 0.5, cloud(size, 3, 63 + i * 9, 3) - 0.5
        body = warped(cloud(size, 4, 66 + i * 9, 5), a * 110, b * 110)
        r = np.sqrt((x + a * 0.7) ** 2 + (y + b * 0.7) ** 2)
        dense = np.clip(spread(body) * 1.5 - 0.35, 0, 1) * np.clip(1.15 - r * 1.35, 0, 1) ** 0.8
        dense *= np.clip((1 - np.maximum(np.abs(x), np.abs(y))) * 9, 0, 1)
        dense = gaussian_filter(dense, 1.2)
        rx, ry = slope(gaussian_filter(dense, 2.0), 26.0)
        cells.append((rx, ry, np.clip(dense * 1.5, 0, 1)))
    save("blood_wisp.png", *(np.vstack([np.hstack([cells[0][k], cells[1][k]]), np.hstack([cells[2][k], cells[3][k]])]) for k in range(3)))


if __name__ == "__main__":
    flow()
    burst()
    crown()
    wisp()
