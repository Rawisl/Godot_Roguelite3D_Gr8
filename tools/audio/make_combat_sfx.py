"""Builds the game's combat and building sounds into audio/sfx/combat/: tower shots, deaths, the
suicide blast, building, the commander's fall and return, the potion, a refusal, and the weight
of the commander's swings and hits.

Synthesised here with the helpers of make_bulwark_sfx.py. The swings and the commander's hit are
such layers under the CC0 sounds already in the project (audio/CREDITS.md), baked into one file
because web playback runs no bus effects.

Run from the project root: python tools/audio/make_combat_sfx.py
"""
import os
import subprocess

import numpy as np

import make_bulwark_sfx as base
from make_bulwark_sfx import RATE, band, debris, decay, mix, noise, ring, sweep, thump, times

OUT = os.path.join(base.ROOT, "audio", "sfx", "combat")


def tone(freq, seconds, rate, harmonics=(1.0, 0.35, 0.15)):
    t = times(seconds)
    out = sum(gain * np.sin(2 * np.pi * freq * (i + 1) * t) for i, gain in enumerate(harmonics))
    return out * decay(seconds, rate, 0.006)


def chime(notes, step, seconds, rate):
    """Notes one after the other, each ringing on."""
    return mix(*[(tone(freq, seconds, rate), 1.0, i * step) for i, freq in enumerate(notes)])


def knock(rng, pitch):
    """A mallet on wood."""
    return mix(
        (thump(0.16, 320 * pitch, 150 * pitch, 50, 28, 1.5), 1.0, 0.0),
        (noise(rng, 0.05, 500, 2600) * decay(0.05, 80), 0.6, 0.0),
    )


def twang(rng, pitch):
    """An arrow leaving, heard many times a second: a short breath of air and a muted string, with
    nothing bright or sharp in it."""
    t = times(0.16)
    string = np.sin(2 * np.pi * 210 * pitch * t) * decay(0.16, 38, 0.006)
    return mix(
        (sweep(rng, 0.16, 450 * pitch, 1500 * pitch, 0.4), 1.0, 0.0),
        (string, 0.3, 0.0),
    )


def cannon(rng, pitch):
    """A shot heard often: a round low thud and its breath, no crack."""
    return mix(
        (thump(0.45, 120 * pitch, 40 * pitch, 14, 9, 1.6), 1.0, 0.0),
        (noise(rng, 0.45, 50, 420) * decay(0.45, 10, 0.02), 0.55, 0.01),
    )


def boom(rng, pitch, length):
    return mix(
        (thump(length, 130 * pitch, 34 * pitch, 14, 5.5 / length, 3.0), 1.0, 0.0),
        (noise(rng, 0.1, 700, 5000) * decay(0.1, 45), 0.6, 0.0),
        (noise(rng, length, 40, 500) * decay(length, 5 / length, 0.012), 0.75, 0.01),
    )


def crunch(rng, pitch):
    """A skeleton giving way: a soft drop under one dull crunch. No separate clicks, which
    sounded like toy bricks."""
    t = times(0.22)
    rough = band(rng.standard_normal(len(t)), 20, 70)
    rough = 0.7 + 0.3 * rough / (np.abs(rough).max() + 1e-9)
    return mix(
        (thump(0.18, 190 * pitch, 62, 34, 22), 0.9, 0.0),
        (noise(rng, 0.22, 160 * pitch, 1500 * pitch)[:len(t)] * rough * decay(0.22, 20, 0.008), 0.8, 0.008),
    )


