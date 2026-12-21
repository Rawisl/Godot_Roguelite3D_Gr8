"""Makes Moon Beat's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_moon_beat_sfx.py
Needs numpy, scipy and ffmpeg on PATH. moon_beat lasts one beat (MoonBeatSkill.BEAT_TIME) and its tone rises
up to the moment the ring reaches the line, so the press can be heard coming.
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261224)
BEAT = 0.8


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


def chime(seconds, freq, rate):
    """A small glass bell."""
    t = times(seconds)
    y = sum(np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate * (1 + i * 0.7)) / (i + 1) ** 1.3
            for i, ratio in enumerate((1.0, 2.01, 3.03, 4.2)))
    return y * np.minimum(t / 0.002, 1.0)


def knock(seconds, freq):
    t = times(seconds)
    return np.sin(2 * np.pi * (freq * t - freq * t * t)) * decay(seconds, 24, 0.003)


def beat():
    y = np.zeros(int(BEAT * SR))
    add(y, 0.0, knock(0.2, 130), 0.9)
    t = times(BEAT)
    share = t / BEAT
    # A faint tone held through the beat, climbing faster near the line.
    freq = 330 * (1.0 + 0.5 * share ** 3)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    tone = np.sin(phase) + 0.35 * np.sin(2 * phase)
    swell = 0.04 + 0.2 * share ** 2
    fade = np.minimum((BEAT - t) / 0.05, 1.0)
    y += tone * swell * fade * np.minimum(t / 0.03, 1.0)
    return y


def cast():
    y = beat()
    add(y, 0.0, chime(0.7, 1175, 6), 0.5)
    return y


def mark():
    """The moment the ring is on the line."""
    y = np.zeros(int(0.2 * SR))
    add(y, 0.0, chime(0.2, 880, 22), 0.6)
    add(y, 0.0, noise(0.02, 3000, 8000) * decay(0.02, 200), 0.3)
    return y


def whoom(seconds, low, high):
    swell = np.sin(np.pi * np.minimum(times(seconds) / seconds, 1.0) ** 0.6) ** 1.5
    return lowpass(noise(seconds, low, high), high) * swell


def hit():
    y = np.zeros(int(0.75 * SR))
    add(y, 0.0, chime(0.7, 1760, 7), 0.8)
    add(y, 0.0, chime(0.5, 2637, 10), 0.35)
    add(y, 0.01, whoom(0.34, 90, 1400), 1.1)
    add(y, 0.01, knock(0.3, 85), 0.8)
    add(y, 0.12, chime(0.6, 3520, 6) * np.minimum(times(0.6) / 0.15, 1.0), 0.18)
    return y


def miss():
    y = np.zeros(int(0.4 * SR))
    t = times(0.28)
    add(y, 0.0, np.sin(2 * np.pi * (392 * t - 260 * t * t)) * decay(0.28, 14, 0.006), 0.8)
    add(y, 0.02, whoom(0.26, 80, 700), 0.6)
    return y


def end():
    y = np.zeros(int(0.8 * SR))
    for i, freq in enumerate((1175, 1568, 2349)):
        add(y, 0.09 * i, chime(0.55, freq, 8), 0.45 + 0.1 * i)
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("moon_cast", cast(), 0.75)
    save("moon_beat", beat(), 0.6)
    save("moon_mark", mark(), 0.55)
    save("moon_hit", hit(), 0.9)
    save("moon_miss", miss(), 0.5)
    save("moon_end", end(), 0.6)


if __name__ == "__main__":
    main()
