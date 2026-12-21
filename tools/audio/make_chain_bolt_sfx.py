"""Makes Chain Bolt's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_chain_bolt_sfx.py
Needs numpy, scipy and ffmpeg on PATH. The six zaps rise in pitch and body, one a strike.
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, highpass, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261222)


def times(seconds):
    return np.arange(int(seconds * SR)) / SR


def noise(seconds, low, high):
    return band(RNG.standard_normal(int(seconds * SR)), low, high)


def decay(seconds, rate, attack=0.001):
    t = times(seconds)
    return np.minimum(t / attack, 1.0) * np.exp(-t * rate)


def add(track, at, sound, level=1.0):
    start = int(at * SR)
    end = min(start + len(sound), len(track))
    track[start:end] += sound[:end - start] * level


def buzz(seconds, freq, glide=0.0):
    """An electric buzz: a square-ish wave chopped by random gates."""
    t = times(seconds)
    wave = np.tanh(4.0 * np.sin(2 * np.pi * (freq * t + glide * t * t)))
    gates = np.repeat(RNG.uniform(0.15, 1.0, int(seconds * 140) + 2), SR // 140)[:len(t)]
    return highpass(wave * gates, 200)


def crackle(seconds, count, level_low=0.2, level_high=1.0):
    y = np.zeros(int(seconds * SR))
    for _ in range(count):
        click = noise(0.008, 1800, 11000) * decay(0.008, 500)
        add(y, RNG.uniform(0.0, seconds - 0.01), click, RNG.uniform(level_low, level_high))
    return y


def thump(seconds, freq, rate):
    t = times(seconds)
    body = np.sin(2 * np.pi * (freq * t - freq * 0.5 * t * t)) * decay(seconds, rate, 0.004)
    return body + lowpass(noise(seconds, 40, 500), 400) * decay(seconds, rate * 1.3) * 0.8


def charge():
    y = np.zeros(int(0.18 * SR))
    swell = np.minimum(times(0.14) / 0.14, 1.0) ** 2
    add(y, 0.0, buzz(0.14, 190, 1400) * swell, 0.6)
    add(y, 0.0, noise(0.14, 6000, 12000) * swell, 0.5)
    add(y, 0.0, crackle(0.14, 14), 0.7)
    return y


def zap(step):
    """Strike step (0 to 5): a sharp crack, higher and thicker each time."""
    share = step / 5.0
    seconds = 0.2 + 0.08 * share
    pitch = 1.0 + 0.55 * share
    y = np.zeros(int(seconds * SR))
    add(y, 0.0, highpass(noise(0.05, 900 * pitch, 9000), 700) * decay(0.05, 80), 1.2)
    add(y, 0.004, buzz(seconds - 0.01, 260 * pitch, -500) * decay(seconds - 0.01, 22), 0.5 + 0.3 * share)
    add(y, 0.01, crackle(seconds * 0.6, 8 + step * 4), 0.6)
    add(y, 0.0, thump(seconds, 90 - 20 * share, 24 - 8 * share), 0.35 + 0.55 * share + (0.4 if step == 0 else 0.0))
    return y


def repeat():
    y = np.zeros(int(0.14 * SR))
    add(y, 0.0, highpass(noise(0.03, 2500, 9000), 2000) * decay(0.03, 120), 0.8)
    add(y, 0.003, buzz(0.11, 520, -900) * decay(0.11, 35), 0.35)
    return y


def final():
    y = np.zeros(int(0.9 * SR))
    add(y, 0.0, noise(0.09, 700, 11000) * decay(0.09, 45), 1.3)
    add(y, 0.0, buzz(0.35, 170, -220) * decay(0.35, 12), 0.7)
    add(y, 0.02, thump(0.8, 68, 6), 1.5)
    add(y, 0.05, noise(0.5, 200, 2500) * decay(0.5, 9), 0.5)
    add(y, 0.08, crackle(0.45, 40), 0.6)
    return y


def tail():
    """Loose crackles dying out, the charge sucked back, one last tick."""
    y = np.zeros(int(0.7 * SR))
    add(y, 0.05, crackle(0.32, 14, 0.1, 0.5) * np.linspace(1.0, 0.3, int(0.32 * SR)), 1.0)
    rise = np.minimum(times(0.2) / 0.2, 1.0) ** 3
    add(y, 0.36, buzz(0.2, 700, -1600) * rise, 0.25)
    add(y, 0.36, noise(0.2, 3000, 9000) * rise, 0.3)
    add(y, 0.59, noise(0.012, 3000, 10000) * decay(0.012, 300), 0.9)
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("chain_charge", charge(), 0.55)
    for step in range(6):
        save(f"chain_zap_{step + 1}", zap(step), 0.6 + 0.05 * step)
    save("chain_repeat", repeat(), 0.4)
    save("chain_final", final(), 0.92)
    save("chain_tail", tail(), 0.45)


if __name__ == "__main__":
    main()
