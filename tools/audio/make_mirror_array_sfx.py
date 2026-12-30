"""Makes Mirror Array's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_mirror_array_sfx.py
Needs numpy, scipy and ffmpeg on PATH. mirror_summon ends with the shing of the beam leaving
(MirrorArraySkill.RISE_TIME); the tings are pitched up one by one by the effect.
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, highpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261228)
RISE = 0.3


def times(seconds):
    return np.arange(int(seconds * SR)) / SR


def noise(seconds, low, high):
    return band(RNG.standard_normal(int(seconds * SR)), low, high)


def decay(seconds, rate, attack=0.002):
    t = times(seconds)
    return np.minimum(t / attack, 1.0) * np.exp(-t * rate)


def add(track, at, sound, level=1.0):
    start = int(at * SR)
    end = min(start + len(sound), len(track))
    track[start:end] += sound[:end - start] * level


def glass(seconds, freq, rate, attack=0.001):
    t = times(seconds)
    y = sum(np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate * (1 + i * 0.7)) / (i + 1)
            for i, ratio in enumerate((1.0, 2.13, 3.62)))
    return y * np.minimum(t / attack, 1.0)


def summon():
    y = np.zeros(int(0.55 * SR))
    for i in range(5):
        add(y, 0.045 * i, glass(0.2, 1300 + 190 * i, 22), 0.35)
        add(y, 0.045 * i + 0.03, glass(0.1, 420, 40), 0.25)
    t = times(RISE)
    share = t / RISE
    phase = 2 * np.pi * np.cumsum(520 + 900 * share ** 2) / SR
    y[:len(t)] += np.sin(phase) * share ** 2 * 0.25 + np.sin(2 * np.pi * 110 * t) * share * 0.2
    add(y, RISE, highpass(noise(0.16, 2500, 11000), 2000) * decay(0.16, 26), 0.7)
    add(y, RISE, glass(0.2, 2900, 20), 0.35)
    return y


def ting(thick):
    y = np.zeros(int((0.2 if thick else 0.13) * SR))
    add(y, 0.0, glass(len(y) / SR, 1760, 22 if thick else 34), 0.7)
    if thick:
        add(y, 0.0, glass(0.2, 880, 18), 0.45)
        add(y, 0.0, glass(0.2, 2640, 24), 0.35)
    return y


def crack():
    y = np.zeros(int(0.75 * SR))
    at = 0.0
    gap = 0.14
    pitch = 1.0
    while at < 0.7:
        add(y, at, noise(0.012, 2200 * pitch, 9000) * decay(0.012, 350), 0.3 + at)
        add(y, at, glass(0.03, 2500 * pitch, 140), 0.2)
        at += gap * RNG.uniform(0.7, 1.2)
        gap *= 0.84
        pitch *= 1.035
    return y


def shatter(variant):
    y = np.zeros(int(0.45 * SR))
    add(y, 0.0, highpass(noise(0.09, 1500, 10000), 1200) * decay(0.09, 40), 0.9)
    for freq in (900, 1450, 2300, 3300):
        add(y, RNG.uniform(0.0, 0.02), glass(0.3, freq * (1.0 + 0.09 * variant), 17), 0.22)
    t = times(0.25)
    add(y, 0.0, np.sin(2 * np.pi * ((105 - 8 * variant) * t - 100 * t * t)) * decay(0.25, 15, 0.003), 0.9)
    for _ in range(6):
        add(y, RNG.uniform(0.08, 0.34), glass(0.05, RNG.uniform(3000, 5500), 90), 0.14)
    return y


def thud():
    """The first beat of shatter alone: the blow and its burst, no glass."""
    y = np.zeros(int(0.25 * SR))
    add(y, 0.0, highpass(noise(0.09, 1500, 10000), 1200) * decay(0.09, 40), 0.35)
    t = times(0.25)
    add(y, 0.0, np.sin(2 * np.pi * (105 * t - 100 * t * t)) * decay(0.25, 15, 0.003), 0.9)
    return y


def tail():
    y = np.zeros(int(1.0 * SR))
    for _ in range(14):
        at = 0.6 * RNG.uniform() ** 1.3
        add(y, at, glass(0.06, RNG.uniform(2400, 5200), 70), 0.25 * (1.0 - at / 0.65))
    add(y, 0.25, glass(0.75, 1175, 4.5, 0.08), 0.3)
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("mirror_summon", summon(), 0.75)
    save("mirror_ting", ting(False), 0.55)
    save("mirror_ting_back", ting(True), 0.7)
    save("mirror_crack", crack(), 0.5)
    for variant in range(3):
        save(f"mirror_shatter_{variant + 1}", shatter(variant), 0.85)
    save("mirror_thud", thud(), 0.85)
    save("mirror_tail", tail(), 0.45)


if __name__ == "__main__":
    main()
