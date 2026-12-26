"""Render the parry of the Riposte card: two blades that meet with a short, low ring, soft enough to hear often.

Usage: python tools/audio/make_parry_sfx.py audio/sfx/combat
"""
import sys
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

RATE = 44100
LENGTH = 0.5
# One blade's modes: frequency, level, decay in seconds. Each rings as a close pair, which gives steel its shimmer.
MODES = (
    (620, 0.50, 0.07), (1010, 0.52, 0.12), (1480, 0.42, 0.14), (2050, 0.28, 0.11), (2720, 0.16, 0.08),
    (3500, 0.07, 0.05),
)


def band(signal, low, high):
    return sosfilt(butter(2, [low, high], "bandpass", fs=RATE, output="sos"), signal)


def blade(rng, t, pitch):
    ring = np.zeros_like(t)
    for hz, level, decay in MODES:
        hz = hz * pitch * rng.uniform(0.992, 1.008)
        for beat, share in ((1.0, 0.6), (1.0 + rng.uniform(0.0012, 0.0028), 0.4)):
            ring += level * share * np.exp(-t / decay) * np.sin(2 * np.pi * hz * beat * t + rng.uniform(0, 2 * np.pi))
    return ring


def parry(take):
    rng = np.random.default_rng(700 + take)
    t = np.arange(int(RATE * LENGTH)) / RATE
    pitch = (1.0, 1.07)[take - 1]
    noise = rng.standard_normal(len(t))
    crack = band(noise, 900, 3800) * np.exp(-t / 0.007) * 0.9
    weight = np.sin(2 * np.pi * (210 * t + 1.6 * (1 - np.exp(-t / 0.012)))) * np.exp(-t / 0.035) * 1.1
    # The edges grind along each other for a moment after the blow.
    slide = band(noise, 1800, 4200) * np.exp(-((t - 0.06) / 0.035) ** 2) * 0.12
    out = blade(rng, t, pitch) + 0.6 * blade(rng, t, pitch * 1.19) + crack + weight + slide
    out = sosfilt(butter(4, 4500, "lowpass", fs=RATE, output="sos"), np.tanh(out * 0.9))
    out = out * np.minimum(1, t / 0.002) * np.minimum(1, (LENGTH - t) / 0.08)
    return (out / np.abs(out).max() * 0.8 * 32767).astype(np.int16)


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    for take in (1, 2):
        wavfile.write(folder / f"parry_clash_{take}.wav", RATE, parry(take))
