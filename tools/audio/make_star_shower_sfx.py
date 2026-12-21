"""Makes Star Shower's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_star_shower_sfx.py
Needs numpy, scipy and ffmpeg on PATH. star_cast lasts over the marking (StarShowerSkill: thirty marks a tenth
of a second apart); star_final_fall lasts the fall of one star (FALL_TIME).
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261229)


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


def bell(seconds, freq, rate, attack=0.002):
    """A clear heavenly bell."""
    t = times(seconds)
    y = sum(np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate * (1 + i * 0.5)) / (i + 1) ** 1.2
            for i, ratio in enumerate((1.0, 2.0, 3.01, 5.03)))
    return y * np.minimum(t / attack, 1.0)


def cast():
    seconds = 3.2
    y = np.zeros(int(seconds * SR))
    add(y, 0.0, bell(1.4, 784, 2.5, 0.01), 0.6)
    add(y, 0.04, bell(1.3, 1175, 3, 0.02), 0.35)
    t = times(1.0)
    add(y, 0.0, np.sin(2 * np.pi * 70 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t)) * np.sin(np.pi * t / 1.0), 0.35)
    # The wind of the falling stars, under everything, and its thin high note.
    t = times(seconds)
    swell = np.minimum(t / 0.8, 1.0) * np.minimum((seconds - t) / 0.4, 1.0)
    y += noise(seconds, 900, 3500) * swell * (0.6 + 0.4 * np.sin(2 * np.pi * 5 * t)) * 0.12
    y += np.sin(2 * np.pi * (1800 * t + 60 * t * t)) * swell * 0.02
    return y


def mark():
    return bell(0.18, 2093, 24)


def hit(variant):
    y = np.zeros(int(0.4 * SR))
    t = times(0.2)
    add(y, 0.0, np.sin(2 * np.pi * (120 * t - 220 * t * t)) * decay(0.2, 20, 0.003), 0.8)
    add(y, 0.0, noise(0.08, 1500, 8000) * decay(0.08, 50), 0.45)
    add(y, 0.005, bell(0.35, (988, 1109, 1319)[variant], 13), 0.45)
    whoom = np.sin(np.pi * np.minimum(times(0.25) / 0.25, 1.0) ** 0.6) ** 1.5
    add(y, 0.02, lowpass(noise(0.25, 80, 900), 800) * whoom, 0.6)
    return y


def final_fall():
    seconds = 0.36
    t = times(seconds)
    share = t / seconds
    phase = 2 * np.pi * np.cumsum(2400 - 1700 * share ** 2) / SR
    return noise(seconds, 400, 4000) * share ** 2 * 0.8 + np.sin(phase) * share ** 1.5 * 0.4


def final():
    y = np.zeros(int(1.8 * SR))
    t = times(0.9)
    add(y, 0.0, np.sin(2 * np.pi * (72 * t - 25 * t * t)) * decay(0.9, 4.5, 0.004), 1.5)
    add(y, 0.0, lowpass(noise(0.5, 40, 900), 700) * decay(0.5, 8), 1.1)
    add(y, 0.0, noise(0.15, 1500, 9000) * decay(0.15, 25), 0.7)
    add(y, 0.01, bell(1.6, 784, 2.2), 0.6)
    add(y, 0.03, bell(1.5, 1175, 2.6), 0.35)
    add(y, 0.05, bell(1.4, 1568, 3), 0.25)
    for _ in range(22):
        at = 0.35 + 1.2 * RNG.uniform() ** 1.3
        add(y, at, bell(0.07, RNG.uniform(2600, 5200), 70), 0.14 * (1.0 - (at - 0.35) / 1.3))
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("star_cast", cast(), 0.65)
    save("star_mark", mark(), 0.5)
    for variant in range(3):
        save(f"star_hit_{variant + 1}", hit(variant), 0.7)
    save("star_final_fall", final_fall(), 0.6)
    save("star_final", final(), 0.95)


if __name__ == "__main__":
    main()