def sample(path, pitch=1.0):
    """A sound of the project as mono samples; pitch above 1 plays it higher and shorter."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(base.ROOT, "audio", "sfx", path),
                          "-f", "f32le", "-ac", "1", "-ar", str(RATE), "-"], check=True, capture_output=True)
    signal = np.frombuffer(raw.stdout, np.float32).astype(float)
    at = np.arange(0, len(signal) - 1, pitch)
    signal = np.interp(at, np.arange(len(signal)), signal)
    return signal / (np.abs(signal).max() + 1e-9)


def flesh(rng, pitch):
    """A blade into a skeleton: a low blow, the cut, and bones giving way."""
    return mix(
        (thump(0.2, 210 * pitch, 52, 35, 22, 2.8), 1.0, 0.0),
        (noise(rng, 0.045, 1200, 7500) * decay(0.045, 100), 0.75, 0.0),
        (crunch(rng, pitch), 0.45, 0.012),
    )


def plate(rng, pitch):
    """A blade on armour: the same blow under struck steel."""
    return mix(
        (thump(0.2, 180 * pitch, 58, 35, 22, 2.5), 0.9, 0.0),
        (ring(0.4, [520 * pitch, 1270 * pitch, 2110 * pitch, 3350 * pitch], 15), 0.65, 0.0),
        (noise(rng, 0.03, 2000, 9000) * decay(0.03, 160), 0.7, 0.0),
    )


def finisher(rng, pitch):
    """The blow that ends a combo."""
    return mix(
        (boom(rng, pitch * 1.1, 0.7), 1.0, 0.0),
        (thump(0.55, 165 * pitch, 30, 11, 7, 3.5), 0.85, 0.0),
        (noise(rng, 0.08, 900, 6500) * decay(0.08, 45), 0.6, 0.0),
        (crunch(rng, pitch * 0.85), 0.45, 0.045),
    )


def tap(rng, pitch):
    """A shot or a spell landing, heard all the time: a small soft knock, mostly low."""
    return mix(
        (thump(0.1, 230 * pitch, 85 * pitch, 45, 34), 1.0, 0.0),
        (noise(rng, 0.08, 220, 1100) * decay(0.08, 55, 0.004), 0.45, 0.0),
    )


def swipe(rng, pitch):
    """A common enemy swinging: a low, short whoosh."""
    return sweep(rng, 0.2, 220 * pitch, 1100 * pitch, 0.5)


def bowshot(rng, pitch):
    """An enemy's arrow leaving: deeper than the towers', so the two tell apart."""
    t = times(0.18)
    string = np.sin(2 * np.pi * 140 * pitch * t) * decay(0.18, 30, 0.006)
    return mix(
        (sweep(rng, 0.18, 1100 * pitch, 350 * pitch, 0.3), 0.7, 0.0),
        (string, 0.7, 0.0),
    )


def siege(rng, pitch):
    """A blow on a tower or the fortress: a heavy, dull thud into wood and stone."""
    return mix(
        (thump(0.3, 140 * pitch, 48 * pitch, 24, 14), 1.0, 0.0),
        (noise(rng, 0.25, 90, 700) * decay(0.25, 18, 0.006), 0.7, 0.01),
    )


def pad(freq, seconds, attack, release):
    """A held, voice-like note: three slightly detuned copies that swell in and fade out."""
    t = times(seconds)
    out = sum(np.sin(2 * np.pi * freq * detune * k * t + k * 1.7 * detune) / k ** 1.7
              for detune in (0.996, 1.0, 1.004) for k in range(1, 7))
    env = np.clip(t / attack, 0, 1) * np.clip((seconds - t) / release, 0, 1)
    return out / np.abs(out).max() * env


def bell(freq, seconds):
    """A deep bell, struck softly."""
    t = times(seconds)
    out = sum(gain * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * rate)
              for ratio, gain, rate in ((1.0, 1.0, 1.6), (2.0, 0.6, 2.2), (2.4, 0.4, 2.8),
                                        (3.0, 0.25, 3.5), (4.2, 0.12, 5.0)))
    return out / np.abs(out).max() * np.clip(t / 0.02, 0, 1)


def hall(rng, signal, wet=0.5):
    """The signal with the tail of a large stone room."""
    tail = noise(rng, 1.1, 180, 3200) * np.exp(-times(1.1) * 4.5)[:int(1.1 * RATE)]
    size = len(signal) + len(tail)
    echo = np.fft.irfft(np.fft.rfft(signal, size) * np.fft.rfft(tail, size), size)
    echo *= np.abs(signal).max() / (np.abs(echo).max() + 1e-9)
    echo[:len(signal)] += signal
    echo[-int(0.3 * RATE):] *= np.linspace(1, 0, int(0.3 * RATE))
    return echo


def fall(rng):
    """The commander goes down: a slow minor line sinking under one toll of a bell."""
    return hall(rng, mix(
        (bell(146.83, 1.8), 0.55, 0.0),
        (pad(220.00, 0.62, 0.06, 0.25), 0.8, 0.02),
        (pad(174.61, 0.62, 0.12, 0.25), 0.8, 0.46),
        (pad(146.83, 1.15, 0.12, 0.8), 0.9, 0.9),
        (pad(73.42, 1.5, 0.4, 0.8), 0.5, 0.55)))


def rise(rng):
    """The commander stands again: a breath drawn in, then a warm major chord opening."""
    breath = bell(293.66, 0.7)[::-1]
    return hall(rng, mix(
        (breath, 0.45, 0.0),
        (sweep(rng, 0.75, 300, 2400, 0.85), 0.25, 0.0),
        (pad(146.83, 1.4, 0.15, 0.8), 0.6, 0.62),
        (pad(293.66, 1.3, 0.12, 0.8), 0.7, 0.62),
        (pad(369.99, 1.25, 0.18, 0.8), 0.6, 0.68),
        (pad(440.00, 1.2, 0.24, 0.8), 0.55, 0.74),
        (pad(587.33, 1.05, 0.35, 0.7), 0.4, 0.82),
        (bell(587.33, 1.2), 0.3, 0.66)))


def save(name, signal, peak):
    base.OUT = OUT
    base.save(name, signal, peak)


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(11)
    for i, pitch in enumerate([1.0, 1.12, 0.9]):
        save("arrow_%d" % (i + 1), twang(rng, pitch), 0.7)
        save("enemy_death_%d" % (i + 1), crunch(rng, pitch), 0.75)
    for i, pitch in enumerate([1.0, 0.88]):
        save("cannon_%d" % (i + 1), cannon(rng, pitch), 0.8)
    for i, pitch in enumerate([1.0, 1.14, 0.88]):
        save("enemy_hit_%d" % (i + 1), tap(rng, pitch), 0.7)
        save("enemy_siege_%d" % (i + 1), siege(rng, pitch), 0.8)
    for i, pitch in enumerate([1.0, 1.18]):
        save("enemy_swing_%d" % (i + 1), swipe(rng, pitch), 0.7)
        save("enemy_bow_%d" % (i + 1), bowshot(rng, pitch), 0.7)
    save("enemy_explode", mix(
        (boom(rng, 0.85, 1.0), 1.0, 0.0),
        (debris(rng, 1.0, 26, 500, 4500), 0.45, 0.08)), 0.95)
    save("tower_build", mix(
        (knock(rng, 1.0), 0.9, 0.0),
        (knock(rng, 1.15), 0.8, 0.14),
        (knock(rng, 0.8), 1.0, 0.3),
        (thump(0.4, 110, 45, 20, 10), 0.8, 0.44),
        (debris(rng, 0.45, 9, 300, 2500), 0.4, 0.46)), 0.85)
    save("tower_upgrade", mix(
        (knock(rng, 1.2), 0.8, 0.0),
        (knock(rng, 1.4), 0.8, 0.12),
        (chime([523.25, 659.25, 783.99], 0.09, 0.55, 7), 0.45, 0.22)), 0.85)
    # The two below have generators of their own; these draws keep the later sounds as they were.
    noise(rng, 1.2, 60, 350)
    sweep(rng, 0.6, 250, 3600, 0.8)
    save("commander_die", fall(np.random.default_rng(31)), 0.85)
    save("commander_revive", rise(np.random.default_rng(32)), 0.8)
    gulps = [(thump(0.1, 260 + 40 * i, 480 + 60 * i, 30, 30, 1.2), 0.9, 0.11 * i) for i in range(3)]
    save("potion", mix(*gulps, (chime([1046.5, 1318.5, 1568.0], 0.05, 0.35, 11), 0.3, 0.34)), 0.75)
    save("deny", mix(
        (tone(174.61, 0.12, 18, (1.0, 0.6, 0.45)), 1.0, 0.0),
        (tone(138.59, 0.18, 14, (1.0, 0.6, 0.45)), 1.0, 0.1)), 0.7)
    for i, pitch in enumerate([1.0, 1.13, 0.9]):
        save("sword_hit_bone_%d" % (i + 1), flesh(rng, pitch), 0.9)
        save("sword_hit_armor_%d" % (i + 1), plate(rng, pitch), 0.9)
        save("commander_hit_%d" % (i + 1), mix(
            (sample("impactPunch_heavy_001.wav", pitch), 1.0, 0.0),
            (thump(0.28, 150 * pitch, 44, 24, 15, 2.8), 0.85, 0.0)), 0.95)
    for i, pitch in enumerate([1.0, 0.9]):
        save("sword_finisher_%d" % (i + 1), finisher(rng, pitch), 0.97)
    save("swing", mix(
        (sample("skills/sword.ogg"), 1.0, 0.0),
        (sweep(rng, 0.26, 130, 750, 0.35), 0.55, 0.0),
        (thump(0.16, 120, 60, 20, 24, 2.0), 0.35, 0.02)), 0.95)
    save("swing_finisher", mix(
        (sample("skills/sword_long.ogg"), 1.0, 0.0),
        (sweep(rng, 0.45, 80, 620, 0.4), 0.75, 0.0),
        (thump(0.35, 110, 40, 12, 10, 2.5), 0.55, 0.02)), 0.98)
    names = [n for n in os.listdir(OUT) if n.endswith(".wav")]
    print(len(names), "files", sum(os.path.getsize(os.path.join(OUT, n)) for n in names) // 1024, "KiB")


if __name__ == "__main__":
    main()
