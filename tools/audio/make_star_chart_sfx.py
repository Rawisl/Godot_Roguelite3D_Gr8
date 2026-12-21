"""Makes Star Chart's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_star_chart_sfx.py
Needs numpy, scipy and ffmpeg on PATH. chart_cast lasts the wait before the burst
(StarChartSkill.BURST_DELAY), a note for each line drawn (StarChartFx.spoke_gap).
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20270102)
DELAY = 0.6
SPOKE_GAP = 0.07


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


def glass(seconds, freq, rate, attack=0.002):
    """A clear tone with the thin partials of a star."""
    t = times(seconds)
    y = sum(np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate * (1 + i * 0.5)) / (i + 1) ** 1.3
            for i, ratio in enumerate((1.0, 2.0, 2.99, 4.97)))
    return y * np.minimum(t / attack, 1.0)


def place():
    y = np.zeros(int(0.5 * SR))
    add(y, 0.0, noise(0.02, 2000, 8000) * decay(0.02, 200), 0.4)
    add(y, 0.0, glass(0.45, 1568, 9), 0.6)
    add(y, 0.06, glass(0.4, 2349, 11), 0.3)
    return y


def cast():
    y = np.zeros(int((DELAY + 0.05) * SR))
    add(y, 0.0, glass(DELAY, 784, 4), 0.35)
    for i, freq in enumerate((1047, 1175, 1319, 1568, 1760)):
        add(y, SPOKE_GAP * i, glass(0.2, freq, 16), 0.3)
    t = times(DELAY)
    share = t / DELAY
    phase = 2 * np.pi * np.cumsum(200 + 700 * share ** 2) / SR
    y[:len(t)] += np.sin(phase) * share ** 2 * 0.3 + noise(DELAY, 3000, 9000) * share ** 3 * 0.25
    return y


def burst():
    y = np.zeros(int(1.4 * SR))
    t = times(0.5)
    add(y, 0.0, np.sin(2 * np.pi * (85 * t - 55 * t * t)) * decay(0.5, 7, 0.004), 1.3)
    add(y, 0.0, lowpass(noise(0.2, 60, 1500), 1200) * decay(0.2, 18), 0.8)
    # The light running along the lines.
    for i, freq in enumerate((1568, 1976, 2349, 2637, 3136, 3951)):
        add(y, 0.022 * i, glass(0.5, freq, 9), 0.2)
    add(y, 0.1, glass(1.2, 784, 3, 0.05), 0.25)
    add(y, 0.1, glass(1.2, 1175, 3.4, 0.08), 0.15)
    return y


def stun_end():
    y = np.zeros(int(0.3 * SR))
    for _ in range(9):
        add(y, RNG.uniform(0.0, 0.14), glass(0.08, RNG.uniform(2200, 4800), 60), 0.3)
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("chart_place", place(), 0.5)
    save("chart_cast", cast(), 0.75)
    save("chart_burst", burst(), 0.95)
    save("chart_stun_end", stun_end(), 0.4)


if __name__ == "__main__":
    main()
