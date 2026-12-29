"""Makes the two textures the passive cards are drawn with (art/shaders/passive_*.gdshader). Every card has a pattern of its
own in them, so ice does not look torn by the noise of fire.

art/textures/passive_matter.png, seamless both ways. Red: licks of flame, running up. Green: veins of ice, thin bright seams.
Blue: silk, long threads running along x.
art/textures/passive_marks.png, seamless both ways. Red: cracked rock, bright seams. Green: star dust. Blue: a row of eight runes
on each of two lines.
Run from the root of the project: python tools/vfx/make_passive_textures.py
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 256
rng = np.random.default_rng(2612)


def perlin(cols, rows):
    """Gradient noise on a lattice of cols x rows that wraps round."""
    turn = rng.uniform(0.0, 2.0 * np.pi, (rows, cols))
    x, y = np.meshgrid(np.arange(SIZE) * cols / SIZE, np.arange(SIZE) * rows / SIZE)
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = x - x0, y - y0

    def corner(dx, dy):
        angle = turn[(y0 + dy) % rows, (x0 + dx) % cols]
        return np.cos(angle) * (fx - dx) + np.sin(angle) * (fy - dy)

    ease = lambda t: t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
    u, v = ease(fx), ease(fy)
    return (corner(0, 0) * (1 - u) + corner(1, 0) * u) * (1 - v) + (corner(0, 1) * (1 - u) + corner(1, 1) * u) * v


def bend(field, amount, cols, rows):
    """field moved about by a slow noise, so nothing in it runs straight."""
    x, y = np.meshgrid(np.arange(SIZE), np.arange(SIZE))
    dx = (perlin(cols, rows) * amount * SIZE).astype(int)
    dy = (perlin(cols, rows) * amount * SIZE).astype(int)
    return field[(y + dy) % SIZE, (x + dx) % SIZE]


def seams(count):
    """Bright where two scattered cells meet."""
    grid = np.stack(np.meshgrid(np.arange(count), np.arange(count)), -1).reshape(-1, 2)
    points = (grid + rng.uniform(0.05, 0.95, grid.shape)) / count
    x, y = np.meshgrid(np.arange(SIZE) / SIZE, np.arange(SIZE) / SIZE)
    away = []
    for px, py in points:
        dx, dy = np.abs(x - px), np.abs(y - py)
        away.append(np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy)))
    near = np.sort(np.stack(away), 0)[:2]
    return np.exp(-(near[1] - near[0]) * count * 9.0)


def spread(field):
    return field.ravel().argsort().argsort().reshape(field.shape) / (field.size - 1)


def save(path, *channels):
    Image.fromarray((np.clip(np.stack(channels, -1), 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, optimize=True)


flame = bend(perlin(7, 2) + 0.5 * perlin(14, 5) + 0.25 * perlin(28, 11), 0.05, 4, 4)
ice = np.clip(seams(5) + 0.55 * seams(11), 0, 1)
silk = np.clip(1.0 - np.abs(bend(perlin(2, 15) + 0.5 * perlin(4, 31), 0.03, 3, 3)) * 3.2, 0, 1) ** 2
save("art/textures/passive_matter.png", spread(flame), ice, silk)

rock = np.clip(bend(seams(4), 0.03, 6, 6) + 0.4 * seams(9) + 0.25 * spread(perlin(9, 9)) - 0.1, 0, 1)
dust = np.zeros((SIZE, SIZE))
x, y = np.meshgrid(np.arange(SIZE), np.arange(SIZE))
for _ in range(150):
    px, py, r = rng.uniform(0, SIZE), rng.uniform(0, SIZE), rng.uniform(0.7, 2.4)
    dx, dy = np.abs(x - px), np.abs(y - py)
    d2 = np.minimum(dx, SIZE - dx) ** 2 + np.minimum(dy, SIZE - dy) ** 2
    dust = np.maximum(dust, np.exp(-d2 / (r * r)) * rng.uniform(0.4, 1.0))
runes = Image.new("L", (SIZE * 4, SIZE * 4))
pen = ImageDraw.Draw(runes)
cell = SIZE * 4 // 8
for line in range(2):
    for col in range(8):
        left, top = col * cell, line * SIZE * 2
        # A stem and a few strokes between the points of a 3 x 4 grid: never the same twice, always one family.
        at = lambda i, j: (left + cell * (0.28 + 0.22 * i), top + SIZE * 2 * (0.2 + 0.2 * j))
        pen.line([at(1, 0), at(1, 3)], fill=255, width=11)
        for _ in range(3):
            i, j = rng.integers(0, 3), rng.integers(0, 4)
            k = rng.integers(0, 4)
            pen.line([at(i, j), at(2 - i if i != 1 else rng.choice([0, 2]), k)], fill=255, width=9)
runes = runes.filter(ImageFilter.GaussianBlur(2)).resize((SIZE, SIZE), Image.LANCZOS)
save("art/textures/passive_marks.png", rock, dust, np.asarray(runes) / 255.0)
