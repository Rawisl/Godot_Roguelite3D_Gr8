"""Builds the centipede's own sounds into audio/sfx/centipede/, and the wave horns and the fallen
boss cue into audio/sfx/combat/.

Synthesised with the helpers of the other two generators; the roar and the death cry start from the
CC0 Monster Cry already in the project (audio/CREDITS.md), pitched down.

Run from the project root: python tools/audio/make_boss_sfx.py
"""
import os

import numpy as np

import make_bulwark_sfx as base
from make_bulwark_sfx import RATE, band, cry, debris, decay, mix, noise, ring, sweep, thump, times
from make_combat_sfx import boom, chime, crunch

CENTIPEDE = os.path.join(base.ROOT, "audio", "sfx", "centipede")
COMBAT = os.path.join(base.ROOT, "audio", "sfx", "combat")


def save(folder, name, signal, peak):
    base.OUT = folder
    base.save(name, signal, peak)


def growl(rng, seconds, start, end):
    """A throat shaking: low noise that flutters, the flutter going from start to end Hz."""
    t = times(seconds)
    rate = start * (end / start) ** (t / seconds)
    flutter = 0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(rate) / RATE)
    shape = np.minimum(1.0, t / 0.08) * np.minimum(1.0, (seconds - t) / 0.25)
    return noise(rng, seconds, 70, 650)[:len(t)] * flutter * shape


def rumble(rng, seconds, low, high, swell=0.3):
    t = times(seconds)
    shape = np.minimum(1.0, t / swell) * np.minimum(1.0, (seconds - t) / swell)
    return noise(rng, seconds, low, high)[:len(t)] * shape


def scythe(rng, pitch, heavy):
    """The blade cutting air and nothing else: any struck layer here was heard as a knock."""
    length = 0.42 if heavy else 0.3
    layers = [(sweep(rng, length, 260 * pitch, 2600 * pitch, 0.55), 1.0, 0.0)]
    if heavy:
        layers += [(sweep(rng, length, 90 * pitch, 700 * pitch, 0.6), 1.1, 0.0),
                   # Its own generator, so the other sounds come out as before.
                   (rumble(np.random.default_rng(int(pitch * 100)), length, 45, 180, 0.16), 0.5, 0.0)]
    return mix(*layers)


def gurgle(rng, seconds):
    """Venom sprayed from a throat: a hiss that bubbles."""
    t = times(seconds)
    shape = np.minimum(1.0, t / 0.15) * np.minimum(1.0, (seconds - t) / 0.35)
    wet = np.zeros(len(t))
    at = 0.0
    while at < seconds - 0.12:
        freq = rng.uniform(140, 420)
        length = rng.uniform(0.04, 0.09)
        x = times(length)
        bubble = np.sin(2 * np.pi * np.cumsum(freq * (1 + 3 * x / length)) / RATE) * np.sin(np.pi * x / length)
        i = int(at * RATE)
        wet[i:i + len(x)] += bubble * rng.uniform(0.4, 1.0)
        at += rng.uniform(0.025, 0.07)
    hiss = noise(rng, seconds, 1800, 7500)[:len(t)] * (0.75 + 0.25 * np.sin(2 * np.pi * 17 * t))
    body = noise(rng, seconds, 200, 900)[:len(t)] * (0.6 + 0.4 * np.sin(2 * np.pi * 11 * t + 1))
    return (0.55 * hiss + 0.5 * body + 0.5 * wet) * shape


def horn(freq, seconds, swell=0.12):
    """A war horn: a buzzing tone with many harmonics that opens up as it swells."""
    t = times(seconds)
    vibrato = 1 + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1.0, t / 0.6)
    scoop = 1 - 0.06 * np.exp(-t * 14)
    phase = 2 * np.pi * np.cumsum(freq * vibrato * scoop) / RATE
    env = np.minimum(1.0, t / swell) * np.minimum(1.0, (seconds - t) / 0.3)
    out = np.zeros(len(t))
    for k in range(1, 14):
        bright = np.clip((env * 9 - k) / 3 + 1, 0, 1)
        out += np.sin(k * phase) / k ** 0.85 * bright
    return np.tanh(out * 0.9) * env


def bubbling(rng, seconds):
    """Acid eating the ground, played round and round: a faint hiss with soft bubbles popping in
    it. Everything wraps around the ends, so the loop has no seam."""
    t = times(seconds)
    swell = 0.75 + 0.25 * np.sin(2 * np.pi * 3 * t / seconds)
    out = 0.3 * noise(rng, seconds, 700, 2600)[:len(t)] * swell
    for _ in range(int(seconds * 9)):
        length = rng.uniform(0.07, 0.14)
        u = times(length)
        freq = rng.uniform(170, 330) * (1 + 1.6 * u / length)
        bubble = np.sin(2 * np.pi * np.cumsum(freq) / RATE) * np.hanning(len(u))
        index = (rng.integers(len(t)) + np.arange(len(u))) % len(t)
        np.add.at(out, index, bubble * rng.uniform(0.25, 0.6))
    return out * (0.6 / np.abs(out).max())


def rising(rng, seconds):
    """The ground gathering itself before a stomp: a low swell that ends where the blow lands."""
    t = times(seconds)
    share = t / seconds
    body = noise(rng, seconds, 45, 320)[:len(t)] * share ** 1.6
    tone = np.sin(2 * np.pi * np.cumsum(55 + 85 * share ** 2) / RATE) * share ** 2
    return (body + 0.7 * tone) * np.clip((seconds - t) / 0.04, 0, 1)


