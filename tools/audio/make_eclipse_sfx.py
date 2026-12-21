"""Makes Eclipse's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_eclipse_sfx.py
Needs numpy, scipy and ffmpeg on PATH. eclipse_close lasts the closing (EclipseSkill.CLOSE_TIME) and is
stopped at the hold, so the burst comes out of silence.
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20270101)
CLOSE = 1.0


def times(seconds):
    return np.arange(int(seconds * SR)) / SR


def noise(seconds, low, high):
    return band(RNG.standard_normal(int(seconds * SR)), low, high)


def decay(seconds, rate, attack=0.003):
    t = times(seconds)
    return np.minimum(t / attack, 1.0) * np.exp(-t * rate)


def add(track, at, sound, level=1.0):
    start = int(at * SR)
    end = min(start + len(sound), len(track))
    track[start:end] += sound[:end - start] * level


def sweep(seconds, start, end, power=1.0):
    share = times(seconds) / seconds
    return np.sin(2 * np.pi * np.cumsum(start + (end - start) * share ** power) / SR)


def close():
    t = times(CLOSE)
    share = t / CLOSE
    y = (np.sin(2 * np.pi * 55 * t) + 0.5 * np.sin(2 * np.pi * 82.5 * t)) * (0.25 + 0.55 * share) * np.minimum(t / 0.1, 1.0)
    y += noise(CLOSE, 200, 2500) * share ** 3 * 0.8
    y += sweep(CLOSE, 180, 900, 2.5) * share ** 2 * 0.3
    y += sweep(CLOSE, 1400, 2600, 2.0) * share ** 3 * 0.1
    return y


def burst():
    y = np.zeros(int(1.8 * SR))
    add(y, 0.0, sweep(0.8, 90, 32, 0.5) * decay(0.8, 4.5, 0.004), 1.6)
    add(y, 0.0, lowpass(noise(0.5, 40, 1200), 900) * decay(0.5, 7), 1.2)
    add(y, 0.0, noise(0.12, 1500, 9000) * decay(0.12, 30), 0.7)
    # The wave going out.
    wave = np.sin(np.pi * np.minimum(times(0.5) / 0.5, 1.0) ** 0.6) ** 1.5
    add(y, 0.02, noise(0.5, 300, 4000) * wave, 0.6)
    t = times(1.4)
    add(y, 0.1, (np.sin(2 * np.pi * 98 * t) + 0.5 * np.sin(2 * np.pi * 147 * t)) * decay(1.4, 2.4, 0.15), 0.3)
    for _ in range(40):
        at = 0.45 + 1.1 * RNG.uniform() ** 1.4
        add(y, at, noise(0.01, 2000, 9000) * decay(0.01, 350, 0.001), 0.2 * (1.0 - (at - 0.45) / 1.2))
    return y


def hit():
    return noise(0.09, 700, 6000) * decay(0.09, 45, 0.001) + sweep(0.09, 700, 250) * decay(0.09, 40) * 0.5


def charged():
    """The energy taken in and the ward closing: a short rising glow and a soft bell."""
    # Over well before the burst, so the burst comes out of silence.
    y = np.zeros(int(0.27 * SR))
    rise = np.minimum(times(0.14) / 0.14, 1.0) ** 2
    add(y, 0.0, sweep(0.14, 400, 1200) * rise, 0.4)
    add(y, 0.0, noise(0.14, 2000, 7000) * rise, 0.2)
    add(y, 0.13, sweep(0.14, 880, 880) * decay(0.14, 24), 0.5)
    add(y, 0.13, sweep(0.14, 1320, 1320) * decay(0.14, 28), 0.3)
    return y


def ward_hit():
    return (sweep(0.18, 1400, 700) * decay(0.18, 20) * 0.6 + noise(0.18, 2500, 8000) * decay(0.18, 45, 0.001) * 0.4
            + sweep(0.18, 190, 110) * decay(0.18, 18) * 0.5)


def ward_end():
    y = np.zeros(int(0.45 * SR))
    for _ in range(14):
        add(y, RNG.uniform(0.0, 0.22), sweep(0.07, *([RNG.uniform(1800, 4200)] * 2)) * decay(0.07, 55), 0.3)
    add(y, 0.0, sweep(0.4, 660, 220) * decay(0.4, 8), 0.3)
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("eclipse_close", close(), 0.8)
    save("eclipse_burst", burst(), 0.97)
    save("eclipse_hit", hit(), 0.45)
    save("eclipse_charged", charged(), 0.6)
    save("eclipse_ward_hit", ward_hit(), 0.55)
    save("eclipse_ward_end", ward_end(), 0.45)


if __name__ == "__main__":
    main()
