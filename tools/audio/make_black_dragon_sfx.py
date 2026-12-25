"""Builds the Black Dragon's own sounds into audio/sfx/black_dragon/.

Its voice in every one of them: a low end for its weight, claws, bone and wings in the middle, fire and force on top, and
a little distortion for the violet fire. Charge, blow, what goes on and what is left are files of their own, so the game
plays each with its moment. Synthesised with the helpers of the other generators; the roar, the rage and the cry of its death start
from the CC0 Monster Cry already in the project (audio/CREDITS.md), pitched down.

Run from the project root: python tools/audio/make_black_dragon_sfx.py
"""
import os

import numpy as np

import make_bulwark_sfx as base
from make_bulwark_sfx import RATE, band, cry, debris, decay, mix, noise, ring, sweep, thump, times
from make_boss_sfx import growl, rumble, write_loop
from make_combat_sfx import boom, crunch

OUT = os.path.join(base.ROOT, "audio", "sfx", "black_dragon")


def shaped(signal, attack, release):
    t = np.arange(len(signal)) / RATE
    return signal * np.clip(t / max(attack, 1e-3), 0, 1) * np.clip((t[-1] - t) / max(release, 1e-3), 0, 1)


def drive(signal, much):
    return np.tanh(signal * much) / np.tanh(much)


def force(seconds, start, end, wobble=6.0, attack=0.1, release=0.05):
    """Force that gathers: a beating pair of low tones that rises, with a thin overtone over it."""
    t = times(seconds)
    share = t / seconds
    freq = start * (end / start) ** share
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    body = np.sin(phase) + 0.7 * np.sin(phase * 1.013 + 0.4) + 0.35 * np.sin(phase * 2.99) * share
    shake = 0.75 + 0.25 * np.sin(2 * np.pi * np.cumsum(wobble * (1 + 1.6 * share)) / RATE)
    return shaped(drive(body * 0.6, 1.6) * shake * share ** 0.7, attack, release)


def flame(rng, seconds, low=140, high=5200, flutter=13.0):
    """Fire under pressure: broad noise that tears, with small bursts in it."""
    t = times(seconds)
    slow = np.interp(t, np.linspace(0, seconds, max(3, int(seconds * flutter))), rng.uniform(0.55, 1.0, max(3, int(seconds * flutter))))
    body = noise(rng, seconds, low, 900)[:len(t)] * 1.0 + noise(rng, seconds, 900, high)[:len(t)] * 0.45
    return drive(body * slow, 1.4) + 0.5 * crackle(rng, seconds, 26)


def crackle(rng, seconds, rate):
    out = np.zeros(int(seconds * RATE))
    for _ in range(int(seconds * rate)):
        long = rng.uniform(0.004, 0.02)
        pop = noise(rng, long, 900, 7000) * decay(long, 260)
        i = rng.integers(0, max(1, len(out) - len(pop)))
        out[i:i + len(pop)] += pop * rng.uniform(0.2, 1.0) ** 2
    return out


def breath_in(rng, seconds):
    t = times(seconds)
    share = t / seconds
    return shaped(noise(rng, seconds, 180, 2400)[:len(t)] * (0.2 + 0.8 * share ** 1.5) * (0.8 + 0.2 * np.sin(2 * np.pi * 19 * t)), 0.08, 0.05)


def rumble_in(rng, seconds, low=35, high=170):
    t = times(seconds)
    return shaped(noise(rng, seconds, low, high)[:len(t)] * (t / seconds) ** 1.4, 0.05, 0.03)


def leather(rng, seconds, tear=1.0):
    """A sheet of hide taking the air: a soft clap and the flutter after it."""
    t = times(seconds)
    clap = noise(rng, seconds, 70, 620)[:len(t)] * np.exp(-t * 9) * np.clip(t / 0.015, 0, 1)
    flap = noise(rng, seconds, 300, 2100)[:len(t)] * np.exp(-t * 7) * (0.5 + 0.5 * np.sin(2 * np.pi * 27 * t)) * tear
    return clap + 0.45 * flap


