"""Makes Blood Pact's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_blood_pact_sfx.py
Needs numpy, scipy and ffmpeg on PATH. pact_pay lasts the wind-up (BloodPactSkill.BURST_DELAY).
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261226)
DELAY = 0.5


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


def metal(seconds, freq, rate, attack=0.002):
    """A golden, glassy ring."""
    t = times(seconds)
    y = sum(np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate * (1 + i * 0.4)) / (i + 1)
            for i, ratio in enumerate((1.0, 1.5, 2.67, 4.1)))
    return y * np.minimum(t / attack, 1.0)


def crack(pitch, seconds=0.05):
    return noise(seconds, 700 * pitch, 6000) * decay(seconds, 90) + noise(seconds, 100, 600) * decay(seconds, 60) * 0.8


def pay():
    y = np.zeros(int((DELAY + 0.05) * SR))
    t = times(0.22)
    # The life drawn out: a low pull, falling.
    add(y, 0.0, np.sin(2 * np.pi * (170 * t - 190 * t * t)) * np.sin(np.pi * t / 0.22) ** 2, 0.7)
    add(y, 0.0, metal(0.35, 660, 9, 0.05), 0.2)
    # Pouring down: many small shimmers one after another.
    for i in range(14):
        add(y, 0.05 + 0.022 * i, metal(0.07, 1500 + 90 * i + RNG.uniform(-60, 60), 50), 0.1)
    # The runes turning and the pull into the middle, rising.
    t = times(DELAY)
    share = t / DELAY
    phase = 2 * np.pi * np.cumsum(80 + 170 * share ** 2) / SR
    y[:len(t)] += (np.sin(phase) + 0.5 * np.sin(2 * phase)) * (0.08 + 0.35 * share ** 2) * (0.7 + 0.3 * np.sin(2 * np.pi * 14 * t))
    suck = np.minimum(times(0.16) / 0.16, 1.0) ** 3
    add(y, DELAY - 0.16, noise(0.16, 500, 4000) * suck, 0.55)
    return y


def burst():
    y = np.zeros(int(0.7 * SR))
    t = times(0.5)
    add(y, 0.0, np.sin(2 * np.pi * (75 * t - 40 * t * t)) * decay(0.5, 8, 0.004), 1.3)
    add(y, 0.0, lowpass(noise(0.3, 40, 900), 700) * decay(0.3, 13), 1.0)
    # The ground splitting and the crystals coming up one after another.
    for i in range(9):
        at = 0.02 * i + RNG.uniform(0.0, 0.012)
        add(y, at, crack(0.8 + 0.08 * i), 0.7)
        add(y, at + 0.005, metal(0.14, 900 + 130 * i, 26), 0.14)
    return y


def full():
    y = np.zeros(int(0.5 * SR))
    add(y, 0.0, metal(0.5, 1046, 6, 0.008), 0.6)
    add(y, 0.0, metal(0.5, 1568, 7, 0.01), 0.35)
    return y


def shatter():
    y = np.zeros(int(0.9 * SR))
    add(y, 0.0, noise(0.1, 1000, 8000) * decay(0.1, 35), 0.8)
    for freq in (820, 1230, 1960, 2780):
        add(y, RNG.uniform(0.0, 0.03), metal(0.35, freq, 13), 0.2)
    t = times(0.35)
    add(y, 0.0, np.sin(2 * np.pi * (65 * t - 45 * t * t)) * decay(0.35, 11, 0.004), 1.0)
    for _ in range(18):
        at = 0.15 + 0.5 * RNG.uniform() ** 1.3
        add(y, at, metal(0.05, RNG.uniform(2000, 4600), 90), 0.18 * (1.0 - (at - 0.15) / 0.6))
    dust = np.sin(np.pi * np.minimum(times(0.4) / 0.4, 1.0)) ** 1.5
    add(y, 0.45, noise(0.4, 2500, 8000) * dust, 0.12)
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("pact_pay", pay(), 0.7)
    save("pact_burst", burst(), 0.92)
    save("pact_full", full(), 0.55)
    save("pact_shatter", shatter(), 0.85)


if __name__ == "__main__":
    main()
