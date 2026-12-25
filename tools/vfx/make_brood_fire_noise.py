"""Builds art/textures/brood_fire_noise.png, the one texture all of the Brood Queen's fire is torn with. It joins onto itself.

R: clouds, for the body of a flame and for smoke. G: how far a place is from the nearest crack (0 on it), for burning
ground and scales. B: fine wisps drawn out along V, for strokes and streams. Run from the project root.
"""
import numpy as np
from PIL import Image

SIZE = 256
rng = np.random.default_rng(7)


def clouds(cells, octaves=5, gain=0.55):
    out, amp, total = np.zeros((SIZE, SIZE)), 1.0, 0.0
    for o in range(octaves):
        n = [c * 2 ** o for c in cells]
        a = rng.uniform(0, 2 * np.pi, (n[1], n[0]))
        y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
        x, y = x * n[0], y * n[1]
        i, j = x.astype(int), y.astype(int)
        u, v = x - i, y - j
        dot = lambda di, dj: np.cos(a[(j + dj) % n[1], (i + di) % n[0]]) * (u - di) + np.sin(a[(j + dj) % n[1], (i + di) % n[0]]) * (v - dj)
        s, t = u * u * u * (u * (u * 6 - 15) + 10), v * v * v * (v * (v * 6 - 15) + 10)
        out += amp * ((dot(0, 0) * (1 - s) + dot(1, 0) * s) * (1 - t) + (dot(0, 1) * (1 - s) + dot(1, 1) * s) * t)
        total += amp
        amp *= gain
    return out


def spread(a):
    """Every brightness as often as any other: what is torn at half goes away by half."""
    order = a.ravel().argsort().argsort().reshape(a.shape)
    return order / (a.size - 1)


def cracks(count):
    spots = rng.uniform(0, 1, (count, 2))
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    # Bent, so that no crack runs straight.
    x, y = x + 0.035 * clouds((5, 5), 4), y + 0.035 * clouds((5, 5), 4)
    gaps = []
    for p in spots:
        dx, dy = np.abs(x - p[0]) % 1.0, np.abs(y - p[1]) % 1.0
        gaps.append(np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy)))
    gaps = np.sort(np.array(gaps), axis=0)
    return np.clip((gaps[1] - gaps[0]) * np.sqrt(count) * 0.9, 0, 1)


picture = np.stack([spread(clouds((4, 4))), cracks(42), spread(clouds((14, 3), 4, 0.6))], axis=-1)
Image.fromarray((picture * 255).round().astype(np.uint8)).save("art/textures/brood_fire_noise.png", optimize=True)
