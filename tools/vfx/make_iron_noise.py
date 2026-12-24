"""Makes art/textures/iron_noise.png, what the Chained Dragon's smoke, fire, dust and rust are broken up with.

Usage: python tools/vfx/make_iron_noise.py
Needs numpy and Pillow. 256 x 256, tiles both ways. R: soft clouds. G: wisps, bright ridges between dark hollows. B: long
streaks along U. A: fine grain.
"""

from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 256
RNG = np.random.default_rng(20261224)


def field(power, squeeze=(1.0, 1.0), low=1.0):
    """Noise that tiles: white noise with its high tones weakened by a power."""
    fy, fx = np.meshgrid(np.fft.fftfreq(SIZE) * SIZE, np.fft.fftfreq(SIZE) * SIZE, indexing="ij")
    far = np.hypot(fx * squeeze[0], fy * squeeze[1])
    gain = np.where(far < low, 0.0, np.maximum(far, 1e-6) ** -power)
    y = np.fft.ifft2(np.fft.fft2(RNG.standard_normal((SIZE, SIZE))) * gain).real
    return y / np.std(y)


def even(y):
    """Every grey as often as any other, so that a threshold cuts away as much as it says."""
    order = np.argsort(np.argsort(y.ravel()))
    return (order / (y.size - 1)).reshape(y.shape)


def main():
    clouds = even(field(1.55, low=2.0))
    wisps = even(-np.abs(field(1.5, low=3.0)) + 0.35 * -np.abs(field(1.3, low=8.0)))
    streaks = even(field(1.1, (5.0, 0.55), 2.0))
    grain = even(field(0.55, low=12.0))
    out = Path(__file__).resolve().parents[2] / "art" / "textures" / "iron_noise.png"
    Image.fromarray((np.dstack([clouds, wisps, streaks, grain]) * 255).astype(np.uint8), "RGBA").save(out)
    print(out, out.stat().st_size)


if __name__ == "__main__":
    main()
