"""Makes After Image's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_after_image_sfx.py
Needs numpy, scipy and ffmpeg on PATH. after_charge lasts the half second from the dash to the burst
(AfterImageSkill.BURST_DELAY). The crystal tones are kept soft, so it does not sound like window glass.
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261223)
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


def crystal(seconds, freq, rate):
    """A soft crystal tone: partials a little out of tune with each other."""
    t = times(seconds)
    y = sum(np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate * (1 + i * 0.5)) / (i + 1)
            for i, ratio in enumerate((1.0, 2.76, 5.4)))
    return y * np.minimum(t / 0.002, 1.0)


def crack(pitch):
    y = noise(0.014, 1800 * pitch, 7000) * decay(0.014, 350)
    y[:int(0.012 * SR)] += crystal(0.012, 2600 * pitch, 200) * 0.5
    return y


def charge():
    y = np.zeros(int(DELAY * SR))
    # The air drawn back to the spot, then the tiny chime.
    pull = np.minimum(times(0.14) / 0.14, 1.0) ** 2.5
    add(y, 0.0, noise(0.14, 400, 3000) * pull, 0.55)
    add(y, 0.11, crystal(0.3, 2100, 14), 0.18)
    # Cracks, closer together as the burst nears.
    at = 0.1
    gap = 0.1
    while at < DELAY - 0.02:
        add(y, at, crack(RNG.uniform(0.8, 1.3)), RNG.uniform(0.35, 0.6) + at)
        at += gap * RNG.uniform(0.7, 1.2)
        gap *= 0.8
    # A thin, trembling high tone that swells.
    t = times(DELAY)
    tremble = 0.75 + 0.25 * np.sin(2 * np.pi * 17 * t)
    y += np.sin(2 * np.pi * (1500 * t + 500 * t * t)) * tremble * (t / DELAY) ** 2 * 0.14
    return y


def burst(glass=1.0):
    """With glass 0 it is the thud and the woom alone: the smoke shell of the Dan Khoi tower card."""
    y = np.zeros(int(0.95 * SR))
    add(y, 0.0, lowpass(noise(0.1, 1200, 6500), 6000) * decay(0.1, 40), 0.7)
    for freq in (980, 1470, 2210, 3050):
        add(y, RNG.uniform(0.0, 0.025), crystal(0.45, freq, 11), 0.22 * glass)
    t = times(0.4)
    add(y, 0.0, np.sin(2 * np.pi * (95 * t - 70 * t * t)) * decay(0.4, 10, 0.004), 1.2)
    # The woom of the wave running out.
    woom = np.sin(np.pi * np.minimum(times(0.34) / 0.34, 1.0)) ** 1.5
    add(y, 0.02, (lowpass(noise(0.34, 60, 500), 420) * 2.0
                  + np.sin(2 * np.pi * (70 * times(0.34) + 90 * times(0.34) ** 2)) * 0.6) * woom, 0.55)
    # Tiny pieces tinkling away.
    for i in range(14):
        at = 0.2 + 0.7 * RNG.uniform() ** 1.3
        add(y, at, crystal(0.08, RNG.uniform(2600, 5200), 60), 0.16 * glass * (1.0 - (at - 0.2) / 0.75))
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("after_charge", charge(), 0.6)
    save("after_burst", burst(), 0.9)
    save("../combat/smoke_burst", burst(0.0)[:int(0.55 * SR)], 0.86)


if __name__ == "__main__":
    main()
