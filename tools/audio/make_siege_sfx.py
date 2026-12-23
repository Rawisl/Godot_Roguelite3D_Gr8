"""Builds the sounds of the inferno's siege engines into audio/sfx/siege/: the stone thrower being
taken, wound, loosed and broken, its stones landing, the sappers hammering at it, and the siege
wagons rolling and ramming.

Layered the way the Inferno monsters' sounds are (make_inferno_sfx.py): recordings already in the
project for wood, rock and fire, under a low blow and dull noise.

Run from the project root: python tools/audio/make_siege_sfx.py
Needs numpy, and ffmpeg on PATH.
"""
import os
from pathlib import Path

import numpy as np

from defeat_sounds import master
from make_bulwark_sfx import RATE, ROOT, band, debris, mix, ring, sweep, times
from make_inferno_sfx import blow, creak, dull, fire, rec, rock, rumble, unit

OUT = os.path.join(ROOT, "audio", "sfx", "siege")


def wood(pitch=1.0):
    """A mallet on heavy timber."""
    return mix((rec("impactWood_light_001.wav", 0.7 * pitch, high=3500), 1.0, 0.0), (blow(1.3 * pitch, 0.45), 0.5, 0.0))


def ratchet(rng, seconds, start, end):
    """Rope and timber under strain: dull ticks coming faster or slower, start to end a second."""
    t = times(seconds)
    rate = start + (end - start) * t / seconds
    phase = np.cumsum(rate) / RATE
    ticks = np.diff(np.floor(phase), prepend=0.0) * (0.6 + 0.4 * rng.random(len(t)))
    body = np.convolve(ticks, ring(0.03, [240, 410, 650], 150))[: len(t)]
    return unit(body * np.clip(t / 0.05, 0, 1) * np.clip((seconds - t) / 0.08, 0, 1))


def build(rng):
    out = {}
    # Taking the arm: the ratchet catching. Letting go: it slipping back.
    out["take"] = mix((wood(1.0), 0.8, 0.0), (ratchet(rng, 0.22, 30, 45), 0.6, 0.04), (wood(1.2), 1.0, 0.2))
    out["leave"] = mix((wood(1.1), 1.0, 0.0), (ratchet(rng, 0.18, 40, 15), 0.5, 0.03), (wood(0.85), 0.8, 0.14))
    for i, pitch in enumerate([1.0, 0.9]):
        out["launch_%d" % (i + 1)] = mix(
            (ratchet(rng, 0.12, 120, 70), 0.45, 0.0), (blow(0.85 * pitch, 1.3), 1.0, 0.1), (wood(0.7 * pitch), 0.9, 0.1),
            (sweep(rng, 0.55, 180 * pitch, 900 * pitch, 0.25), 0.8, 0.14), (fire(pitch, 0.8, 0.5, 0.05, 0.3), 0.4, 0.16))
        out["impact_%d" % (i + 1)] = mix(
            (rec("tower_destroyed.wav", 0.8 * pitch, release=0.3), 0.9, 0.0), (blow(0.6 * pitch, 2.2), 1.0, 0.0),
            (rock(2, 0.7 * pitch), 0.9, 0.0), (fire(0.8 * pitch, 0.0, 0.9, 0.01, 0.6), 0.5, 0.03),
            (debris(rng, 0.9, 0, 200, 2000), 0.45, 0.08))
    out["wind"] = mix((ratchet(rng, 0.85, 12, 30), 1.0, 0.0), (creak(rng, 0.85, 100, 700), 0.5, 0.0))
    out["ready"] = mix((wood(1.35), 0.8, 0.0), (wood(1.0), 1.0, 0.09))
    out["break"] = mix((blow(0.7, 1.8), 1.0, 0.0), (wood(0.55), 1.0, 0.0), (rock(1, 0.9), 0.6, 0.0), (wood(0.8), 0.7, 0.14),
                       (wood(0.65), 0.6, 0.29), (ratchet(rng, 0.6, 60, 10), 0.4, 0.05),
                       (debris(rng, 1.1, 0, 200, 2200), 0.6, 0.1))
    out["mended"] = mix((wood(0.95), 0.8, 0.0), (wood(1.1), 0.8, 0.18), (ratchet(rng, 0.45, 20, 42), 0.55, 0.3),
                        (wood(0.75), 1.0, 0.78))
    for i, pitch in enumerate([1.0, 1.16]):
        out["hammer_%d" % (i + 1)] = mix((wood(1.15 * pitch), 1.0, 0.0), (rock(3, 1.5 * pitch, 0.08), 0.25, 0.0))
    # One turn of the wagon's wheels: rumble under an axle complaining.
    low = rumble(rng, 1.3, 30, 190)
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * 2.6 * times(1.3)[: len(low)])
    out["roll"] = mix((unit(low * swell), 1.0, 0.0), (ratchet(rng, 0.4, 26, 40), 0.3, 0.2), (creak(rng, 0.5, 90, 500), 0.3, 0.6),
                      (blow(0.65, 0.9), 0.5, 0.62))
    out["ram"] = mix((blow(0.55, 2.4), 1.0, 0.0), (rec("fortress_heavy_hit.wav", 1.0, release=0.2), 0.9, 0.0),
                     (wood(0.45), 0.9, 0.0), (dull(rng, 0.5, 60, 700, 9), 0.4, 0.0), (debris(rng, 0.8, 0, 200, 2000), 0.4, 0.09))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, take in build(np.random.default_rng(23)).items():
        master(Path(OUT) / (name + ".wav"), unit(band(take, 28, 7000)))
    print(len([n for n in os.listdir(OUT) if n.endswith(".wav")]), "files")


if __name__ == "__main__":
    main()
