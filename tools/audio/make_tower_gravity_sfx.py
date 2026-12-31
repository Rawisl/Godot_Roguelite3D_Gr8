"""Makes the pull of the Phao Trong Truong card, audio/sfx/combat/gravity_pull.ogg: synthesized with numpy, no
recordings.

Usage: python tools/audio/make_tower_gravity_sfx.py
Needs numpy, scipy and ffmpeg on PATH. It lasts the field (field_time of data/skills/tower_gravity.tres, 1.5 s): air
drawn in, slowly and then faster, that is swallowed with a soft low thud as the field shuts.
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "combat"
RNG = np.random.default_rng(20261229)
FIELD = 1.5
## When the air is swallowed, a little before the field is gone.
SHUT = 1.36


def pull():
    y = np.zeros(int(FIELD * SR))
    n = int(SHUT * SR)
    t = np.arange(n) / SR
    share = t / SHUT
    # Air through a narrowing throat: bands of noise passed one to the next, from low to high.
    centres = np.geomspace(220, 1900, 9)
    place = share ** 1.6 * (len(centres) - 1)
    air = np.zeros(n)
    for i, centre in enumerate(centres):
        part = band(RNG.standard_normal(n), centre * 0.75, centre * 1.3)
        part /= np.std(part)
        air += part * np.exp(-((place - i) / 0.9) ** 2)
    swell = (0.22 + 0.78 * share ** 2.2) * np.minimum(t / 0.08, 1.0) * np.minimum((SHUT - t) / 0.025, 1.0)
    flutter = 1.0 - 0.18 * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(6 + 12 * share) / SR))
    y[:n] += air * swell * flutter * 0.3
    # The weight of the field, a low tone that rises with the pull.
    y[:n] += np.sin(2 * np.pi * np.cumsum(58 + 50 * share ** 2) / SR) * swell * 0.35
    # Swallowed.
    m = len(y) - n
    k = np.arange(m) / SR
    y[n:] += np.sin(2 * np.pi * (120 * k - 260 * k * k)) * np.exp(-k * 26) * np.minimum(k / 0.003, 1.0) * 0.8
    y[n:] += lowpass(RNG.standard_normal(m), 500) * np.exp(-k * 45) * 0.5
    y[-200:] *= np.linspace(1.0, 0.0, 200)
    return y


if __name__ == "__main__":
    sound = pull()
    export_ogg(sound / np.max(np.abs(sound)) * 0.8, str(OUT / "gravity_pull.ogg"), 5)
