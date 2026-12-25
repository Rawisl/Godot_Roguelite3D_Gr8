"""Makes art/textures/abyss_grain.png, the noise every soft effect of the abyss is torn by (art/shaders/abyss_vapour.gdshaderinc).

Seamless both ways, 256 x 256. Red: billows of smoke, green: thin wisps and veins, blue: puffs, round with dark seams.
Run from the root of the project: python tools/vfx/make_abyss_grain.py
"""
import numpy as np
from PIL import Image

SIZE = 256
OUT = "art/textures/abyss_grain.png"
rng = np.random.default_rng(116)


def perlin(cells):
    """Gradient noise on a lattice that wraps round, about -0.7 to 0.7."""
    turn = rng.uniform(0.0, 2.0 * np.pi, (cells, cells))
    at = np.arange(SIZE) * cells / SIZE
    x, y = np.meshgrid(at, at)
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = x - x0, y - y0

    def corner(dx, dy):
        angle = turn[(y0 + dy) % cells, (x0 + dx) % cells]
        return np.cos(angle) * (fx - dx) + np.sin(angle) * (fy - dy)

    ease = lambda t: t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
    u, v = ease(fx), ease(fy)
    top = corner(0, 0) * (1.0 - u) + corner(1, 0) * u
    low = corner(0, 1) * (1.0 - u) + corner(1, 1) * u
    return top * (1.0 - v) + low * v


def cells_apart(count):
    """How near the nearest of count x count scattered points is, wrapped, 0 at a point."""
    grid = np.stack(np.meshgrid(np.arange(count), np.arange(count)), -1).reshape(-1, 2)
    points = (grid + rng.uniform(0.1, 0.9, grid.shape)) / count
    at = np.arange(SIZE) / SIZE
    x, y = np.meshgrid(at, at)
    near = np.full((SIZE, SIZE), 9.0)
    for px, py in points:
        dx = np.abs(x - px)
        dy = np.abs(y - py)
        near = np.minimum(near, np.hypot(np.minimum(dx, 1.0 - dx), np.minimum(dy, 1.0 - dy)))
    return near * count


def spread(field):
    """To 0..1 by rank, so that a threshold in a shader cuts away the share it names."""
    order = field.ravel().argsort().argsort().reshape(field.shape) / (field.size - 1)
    return order


billows = sum(perlin(4 * 2 ** i) * 0.5 ** i for i in range(5))
wisps = sum((1.0 - np.abs(perlin(5 * 2 ** i)) * 2.2) * 0.55 ** i for i in range(4))
puffs = sum((1.0 - cells_apart(4 * 2 ** i)) * 0.5 ** i for i in range(4))
picture = np.stack([spread(billows), spread(wisps), spread(puffs)], -1)
Image.fromarray((picture * 255.0 + 0.5).astype(np.uint8)).save(OUT, optimize=True)
