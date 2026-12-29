"""Makes Ice Lotus's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_ice_lotus_sfx.py
Needs numpy, scipy and ffmpeg on PATH. The skill itself has no bells: its layers play sword_wave.ogg (audio/skill_sfx.gd), so the
ice_layer files are not used now.
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, highpass, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261225)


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
    """An icy bell: partials out of tune with each other."""
    t = times(seconds)
    y = sum(np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate * (1 + i * 0.6)) / (i + 1)
            for i, ratio in enumerate((1.0, 2.32, 3.9, 5.7)))
    return y * np.minimum(t / attack, 1.0)


def tick(pitch, ring=0.5):
    return noise(0.012, 2500 * pitch, 9000) * decay(0.012, 380) + bell(0.012, 3200 * pitch, 150) * ring


def wind(seconds, low, high):
    swell = np.sin(np.pi * np.minimum(times(seconds) / seconds, 1.0)) ** 1.5
    return noise(seconds, low, high) * swell


def plant():
    y = np.zeros(int(0.8 * SR))
    # Crystal growing: small ticks closer and higher, a cold hum under them.
    for i in range(14):
        add(y, 0.45 * (i / 14) ** 0.8, tick(0.7 + 0.04 * i, 0.0), 0.3 + 0.02 * i)
    add(y, 0.0, wind(0.55, 500, 2500), 0.2)
    t = times(0.55)
    add(y, 0.0, np.sin(2 * np.pi * (330 * t + 140 * t * t)) * np.sin(np.pi * t / 0.55) ** 2, 0.18)
    return y


def layer(step):
    """Layer step (0 to 2) opening: a bright crack, then a short trembling ring."""
    freq = (1050, 1400, 1870)[step]
    seconds = 0.4 + 0.08 * step
    y = np.zeros(int(seconds * SR))
    add(y, 0.0, tick(0.8 + 0.15 * step), 0.9)
    tremble = 0.75 + 0.25 * np.sin(2 * np.pi * 21 * times(seconds))
    add(y, 0.01, bell(seconds - 0.01, freq, 9 - step * 1.5) * tremble[:int((seconds - 0.01) * SR)], 0.6)
    if step >= 1:
        add(y, 0.03, bell(seconds - 0.05, freq * 1.5, 11), 0.25)
    if step == 2:
        add(y, 0.02, bell(seconds - 0.05, freq * 0.5, 8), 0.45)
    return y


def full():
    y = np.zeros(int(0.45 * SR))
    t = times(0.45)
    add(y, 0.0, np.sin(2 * np.pi * 98 * t) * np.minimum(t / 0.35, 1.0) ** 2, 0.4)
    return y


def shatter(ring=0.5):
    """The burst. With ring 0 it has no bell in it: the skill's own (ice_burst)."""
    y = np.zeros(int(1.3 * SR))
    add(y, 0.0, highpass(noise(0.14, 900, 9000), 800) * decay(0.14, 28), 0.9)
    for freq in (780, 1170, 1760, 2630, 3400):
        add(y, RNG.uniform(0.0, 0.03), bell(0.55, freq, 10), 0.44 * ring)
    t = times(0.55)
    add(y, 0.0, np.sin(2 * np.pi * (80 * t - 50 * t * t)) * decay(0.55, 7, 0.004), 1.3)
    add(y, 0.0, lowpass(noise(0.3, 40, 800), 600) * decay(0.3, 12), 1.0)
    # The sweep of the wave.
    add(y, 0.03, wind(0.38, 700, 4000), 0.5)
    # Ice taking hold of the enemies: small cracks, well under the burst.
    for _ in range(7):
        add(y, RNG.uniform(0.14, 0.34), tick(RNG.uniform(0.6, 1.0), ring), 0.3)
    # Pieces landing and the cold wind dying.
    for _ in range(16):
        at = 0.45 + 0.6 * RNG.uniform() ** 1.3
        add(y, at, tick(RNG.uniform(0.9, 1.6), ring), 0.22 * (1.0 - (at - 0.45) / 0.7))
    add(y, 0.4, wind(0.85, 300, 1800), 0.2)
    return y


def crumble(ring=0.5):
    y = np.zeros(int(0.3 * SR))
    for _ in range(12):
        add(y, RNG.uniform(0.0, 0.2), tick(RNG.uniform(0.8, 1.5), ring), RNG.uniform(0.2, 0.6))
    return y


def idle():
    """A loop: a very light cold wind. It ends as quietly as it starts."""
    seconds = 4.0
    t = times(seconds)
    y = noise(seconds, 500, 1600) * (0.5 - 0.5 * np.cos(2 * np.pi * t / seconds)) * 0.1
    edge = int(0.05 * SR)
    ramp = np.linspace(0.0, 1.0, edge)
    y[:edge] *= ramp
    y[-edge:] *= ramp[::-1]
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("ice_plant", plant(), 0.34)
    for step in range(3):
        save(f"ice_layer_{step + 1}", layer(step), 0.6 + 0.08 * step)
    save("ice_full", full(), 0.27)
    save("ice_burst", shatter(0.0), 0.95)
    save("ice_flake", crumble(0.0), 0.29)
    # Not the skill's: the dark point and the cave play these two.
    save("ice_shatter", shatter(), 0.95)
    save("ice_crumble", crumble(), 0.4)
    save("ice_idle", idle(), 0.16)


if __name__ == "__main__":
    main()
