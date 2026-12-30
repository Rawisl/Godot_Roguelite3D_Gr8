"""Makes Soul Lantern's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_soul_lantern_sfx.py
Needs numpy, scipy and ffmpeg on PATH. The souls make no ringing sound: only the lantern itself has a bell, as it
appears and as it goes. soul_ting is used by the sword draw (systems/reward/sword_draw_scene.tscn).
The effect raises the pitch of soul_in as the lantern fills.
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261231)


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


def bell(seconds, freq, rate, attack=0.004):
    """A small temple bell: a slow beat between two close tones."""
    t = times(seconds)
    y = sum(np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate * (1 + i * 0.6)) / (i + 1)
            for i, ratio in enumerate((1.0, 1.006, 2.74, 5.1)))
    return y * np.minimum(t / attack, 1.0)


def breath(seconds, low, high):
    return noise(seconds, low, high) * np.sin(np.pi * np.minimum(times(seconds) / seconds, 1.0)) ** 2


def appear():
    y = np.zeros(int(1.1 * SR))
    add(y, 0.0, breath(0.45, 300, 1800), 0.25)
    add(y, 0.3, bell(0.8, 587, 3.5), 0.7)
    add(y, 0.3, bell(0.6, 880, 5), 0.25)
    return y


def ting():
    return bell(0.4, 1318, 10)


def soul_in():
    y = np.zeros(int(0.25 * SR))
    pull = np.minimum(times(0.2) / 0.2, 1.0) ** 2.5
    add(y, 0.0, noise(0.2, 500, 3500) * pull, 0.4)
    t = times(0.2)
    add(y, 0.0, np.sin(2 * np.pi * (300 * t + 1100 * t * t)) * pull, 0.2)
    return y


def dash():
    y = breath(0.2, 900, 4200) * 0.7
    t = times(0.2)
    return y + np.sin(2 * np.pi * (700 * t - 900 * t * t)) * decay(0.2, 16, 0.03) * 0.15


def hit():
    y = np.zeros(int(0.25 * SR))
    add(y, 0.0, noise(0.04, 1500, 7000) * decay(0.04, 90, 0.001), 0.5)
    t = times(0.1)
    add(y, 0.0, np.sin(2 * np.pi * (220 * t - 600 * t * t)) * decay(0.1, 35), 0.5)
    return y


def hum():
    """A loop: the lantern's quiet ring. Every tone has whole cycles."""
    seconds = 3.0
    t = times(seconds)
    y = (np.sin(2 * np.pi * 392 * t) * 0.5 + np.sin(2 * np.pi * 588 * t) * 0.3) * (0.7 + 0.3 * np.sin(2 * np.pi * t / 1.5)) * 0.2
    y += lowpass(noise(seconds, 200, 900), 700) * 0.05
    edge = int(0.04 * SR)
    ramp = np.linspace(0.0, 1.0, edge)
    y[:edge] *= ramp
    y[-edge:] *= ramp[::-1]
    return y


def end():
    y = np.zeros(int(1.6 * SR))
    add(y, 0.0, bell(1.6, 523, 2.2), 0.6)
    add(y, 0.05, breath(0.8, 1200, 5000), 0.18)
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("soul_appear", appear(), 0.75)
    save("soul_ting", ting(), 0.4)
    save("soul_in", soul_in(), 0.24)
    save("soul_dash", dash(), 0.4)
    for variant in range(2):
        save(f"soul_hit_{variant + 1}", hit(), 0.32)
    save("soul_hum", hum(), 0.3)
    save("soul_end", end(), 0.55)


if __name__ == "__main__":
    main()
