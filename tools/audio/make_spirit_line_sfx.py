"""Makes Spirit Line's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_spirit_line_sfx.py
Needs numpy, scipy and ffmpeg on PATH. line_summon follows the picture: the fox's pylon, the far one a moment
later, then the line stretching across and the ping as it holds (SpiritLineFx.join_time).
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, highpass, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261227)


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


def crystal(seconds, freq, rate, attack=0.002):
    t = times(seconds)
    y = sum(np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate * (1 + i * 0.5)) / (i + 1)
            for i, ratio in enumerate((1.0, 2.41, 4.2)))
    return y * np.minimum(t / attack, 1.0)


def zapping(seconds, freq, glide=0.0):
    t = times(seconds)
    wave = np.tanh(3.0 * np.sin(2 * np.pi * (freq * t + glide * t * t)))
    gates = np.repeat(RNG.uniform(0.3, 1.0, int(seconds * 110) + 2), SR // 110)[:len(t)]
    return highpass(wave * gates, 250)


def pylon(pitch):
    """Stone pushing up and a crystal closing on it."""
    y = np.zeros(int(0.3 * SR))
    swell = np.sin(np.pi * np.minimum(times(0.18) / 0.18, 1.0)) ** 1.5
    add(y, 0.0, lowpass(noise(0.18, 50, 600), 500) * swell, 2.0)
    add(y, 0.05, crystal(0.2, 700 * pitch, 18), 0.3)
    add(y, 0.17, crystal(0.13, 2400 * pitch, 30), 0.35)
    return y


def summon():
    y = np.zeros(int(0.75 * SR))
    add(y, 0.0, pylon(1.0), 0.8)
    add(y, 0.07, pylon(1.19), 0.8)
    t = times(0.2)
    stretch = np.sin(2 * np.pi * (500 * t + 1600 * t * t)) + 0.4 * zapping(0.2, 300, 500)
    add(y, 0.18, stretch * np.minimum(t / 0.05, 1.0), 0.3)
    add(y, 0.38, crystal(0.35, 1975, 10), 0.6)
    return y


def hum():
    """A loop: a small electric current that swells back and forth. Every tone has whole cycles."""
    seconds = 2.0
    t = times(seconds)
    swell = 0.65 + 0.35 * np.sin(2 * np.pi * 1.0 * t)
    y = (np.sin(2 * np.pi * 220 * t) * 0.5 + np.sin(2 * np.pi * 441 * t) * 0.25) * swell * 0.2
    y += noise(seconds, 3000, 8000) * (0.5 + 0.5 * np.sin(2 * np.pi * 2.0 * t)) ** 4 * 0.1
    edge = int(0.02 * SR)
    ramp = np.linspace(0.0, 1.0, edge)
    y[:edge] *= ramp
    y[-edge:] *= ramp[::-1]
    return y


def zap():
    y = np.zeros(int(0.16 * SR))
    add(y, 0.0, highpass(noise(0.03, 1800, 9000), 1500) * decay(0.03, 110), 1.0)
    add(y, 0.003, zapping(0.14, 620, -900) * decay(0.14, 28), 0.6)
    return y


def low():
    """The runes running out: a ring sinking in pitch and level."""
    seconds = 1.2
    t = times(seconds)
    y = np.sin(2 * np.pi * (880 * t - 170 * t * t)) + 0.4 * np.sin(2 * np.pi * (1320 * t - 260 * t * t))
    return y * (1.0 - t / seconds) * np.minimum(t / 0.1, 1.0)


def snap():
    y = np.zeros(int(0.4 * SR))
    add(y, 0.0, noise(0.04, 900, 10000) * decay(0.04, 110), 1.2)
    rise = np.minimum(times(0.24) / 0.24, 1.0) ** 2
    add(y, 0.06, zapping(0.24, 900, -1600) * rise, 0.4)
    add(y, 0.06, noise(0.24, 800, 5000) * rise, 0.35)
    return y


def dissolve():
    y = np.zeros(int(0.8 * SR))
    for i in range(10):
        add(y, 0.022 * i + RNG.uniform(0.0, 0.015), crystal(0.09, RNG.uniform(1800, 4000), 55), 0.3)
    add(y, 0.28, crystal(0.5, 2637, 7, 0.02), 0.3)
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("line_summon", summon(), 0.85)
    save("line_hum", hum(), 0.3)
    save("line_zap", zap(), 0.6)
    save("line_low", low(), 0.35)
    save("line_break", snap(), 0.8)
    save("line_dissolve", dissolve(), 0.5)


if __name__ == "__main__":
    main()
