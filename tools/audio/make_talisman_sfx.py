"""Makes Spirit Talisman's sounds in audio/sfx/skills/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_talisman_sfx.py
Needs numpy, scipy and ffmpeg on PATH. The paper snaps of talisman_summon are spaced as the talismans
appear in art/vfx/spirit_talisman_fx.gd (appear_gap).
"""

from pathlib import Path

import numpy as np

from sfx_synth import SR, band, export_ogg, highpass, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
RNG = np.random.default_rng(20261221)
APPEAR_GAP = 0.07


def times(seconds):
    return np.arange(int(seconds * SR)) / SR


def noise(seconds, low, high):
    return band(RNG.standard_normal(int(seconds * SR)), low, high)


def decay(seconds, rate, attack=0.002):
    t = times(seconds)
    return np.minimum(t / attack, 1.0) * np.exp(-t * rate)


def tone(seconds, freq, rate, attack=0.002, glide=0.0):
    t = times(seconds)
    return np.sin(2 * np.pi * (freq * t + glide * t * t)) * decay(seconds, rate, attack)


def add(track, at, sound, level=1.0):
    start = int(at * SR)
    end = min(start + len(sound), len(track))
    track[start:end] += sound[:end - start] * level


def snap(pitch=1.0):
    """Stiff paper popping open: a tick of high noise and a little body."""
    crisp = noise(0.06, 2500 * pitch, 9000 * pitch) * decay(0.06, 90)
    body = noise(0.06, 500 * pitch, 1800 * pitch) * decay(0.06, 70)
    return crisp + body * 0.6


def puff(seconds):
    t = times(seconds)
    return lowpass(noise(seconds, 150, 2500), 1800) * np.sin(np.pi * np.minimum(t / seconds, 1.0)) ** 2


def whoosh(seconds, low, high):
    t = times(seconds)
    shape = np.sin(np.pi * np.minimum(t / seconds, 1.0) ** 0.6) ** 2
    rise = t / seconds
    return (noise(seconds, low, high) * (1.0 - rise) + noise(seconds, low * 2, high * 1.6) * rise) * shape


def boom(seconds, freq, rate):
    body = tone(seconds, freq, rate, 0.004, -freq * 0.6)
    return body + lowpass(noise(seconds, 40, 900), 700) * decay(seconds, rate * 1.4) * 0.9


def chime(seconds, freqs, rate, attack=0.003):
    return sum(tone(seconds, f, rate * (1 + i * 0.3), attack) / (i + 1) for i, f in enumerate(freqs))


def summon():
    y = np.zeros(int(0.95 * SR))
    add(y, 0.0, puff(0.22), 0.9)
    for i in range(8):
        add(y, 0.05 + APPEAR_GAP * i, snap(0.9 + 0.05 * i), 0.55 + 0.03 * i)
    add(y, 0.5, chime(0.45, [1320, 1980], 7, 0.06), 0.16)
    return y


def launch(pitch):
    y = np.zeros(int(0.3 * SR))
    add(y, 0.0, snap(pitch), 0.5)
    add(y, 0.01, whoosh(0.2, 900 * pitch, 3800 * pitch), 0.9)
    add(y, 0.03, tone(0.22, 1500 * pitch, 14, 0.02, 900), 0.12)
    return y


def hit(layer):
    y = np.zeros(int(0.45 * SR))
    add(y, 0.0, snap(1.1), 0.7)
    add(y, 0.025, boom(0.3, 150, 16), 0.7)
    add(y, 0.025, layer, 1.0)
    return y


def glitter():
    y = np.zeros(int(0.3 * SR))
    for i, freq in enumerate((2100, 2800, 3400, 4100)):
        add(y, i * 0.035, tone(0.14, freq, 30), 0.45)
    return y


def final():
    y = np.zeros(int(1.0 * SR))
    add(y, 0.0, chime(0.5, [1760, 2640, 3520], 6, 0.01), 0.3)
    add(y, 0.0, snap(1.0), 0.6)
    add(y, 0.09, boom(0.8, 105, 6), 1.3)
    add(y, 0.09, noise(0.4, 600, 5000) * decay(0.4, 11), 0.7)
    add(y, 0.2, boom(0.5, 70, 8), 0.7)
    return y


def burn():
    y = np.zeros(int(1.0 * SR))
    add(y, 0.0, whoosh(0.5, 200, 1400), 0.35)
    for _ in range(46):
        add(y, RNG.uniform(0.02, 0.75), snap(RNG.uniform(0.7, 1.5))[:int(0.012 * SR)], RNG.uniform(0.08, 0.4))
    add(y, 0.45, highpass(noise(0.5, 1500, 7000), 1500) * decay(0.5, 7, 0.1), 0.12)
    return y


def idle():
    """A loop: a faint high hum and the rustle of paper. Every part has a whole number of cycles."""
    seconds = 2.0
    t = times(seconds)
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * 0.5 * t)
    hum = (np.sin(2 * np.pi * 880 * t) + 0.6 * np.sin(2 * np.pi * 1318.5 * t)) * swell * 0.1
    rustle = noise(seconds, 2000, 7000) * (0.5 + 0.5 * np.sin(2 * np.pi * 3.0 * t)) ** 3 * 0.12
    y = hum + rustle
    edge = int(0.02 * SR)
    ramp = np.linspace(0.0, 1.0, edge)
    y[:edge] *= ramp
    y[-edge:] *= ramp[::-1]
    return y


def save(name, y, peak=0.8):
    export_ogg(y / (np.max(np.abs(y)) + 1e-9) * peak, str(OUT / f"{name}.ogg"), 5)
    print(name, f"{len(y) / SR:.2f}s")


def main():
    save("talisman_summon", summon())
    for i, pitch in enumerate((0.92, 1.0, 1.1)):
        save(f"talisman_launch_{i + 1}", launch(pitch), 0.7)
    # Red crackles and roars, yellow rings like a struck bell, blue is a cold falling tone, white glitters.
    save("talisman_hit_red", hit(noise(0.35, 300, 3500) * decay(0.35, 10) * 1.2))
    save("talisman_hit_yellow", hit(chime(0.35, [990, 1485, 2475], 10) * 0.7))
    cold = noise(0.35, 4000, 9000) * decay(0.35, 13) * 0.4
    save("talisman_hit_blue", hit(tone(0.35, 1600, 9, 0.005, -1500) * 0.5 + cold))
    save("talisman_hit_white", hit(glitter()))
    save("talisman_final", final(), 0.92)
    save("talisman_burn", burn(), 0.6)
    save("talisman_idle", idle(), 0.35)


if __name__ == "__main__":
    main()