def looped(signal, seam=0.25):
    """Laid over its own beginning, so that it runs round without a step."""
    n = int(seam * RATE)
    head, tail = signal[:n].copy(), signal[-n:].copy()
    out = signal[:-n].copy()
    share = np.linspace(0, 1, n)
    out[:n] = head * np.sqrt(share) + tail * np.sqrt(1 - share)
    return out / np.abs(out).max() * 0.8


def save(name, signal, peak):
    base.OUT = OUT
    base.save(name, signal, peak)


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(51)

    # --- Its body
    for i, pitch in enumerate((1.0, 0.92, 1.08)):
        save("step_%d" % (i + 1), mix(
            (thump(0.5, 95 * pitch, 34 * pitch, 20, 8, 2.4), 1.0, 0.0),
            (crunch(rng, 0.7 * pitch), 0.4, 0.01),
            (debris(rng, 0.35, 7, 500, 3200), 0.25, 0.03),
            (rumble(rng, 0.7, 28, 90, 0.12), 0.45, 0.07)), 0.7)
    save("idle_breath", mix((shaped(noise(rng, 1.3, 90, 700) * 0.6, 0.5, 0.6), 1.0, 0.0), (growl(rng, 1.2, 13, 9), 0.35, 0.05)), 0.4)
    for i, pitch in enumerate((1.0, 0.9)):
        save("flap_%d" % (i + 1), mix((leather(rng, 0.55, 0.8), 1.0, 0.0), (sweep(rng, 0.45, 420 * pitch, 110 * pitch, 0.3), 0.7, 0.0)), 0.62)
    save("takeoff", mix(
        (leather(rng, 0.7), 1.0, 0.08), (thump(0.5, 110, 36, 16, 8), 0.9, 0.0), (sweep(rng, 0.8, 120, 900, 0.4), 0.7, 0.05),
        (debris(rng, 0.8, 18, 400, 3600), 0.5, 0.02)), 0.85)
    save("rage", mix((cry(0.42, 1.8), 1.0, 0.0), (drive(growl(rng, 1.7, 26, 15), 2.4), 0.7, 0.0), (rumble(rng, 2.0, 26, 130, 0.4), 0.8, 0.0)), 0.95)
    # Its end: the cry with fire in it, the weight coming down, the hide burning off, the heart drawing in and bursting.
    save("death_cry", mix(
        (cry(0.46, 1.9), 1.3, 0.0), (cry(0.33, 1.7), 0.8, 0.05), (drive(growl(rng, 1.5, 36, 12), 2.4), 0.6, 0.0),
        *[(mix((thump(0.3, 190, 60, 24, 12), 0.8, 0.0), (crunch(rng, 1.1), 0.5, 0.0), (flame(rng, 0.35) * decay(0.35, 9), 0.6, 0.0)), 0.6, 0.26 * k) for k in range(5)]), 0.97)
    save("death_fall", mix(
        (thump(1.4, 95, 20, 8, 3, 3.0), 1.3, 0.0), (crunch(rng, 0.45), 0.9, 0.01), (crunch(rng, 0.6), 0.7, 0.16), (leather(rng, 0.9), 0.6, 0.1),
        (debris(rng, 1.4, 36, 250, 3200), 0.6, 0.05), (rumble(rng, 1.7, 24, 100, 0.2), 0.8, 0.03)), 0.98)
    t = times(2.2)
    save("death_burn", mix(
        (shaped(flame(rng, 2.2, 160, 5200), 0.5, 0.5) * (0.4 + 0.6 * t / 2.2), 1.0, 0.0), (crackle(rng, 2.2, 60), 0.6, 0.0),
        (growl(rng, 1.4, 11, 6), 0.4, 0.0)), 0.7)
    save("death_burst", mix(
        (force(0.7, 60, 420, 12, 0.05, 0.01), 0.8, 0.0), (breath_in(rng, 0.7), 0.6, 0.0),
        (thump(1.5, 120, 20, 8, 2.8, 3.0), 1.3, 0.7), (boom(rng, 0.6, 1.3), 0.9, 0.7), (sweep(rng, 1.3, 3200, 200, 0.1), 0.5, 0.7),
        (ring(1.4, [196, 294, 441, 587], 3), 0.25, 0.72)), 0.98)

    # --- On foot
    save("claw_charge", mix((force(0.7, 58, 190, 9), 1.0, 0.0), (sweep(rng, 0.7, 900, 5200, 0.92), 0.25, 0.0)), 0.6)
    save("claw_hit", mix(
        (sweep(rng, 0.26, 420, 3800, 0.45), 0.9, 0.0), (sweep(rng, 0.26, 360, 3300, 0.45), 0.8, 0.022), (sweep(rng, 0.28, 300, 2700, 0.45), 0.8, 0.044),
        (thump(0.45, 130, 40, 20, 9, 2.6), 1.0, 0.11), (crunch(rng, 0.85), 0.75, 0.11), (debris(rng, 0.6, 16, 700, 5200), 0.5, 0.13),
        (crackle(rng, 0.8, 34) * decay(0.8, 2.6), 0.5, 0.2)), 0.92)
    save("bite_charge", mix(
        (breath_in(rng, 0.8), 1.0, 0.0), (force(0.8, 70, 130, 7), 0.6, 0.0), (crunch(rng, 1.5) * 0.6, 0.3, 0.22), (crunch(rng, 1.7) * 0.6, 0.25, 0.46)), 0.62)
    save("bite_hit", mix(
        (thump(0.55, 150, 34, 24, 8, 3.0), 1.2, 0.0), (crunch(rng, 0.6), 1.0, 0.0), (crunch(rng, 0.9), 0.7, 0.035),
        (ring(0.3, [310, 742, 1190], 16), 0.3, 0.0), (sweep(rng, 0.4, 1500, 180, 0.2), 0.45, 0.02), (growl(rng, 0.6, 34, 22), 0.4, 0.16)), 0.95)
    save("tail_charge", mix((force(0.9, 48, 120, 6), 0.8, 0.0), (sweep(rng, 0.9, 110, 520, 0.8), 0.7, 0.0)), 0.55)
    save("tail_hit", mix(
        (sweep(rng, 0.5, 150, 2100, 0.45), 1.0, 0.0), (thump(0.6, 120, 32, 14, 7, 2.6), 1.0, 0.12), (crunch(rng, 0.7), 0.6, 0.14),
        (ring(0.35, [410, 905, 1530], 13), 0.25, 0.13), (debris(rng, 0.9, 24, 400, 3800), 0.6, 0.12), (sweep(rng, 0.3, 4200, 1600, 0.3), 0.2, 0.34)), 0.92)
    save("wing_beat_charge", mix((leather(rng, 0.5, 0.5), 0.6, 0.0), (rumble_in(rng, 0.8, 90, 700), 0.8, 0.0), (force(0.8, 52, 110, 5), 0.5, 0.0)), 0.55)
    save("wing_beat_hit", mix(
        (leather(rng, 0.8, 1.2), 1.2, 0.0), (thump(0.7, 105, 30, 14, 6, 2.6), 1.1, 0.0), (sweep(rng, 1.0, 1100, 130, 0.12), 1.0, 0.02),
        (rumble(rng, 1.2, 30, 160, 0.2), 0.7, 0.03), (debris(rng, 1.0, 22, 500, 4200), 0.4, 0.12)), 0.95)
    save("black_breath_charge", mix(
        (breath_in(rng, 0.75), 0.9, 0.0), (rumble_in(rng, 1.2), 0.9, 0.0), (force(1.2, 46, 210, 7), 0.9, 0.0),
        (shaped(np.sin(2 * np.pi * np.cumsum(620 + 700 * (times(0.8) / 0.8) ** 2) / RATE) * 0.5, 0.4, 0.05), 0.16, 0.4)), 0.72)
    save("fire_sweep_charge", mix((breath_in(rng, 0.6), 0.9, 0.0), (rumble_in(rng, 1.0), 0.9, 0.2), (force(1.2, 50, 230, 9), 0.8, 0.0)), 0.7)
    save("black_breath_hit", mix(
        (thump(0.7, 130, 30, 12, 6, 2.8), 1.1, 0.0), (flame(rng, 0.9) * decay(0.9, 3.4, 0.004), 1.0, 0.0), (sweep(rng, 0.6, 2400, 260, 0.15), 0.6, 0.0)), 0.95)
    base.OUT = OUT
    write_loop("fire_loop", looped(mix((flame(rng, 1.7), 1.0, 0.0), (noise(rng, 1.7, 45, 180), 0.7, 0.0))))
    write_loop("jet", looped(mix((flame(rng, 1.7, 90, 3400, 18), 1.0, 0.0), (noise(rng, 1.7, 40, 150), 0.9, 0.0), (noise(rng, 1.7, 1400, 5200), 0.25, 0.0))))
    save("breath_end", mix((flame(rng, 0.8) * decay(0.8, 5, 0.01), 0.8, 0.0), (shaped(noise(rng, 0.9, 300, 2600), 0.15, 0.6), 0.5, 0.12), (growl(rng, 0.7, 14, 9), 0.35, 0.15)), 0.6)
    for i, pitch in enumerate((1.0, 1.1, 0.92)):
        save("slice_%d" % (i + 1), mix(
            (thump(0.32, 150 * pitch, 46 * pitch, 24, 12, 2.4), 0.9, 0.0), (flame(rng, 0.45, 160, 4800 * pitch) * decay(0.45, 7, 0.004), 1.0, 0.0),
            (sweep(rng, 0.35, 700 * pitch, 2400 * pitch, 0.4), 0.45, 0.0)), 0.85)

    # --- The roar: the voice in front, the wave under it, a thin ringing left over
    backward = (thump(1.2, 140, 34, 5, 2.4, 2.0) * 1.0)[::-1]
    save("dark_roar_charge", mix((backward, 1.0, 0.0), (rumble_in(rng, 1.3, 30, 240), 0.8, 0.0), (breath_in(rng, 1.2) * 0.6, 0.6, 0.05)), 0.75)
    t = times(1.8)
    ringing = band(np.sin(2 * np.pi * (2350 + 40 * np.sin(2 * np.pi * 6.3 * t)) * t) + 0.6 * np.sin(2 * np.pi * 3110 * t), 1500, 4200) * np.exp(-t * 2.2)
    save("dark_roar_hit", mix(
        (cry(0.5, 1.9), 1.4, 0.0), (cry(0.36, 1.7), 0.9, 0.03), (drive(growl(rng, 1.4, 30, 17), 2.6), 0.6, 0.0),
        (thump(1.0, 90, 24, 9, 4, 2.4), 0.6, 0.02), (rumble(rng, 1.8, 24, 110, 0.25), 0.6, 0.0), (ringing, 0.07, 0.35)), 0.98)

    # --- In the air
    save("orb_warning", mix(*[(ring(0.16, [880, 1319], 26), 0.6, 0.27 * i) for i in range(4)]), 0.35)
    save("orb_launch", mix(*[(mix((thump(0.3, 210, 60, 22, 12), 0.9, 0.0), (sweep(rng, 0.4, 500, 3000, 0.3), 0.7, 0.0), (flame(rng, 0.4) * decay(0.4, 8), 0.5, 0.0)), 1.0, 0.085 * i) for i in range(3)]), 0.88)
    t = times(0.62)
    whistle = np.sin(2 * np.pi * np.cumsum(1500 * (0.38 ** (t / 0.62))) / RATE) * (t / 0.62) ** 0.8
    save("meteor_fall", mix((shaped(whistle, 0.1, 0.03), 0.35, 0.0), (shaped(flame(rng, 0.62, 200, 4200), 0.25, 0.03), 0.7, 0.0)), 0.5)
    save("meteor_hit", mix(
        (boom(rng, 0.7, 1.0), 1.1, 0.0), (thump(0.8, 120, 28, 12, 5, 2.8), 1.0, 0.0), (debris(rng, 1.1, 26, 400, 4200), 0.6, 0.05), (crackle(rng, 1.0, 30) * decay(1.0, 2.2), 0.5, 0.2)), 0.92)
    for i, pitch in enumerate((1.0, 1.14)):
        save("meteor_hit_small_%d" % (i + 1), mix(
            (thump(0.3, 180 * pitch, 58 * pitch, 26, 13, 2.2), 0.9, 0.0), (crunch(rng, 1.25 * pitch), 0.45, 0.0), (flame(rng, 0.3) * decay(0.3, 11), 0.6, 0.0)), 0.62)
    for name, pitch in (("spit", 1.0), ("spit_aimed", 1.45)):
        save(name, mix((thump(0.2, 260 * pitch, 90 * pitch, 26, 17), 0.8, 0.0), (sweep(rng, 0.3, 700 * pitch, 2500 * pitch, 0.25), 0.8, 0.0)), 0.6)
    save("chase_fire_charge", mix((force(0.9, 60, 260, 11), 1.0, 0.0), (rumble_in(rng, 0.9, 60, 600), 0.7, 0.0)), 0.66)
    save("chase_fire_hit", mix(
        (thump(0.6, 140, 34, 14, 7, 2.8), 1.0, 0.0), (flame(rng, 1.0) * decay(1.0, 3, 0.004), 1.0, 0.0), (sweep(rng, 0.9, 260, 1700, 0.4), 0.7, 0.03), (leather(rng, 0.6), 0.6, 0.06)), 0.92)
    save("drop", mix((flame(rng, 0.4) * decay(0.4, 9, 0.01), 0.9, 0.0), (crackle(rng, 0.6, 30) * decay(0.6, 4), 0.6, 0.05)), 0.45)
    save("brake", mix((leather(rng, 0.7, 1.1), 1.0, 0.0), (sweep(rng, 0.8, 1300, 240, 0.2), 0.8, 0.0)), 0.7)
    save("dive", mix((sweep(rng, 0.6, 240, 1900, 0.85), 1.0, 0.0), (rumble_in(rng, 0.58, 28, 130), 1.0, 0.0), (force(0.58, 90, 44, 5), 0.5, 0.0)), 0.72)
    save("landing_hit", mix(
        (thump(1.3, 110, 22, 9, 3.2, 3.2), 1.3, 0.0), (boom(rng, 0.55, 1.4), 1.0, 0.0), (crunch(rng, 0.5), 0.9, 0.01), (crunch(rng, 0.7), 0.6, 0.07),
        (debris(rng, 1.6, 44, 250, 3800), 0.7, 0.06), (rumble(rng, 1.8, 24, 100, 0.2), 0.8, 0.05), (sweep(rng, 0.9, 900, 110, 0.08), 0.5, 0.03)), 0.99)
    save("aftershock", mix((rumble(rng, 1.4, 24, 120, 0.3), 1.0, 0.0), (debris(rng, 1.2, 26, 300, 2600), 0.5, 0.05), (thump(0.5, 60, 26, 10, 6), 0.6, 0.0)), 0.6)

    # --- Added later, with dice of their own so that the ones above stay as they are
    rng = np.random.default_rng(77)
    save("portal_open", mix((force(0.45, 90, 330, 16, 0.02, 0.2), 0.7, 0.0), (sweep(rng, 0.5, 300, 1500, 0.5), 0.6, 0.0), (flame(rng, 0.4) * decay(0.4, 7), 0.4, 0.08)), 0.5)
    save("fire_nova_charge", mix((leather(rng, 0.6), 0.6, 0.2), (breath_in(rng, 0.8), 0.9, 0.3), (rumble_in(rng, 1.25), 0.9, 0.0), (force(1.3, 44, 240, 8), 0.9, 0.0)), 0.72)
    save("fire_nova_hit", mix(
        (thump(0.9, 125, 26, 10, 5, 2.8), 1.2, 0.0), (flame(rng, 1.2) * decay(1.2, 2.6, 0.004), 1.0, 0.0), (sweep(rng, 1.0, 1700, 160, 0.12), 0.7, 0.0),
        (debris(rng, 0.9, 18, 400, 3600), 0.35, 0.08)), 0.96)

    names = [n for n in os.listdir(OUT) if n.endswith(".wav")]
    print(len(names), "files", sum(os.path.getsize(os.path.join(OUT, n)) for n in names) // 1024, "KiB")


if __name__ == "__main__":
    main()