def main():
    os.makedirs(CENTIPEDE, exist_ok=True)
    os.makedirs(COMBAT, exist_ok=True)
    rng = np.random.default_rng(23)

    save(CENTIPEDE, "roar", mix(
        (cry(0.62, 1.4), 1.0, 0.0),
        (cry(0.93, 1.0), 0.45, 0.06),
        (growl(rng, 1.1, 22, 34), 0.55, 0.0),
        (rumble(rng, 1.4, 35, 220), 0.55, 0.0)), 0.95)
    for i, pitch in enumerate([1.0, 1.15]):
        save(CENTIPEDE, "slash_%d" % (i + 1), scythe(rng, pitch, False), 0.85)
    for i, pitch in enumerate([1.0, 0.88]):
        save(CENTIPEDE, "slash_heavy_%d" % (i + 1), scythe(rng, pitch, True), 0.95)
    save(CENTIPEDE, "spit", mix(
        (gurgle(rng, 3.1), 1.0, 0.0),
        (thump(0.25, 190, 70, 25, 14), 0.8, 0.0)), 0.85)
    save(CENTIPEDE, "splash", mix(
        (noise(rng, 0.5, 250, 3500) * decay(0.5, 9, 0.004), 1.0, 0.0),
        (thump(0.3, 160, 48, 22, 13), 0.8, 0.0),
        (gurgle(rng, 0.8), 0.45, 0.08)), 0.85)
    # One turn of the rolling body; the game loops it, so nothing fades at the ends. The band
    # filter works on the whole length, so both noises already join up.
    length = 1.2
    t = times(length)
    grind = noise(rng, length, 130, 800)[:len(t)] * (0.6 + 0.4 * np.sin(2 * np.pi * 5 * t / length))
    roll = 0.6 * noise(rng, length, 40, 220)[:len(t)] + 0.4 * grind
    for i in range(6):
        piece = thump(0.18, 130, 48, 30, 22)
        index = (int(i * length / 6 * RATE) + np.arange(len(piece))) % len(roll)
        np.add.at(roll, index, piece * (0.75 if i % 2 else 0.55))
    roll *= 0.8 / np.abs(roll).max()
    base.OUT = CENTIPEDE
    write_loop("roll_loop", roll)
    write_loop("sizzle_loop", bubbling(rng, 2.0))
    save(COMBAT, "boss_enraged", mix(
        (cry(0.55, 1.8), 1.0, 0.1),
        (growl(rng, 1.7, 14, 36), 0.8, 0.0),
        (rumble(rng, 1.8, 40, 260, 0.5), 0.6, 0.0),
        (horn(98.0, 0.9, 0.3), 0.35, 0.2)), 0.95)
    save(COMBAT, "stomp_windup", rising(rng, 0.55), 0.85)
    save(CENTIPEDE, "armor_break", mix(
        (boom(rng, 1.05, 0.7), 1.0, 0.0),
        (ring(0.6, [640, 1490, 2330, 3710], 9), 0.4, 0.0),
        (debris(rng, 1.1, 30, 900, 6500), 0.75, 0.03),
        (crunch(rng, 0.7), 0.7, 0.05),
        (crunch(rng, 1.0), 0.5, 0.2)), 0.97)
    save(CENTIPEDE, "death", mix(
        (cry(0.5, 2.2), 1.0, 0.0),
        (growl(rng, 1.6, 30, 9), 0.55, 0.1),
        (crunch(rng, 0.75), 0.7, 0.7),
        (crunch(rng, 0.6), 0.7, 1.05),
        (boom(rng, 0.75, 1.1), 0.9, 1.45),
        (debris(rng, 1.0, 24, 400, 3500), 0.5, 1.5)), 0.97)

    drum = lambda: mix((thump(0.5, 130, 48, 18, 9, 2.5), 1.0, 0.0), (noise(rng, 0.09, 200, 1800) * decay(0.09, 50), 0.4, 0.0))
    save(COMBAT, "wave_horn", mix(
        (drum(), 0.6, 0.0),
        (horn(146.83, 0.55), 0.8, 0.05),
        (horn(220.0, 1.15), 1.0, 0.55),
        (horn(110.0, 1.15), 0.5, 0.55)), 0.8)
    save(COMBAT, "boss_horn", mix(
        (drum(), 1.0, 0.0), (drum(), 0.8, 0.42), (drum(), 1.0, 0.84),
        (horn(98.0, 0.5), 0.8, 0.0),
        (horn(98.0, 0.5), 0.8, 0.45),
        (horn(92.5, 1.7, 0.3), 1.0, 0.95),
        (horn(138.59, 1.7, 0.5), 0.55, 0.95),
        (rumble(rng, 2.7, 30, 160), 0.35, 0.0)), 0.95)
    save(COMBAT, "boss_defeated", mix(
        (horn(196.0, 0.3, 0.05), 0.4, 0.55),
        (horn(261.63, 1.6), 0.45, 0.85),
        (horn(329.63, 1.6), 0.35, 0.85),
        (horn(392.0, 1.6), 0.3, 0.85),
        (chime([523.25, 659.25, 783.99, 1046.5], 0.12, 1.6, 2.6), 0.3, 0.85)), 0.95)

    for folder in (CENTIPEDE, COMBAT):
        names = [n for n in os.listdir(folder) if n.endswith(".wav")]
        print(os.path.basename(folder), len(names), "files",
              sum(os.path.getsize(os.path.join(folder, n)) for n in names) // 1024, "KiB")


def write_loop(name, signal):
    """Like base.save without the fade out, for a sound played round and round."""
    import wave
    with wave.open(os.path.join(base.OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((signal * 32767).astype(np.int16).tobytes())


if __name__ == "__main__":
    main()
