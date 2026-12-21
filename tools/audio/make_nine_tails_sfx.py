"""Makes Nine Tails' sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_nine_tails_sfx.py
Needs numpy, scipy and ffmpeg on PATH. tails_cast has nine little ignitions spaced as the tails open
(NineTailsFx.open_gap). Launches and hits are kept small: there are nine a second.
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261230)
OPEN_GAP = 0.03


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


def swell(seconds, power=1.5):
    return np.sin(np.pi * np.minimum(times(seconds) / seconds, 1.0)) ** power


def crackle(seconds, count, low=0.1, high=0.6):
    y = np.zeros(int(seconds * SR))
    for _ in range(count):
        add(y, RNG.uniform(0.0, seconds - 0.012), noise(0.008, 1200, 7000) * decay(0.008, 450, 0.001), RNG.uniform(low, high))
    return y


def cast():
    y = np.zeros(int(1.0 * SR))
    t = times(0.8)
    add(y, 0.0, (np.sin(2 * np.pi * 82 * t) + 0.5 * np.sin(2 * np.pi * 123.5 * t)) * swell(0.8), 0.45)
    add(y, 0.0, np.sin(2 * np.pi * (330 * t + 60 * t * t)) * swell(0.8), 0.14)
    for i in range(9):
        puff = lowpass(noise(0.12, 200, 3000), 1500 + 180 * i) * decay(0.12, 28, 0.012)
        add(y, OPEN_GAP * i + RNG.uniform(0.0, 0.008), puff, 0.8)
    add(y, 0.2, crackle(0.75, 36) * np.linspace(0.2, 1.0, int(0.75 * SR)), 0.7)
    return y


def launch(variant):
    seconds = 0.24
    t = times(seconds)
    y = np.zeros(int(seconds * SR))
    add(y, 0.0, lowpass(noise(seconds, 250, 5000), 2600 + 500 * variant) * decay(seconds, 17, 0.012), 1.0)
    # The flight: a short note that bends up and away.
    pitch = 300 + 60 * variant
    add(y, 0.0, np.sin(2 * np.pi * (pitch * t + 700 * t * t - 2200 * t ** 3)) * decay(seconds, 14, 0.02), 0.18)
    return y


def hit(variant):
    y = np.zeros(int(0.2 * SR))
    t = times(0.12)
    add(y, 0.0, np.sin(2 * np.pi * ((150 + 18 * variant) * t - 350 * t * t)) * decay(0.12, 30), 0.8)
    add(y, 0.0, noise(0.07, 600, 5000) * decay(0.07, 55, 0.001), 0.8)
    add(y, 0.02, crackle(0.15, 7), 0.6)
    return y


def burn():
    """A loop: a low soft flame with a few pops. It ends as quietly as it starts."""
    seconds = 2.0
    y = lowpass(noise(seconds, 80, 900), 700) * (0.7 + 0.3 * np.sin(2 * np.pi * 3.0 * times(seconds))) * 0.25
    add(y, 0.05, crackle(1.9, 30, 0.05, 0.3), 1.0)
    edge = int(0.03 * SR)
    ramp = np.linspace(0.0, 1.0, edge)
    y[:edge] *= ramp
    y[-edge:] *= ramp[::-1]
    return y


def end():
    y = np.zeros(int(0.9 * SR))
    fall = np.linspace(1.0, 0.0, int(0.6 * SR))
    add(y, 0.0, lowpass(noise(0.6, 100, 2000), 1200) * fall, 0.4)
    add(y, 0.0, crackle(0.6, 22) * fall, 0.6)
    t = times(0.55)
    add(y, 0.3, (np.sin(2 * np.pi * 660 * t) + 0.4 * np.sin(2 * np.pi * 990 * t)) * decay(0.55, 6, 0.03), 0.18)
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("tails_cast", cast(), 0.8)
    for variant in range(3):
        save(f"tails_launch_{variant + 1}", launch(variant), 0.55)
        save(f"tails_hit_{variant + 1}", hit(variant), 0.65)
    save("tails_burn", burn(), 0.35)
    save("tails_end", end(), 0.45)


if __name__ == "__main__":
    main()
