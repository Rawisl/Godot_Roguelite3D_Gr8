"""Builds the sounds of the arena units' skills into audio/sfx/enemy/: for each skill a cue while it is
wound up, as long as its wind-up, and a sound for the moment it lands. Every unit has a material of
its own, so a skill is told by ear: steel for the Grunt, wood and string for the Archer and the
Sniper, breath and thin blades for the Assassin, fuses for the bombers, hooves for the Rider, a
whirring blade for the Undead, stone for the Brute, bells for the Knight.

Synthesised here with the helpers of make_bulwark_sfx.py and make_combat_sfx.py, no recordings.
Run from the project root: python tools/audio/make_enemy_skill_sfx.py [name ...]
"""
import os
import sys

import numpy as np

import make_bulwark_sfx as base
from make_bulwark_sfx import RATE, band, debris, decay, mix, noise, ring, sweep, thump, times
from make_combat_sfx import bell, boom, hall, pad

OUT = os.path.join(base.ROOT, "audio", "sfx", "enemy")


def swell(seconds, power=2.0, cut=0.03):
    """Louder and louder, then gone."""
    t = times(seconds)
    return (t / seconds) ** power * np.clip((seconds - t) / cut, 0, 1)


def glide(seconds, start, end, harmonics=(1.0, 0.4, 0.2)):
    """A tone sliding from start to end Hz."""
    t = times(seconds)
    phase = 2 * np.pi * np.cumsum(start * (end / start) ** (t / seconds)) / RATE
    return sum(gain * np.sin(phase * (i + 1)) for i, gain in enumerate(harmonics)) / sum(harmonics)


def creak(rng, seconds, start, end, rate_start, rate_end):
    """Wood and string under strain: small clicks through a resonant body, closer and closer together."""
    t = times(seconds)
    out = np.zeros(len(t))
    at = 0.0
    while at < seconds - 0.03:
        share = at / seconds
        freq = start + (end - start) * share
        click = ring(0.03, (freq, freq * 1.47, freq * 2.3), 130) * (0.6 + 0.4 * rng.random())
        k = int(at * RATE)
        out[k:k + len(click)] += click[:len(out) - k]
        at += (1.0 / (rate_start + (rate_end - rate_start) * share)) * (0.75 + 0.5 * rng.random())
    return out / (np.abs(out).max() + 1e-9) * (0.4 + 0.6 * t / seconds)


def hiss(rng, seconds, flicker=26):
    """A burning fuse: bright noise that sputters."""
    t = times(seconds)
    sputter = band(rng.standard_normal(len(t)), 4, flicker)
    sputter = 0.55 + 0.45 * sputter / (np.abs(sputter).max() + 1e-9)
    return noise(rng, seconds, 2600, 8200)[:len(t)] * sputter


def whoomp(rng, pitch, seconds):
    """Fire catching all at once."""
    return mix(
        (thump(seconds, 110 * pitch, 45 * pitch, 9, 6, 1.5), 0.9, 0.0),
        (sweep(rng, seconds, 300 * pitch, 1100 * pitch, 0.25), 0.8, 0.0),
        (hiss(rng, seconds) * decay(seconds, 5, 0.03), 0.18, 0.05),
    )


def hoof(rng, pitch):
    return mix(
        (thump(0.12, 210 * pitch, 80 * pitch, 45, 34, 1.6), 1.0, 0.0),
        (noise(rng, 0.07, 250, 1500) * decay(0.07, 55), 0.5, 0.0),
    )


def gallop(rng, seconds, beats, pitch):
    """Four quick beats and a gap, over and over."""
    layers = []
    for i in range(beats):
        for j, offset in enumerate((0.0, 0.055, 0.105, 0.165)):
            at = i * 0.26 + offset
            if at < seconds - 0.12:
                layers.append((hoof(rng, pitch * (1.0 + 0.08 * ((j * 7) % 3 - 1))), 0.75 + 0.25 * (j == 3), at))
    return mix(*layers)


def shatter(rng, pitch, seconds, pieces):
    """Something hard and clear going to pieces."""
    layers = [(noise(rng, 0.05, 2200, 8000) * decay(0.05, 70), 0.6, 0.0)]
    for _ in range(pieces):
        freq = pitch * (900 + 2400 * rng.random())
        layers.append((ring(0.16, (freq, freq * 1.52, freq * 2.41), 26), 0.16 + 0.25 * rng.random(),
                       rng.random() ** 1.7 * seconds))
    return mix(*layers)


def pop(rng, pitch):
    """One small bomb: round and dry."""
    return mix(
        (thump(0.2, 260 * pitch, 85 * pitch, 30, 20, 1.8), 1.0, 0.0),
        (noise(rng, 0.12, 500, 3600) * decay(0.12, 42), 0.5, 0.0),
    )


# --- Grunt -------------------------------------------------------------------------------------
def grunt_windup(rng):
    return mix(
        (glide(0.55, 900, 1900, (1.0, 0.3)) * swell(0.55, 2.4), 0.35, 0.0),
        (noise(rng, 0.55, 2400, 6000) * swell(0.55, 3.0), 0.4, 0.0))


def grunt_slash(rng):
    return mix(
        (sweep(rng, 0.34, 1500, 380, 0.22), 1.0, 0.0),
        (sweep(rng, 0.34, 420, 130, 0.25), 0.8, 0.0),
        (ring(0.3, (1720, 2590, 3480), 16), 0.12, 0.02))


def grunt_stab(rng):
    return mix(
        (sweep(rng, 0.16, 900, 4200, 0.3), 1.0, 0.0),
        (ring(0.26, (2350, 3710, 5230), 20), 0.22, 0.03),
        (thump(0.1, 260, 120, 40, 40), 0.35, 0.02))


# --- Archer ------------------------------------------------------------------------------------
def archer_draw(rng):
    return creak(rng, 0.48, 330, 560, 18, 46)


def archer_loose(rng):
    t = times(0.4)
    string = np.sin(2 * np.pi * 125 * t) * decay(0.4, 16, 0.004)
    flock = [(sweep(rng, 0.34, 700 * (1 + 0.12 * i), 2300 * (1 + 0.1 * i), 0.3), 0.45, 0.018 * i) for i in range(4)]
    return mix((string, 0.9, 0.0), *flock)


def archer_volley(rng):
    """Arrows coming down together and biting the ground at 0.24 s."""
    layers = [(sweep(rng, 0.26, 2700 * (0.85 + 0.3 * rng.random()), 1000, 0.85), 0.32, 0.015 * i) for i in range(3)]
    for _ in range(11):
        at = 0.23 + 0.08 * rng.random()
        layers.append((mix((thump(0.09, 330, 130, 50, 48, 1.4), 0.8, 0.0),
                           (noise(rng, 0.05, 700, 2600) * decay(0.05, 75), 0.5, 0.0)), 0.35 + 0.35 * rng.random(), at))
    return mix(*layers)


# --- Sniper ------------------------------------------------------------------------------------
def sniper_draw(rng):
    return mix(
        (creak(rng, 0.95, 240, 520, 12, 40), 1.0, 0.0),
        (glide(0.95, 180, 330) * swell(0.95, 1.6), 0.25, 0.0))


def sniper_lock(rng):
    """Two hard clicks and a taut string: heard, it means the aim no longer moves."""
    t = times(0.5)
    taut = np.sin(2 * np.pi * 1180 * t + 2.0 * np.sin(2 * np.pi * 7 * t)) * np.exp(-t * 6)
    return mix(
        (ring(0.06, (2100, 3300), 70), 1.0, 0.0),
        (ring(0.08, (2700, 4100), 60), 1.0, 0.07),
        (taut, 0.32, 0.07))


def sniper_shot(rng):
    return mix(
        (noise(rng, 0.06, 900, 7000) * decay(0.06, 60), 0.9, 0.0),
        (thump(0.4, 190, 55, 22, 11, 2.2), 1.0, 0.0),
        (sweep(rng, 0.42, 4600, 700, 0.08), 0.65, 0.01))


# --- Assassin ----------------------------------------------------------------------------------
def assassin_gather(rng):
    return mix(
        (sweep(rng, 0.42, 250, 1700, 0.93), 1.0, 0.0),
        (glide(0.42, 95, 210, (1.0, 0.5, 0.3)) * swell(0.42, 2.0), 0.5, 0.0))


def assassin_dash(rng):
    return mix(
        (sweep(rng, 0.26, 3400, 800, 0.2), 0.9, 0.0),
        (ring(0.34, (3150, 4480, 6020), 15), 0.26, 0.05),
        (ring(0.3, (2870, 4230, 5790), 17), 0.22, 0.09),
        (sweep(rng, 0.3, 500, 140, 0.25), 0.5, 0.0))


# --- Bomber and Captain ------------------------------------------------------------------------
def bomber_fuse(rng):
    """Burns for the whole crouch and leap, faster and faster."""
    t = times(1.08)
    beat = 0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(5 + 17 * t) / RATE)
    return mix(
        (hiss(rng, 1.08, 40) * beat * (0.45 + 0.55 * t / 1.08), 0.8, 0.0),
        (glide(1.08, 420, 950, (1.0, 0.3)) * swell(1.08, 2.2) * beat, 0.3, 0.0))


def bomber_leap(rng):
    return mix(
        (sweep(rng, 0.42, 260, 1300, 0.4), 1.0, 0.0),
        (thump(0.14, 160, 70, 35, 28), 0.6, 0.0))


def bomber_dud(rng):
    return mix(
        (hiss(rng, 0.4) * decay(0.4, 9), 0.8, 0.0),
        (glide(0.35, 520, 160, (1.0, 0.4)) * decay(0.35, 9), 0.45, 0.0))


def bomb_throw(rng):
    return mix(
        (sweep(rng, 0.3, 300, 1150, 0.35), 1.0, 0.0),
        (hiss(rng, 0.75) * swell(0.75, 0.6, 0.2), 0.28, 0.05))


def fire_burst(rng):
    crackle = [(ring(0.03, (900 + 1500 * rng.random(), 2900), 120), 0.1 + 0.12 * rng.random(), 0.2 + rng.random() * 0.8)
               for _ in range(16)]
    return mix((shatter(rng, 0.55, 0.12, 7), 0.55, 0.0), (whoomp(rng, 1.0, 0.8), 1.0, 0.02),
               (hiss(rng, 1.1, 14) * decay(1.1, 3.2, 0.1), 0.2, 0.05), *crackle)


def cluster_split(rng):
    cracks = [(ring(0.05, (1500 + 160 * i, 2600 + 210 * i), 75), 0.5, 0.012 + 0.014 * i) for i in range(6)]
    return mix((boom(rng, 1.1, 0.7), 1.0, 0.0), *cracks,
               *[(sweep(rng, 0.2, 700 + 90 * i, 1900 + 120 * i, 0.3), 0.22, 0.05 + 0.012 * i) for i in range(6)])


def seed_ticks(rng):
    """The small bombs on the ground: ticks closing up for the 0.3 s before they go."""
    layers = []
    at, gap = 0.0, 0.085
    while at < 0.34:
        layers.append((ring(0.035, (1900, 2850), 110), 0.6 + at, at))
        at += gap
        gap *= 0.78
    return mix(*layers)


def seed_pop(rng, pitch):
    return pop(rng, pitch)


# --- Rider -------------------------------------------------------------------------------------
def rider_rear(rng):
    """A hoof scraping the ground twice and a snort."""
    snort = noise(rng, 0.24, 260, 1500) * decay(0.24, 13, 0.02)
    flutter = 0.6 + 0.4 * np.sin(2 * np.pi * 34 * times(0.24))
    scrape = noise(rng, 0.13, 350, 1900) * swell(0.13, 0.7, 0.05)
    return mix((hoof(rng, 0.9), 0.8, 0.0), (scrape, 0.45, 0.02), (hoof(rng, 1.0), 0.8, 0.2), (scrape, 0.45, 0.22),
               (snort * flutter, 0.9, 0.12))


def rider_charge(rng):
    """Hooves under a rush of torn air, for the 0.86 s of the charge."""
    return mix(
        (gallop(rng, 0.95, 4, 0.95), 0.8, 0.0),
        (sweep(rng, 0.95, 380, 1500, 0.55), 0.8, 0.0),
        (sweep(rng, 0.95, 1700, 3300, 0.5), 0.25, 0.0))


def rider_hit(rng):
    return mix(
        (thump(0.4, 150, 45, 22, 10, 2.4), 1.0, 0.0),
        (noise(rng, 0.14, 300, 2600) * decay(0.14, 32), 0.6, 0.0),
        (ring(0.3, (640, 1010, 1530), 15), 0.2, 0.01))


def rider_slash(rng):
    return mix(
        (sweep(rng, 0.46, 1150, 230, 0.2), 1.0, 0.0),
        (sweep(rng, 0.46, 320, 90, 0.25), 1.0, 0.0),
        (ring(0.32, (1240, 1880, 2650), 13), 0.12, 0.03))


def phantom_rise(rng):
    moan = pad(146.8, 0.62, 0.4, 0.15) + 0.7 * pad(155.6, 0.62, 0.45, 0.15)
    return mix((moan, 0.7, 0.0), (sweep(rng, 0.62, 180, 900, 0.85), 0.7, 0.0))


def phantom_charge(rng):
    """The same ride heard from far away, lower and with an echo."""
    return hall(rng, mix((gallop(rng, 0.85, 4, 0.68), 0.8, 0.0), (sweep(rng, 0.85, 250, 800, 0.5), 0.8, 0.0)), 0.5)[:int(1.4 * RATE)]


# --- Undead ------------------------------------------------------------------------------------
def scythe_throw(rng):
    return mix((sweep(rng, 0.34, 1300, 420, 0.25), 1.0, 0.0), (ring(0.4, (980, 1540, 2310), 9), 0.16, 0.03))


def scythe_fly(rng):
    """The blade turning in the air: quick beats at the hand, slow ones at the far end, quick again."""
    seconds = 1.6
    t = times(seconds)
    pace = 7 + 9 * np.abs(1 - 2 * t / seconds)
    turn = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(pace) / RATE)
    air = noise(rng, seconds, 380, 1700)[:len(t)] * turn ** 2.2
    edge = noise(rng, seconds, 2100, 4300)[:len(t)] * turn ** 5
    near = 0.45 + 0.55 * np.abs(1 - 2 * t / seconds)
    return (air + 0.35 * edge) * near * np.clip(t / 0.05, 0, 1) * np.clip((seconds - t) / 0.08, 0, 1)


def scythe_catch(rng):
    return mix((thump(0.12, 300, 130, 45, 32), 0.9, 0.0), (ring(0.35, (880, 1390, 2140), 12), 0.35, 0.0),
               (noise(rng, 0.05, 700, 2800) * decay(0.05, 70), 0.4, 0.0))


# --- Brute -------------------------------------------------------------------------------------
def guard_up(rng):
    return mix(
        (thump(0.4, 130, 44, 20, 9, 2.2), 1.0, 0.0),
        (debris(rng, 0.45, 8, 200, 1500), 0.4, 0.02),
        (glide(0.6, 130, 262, (1.0, 0.6, 0.35, 0.2)) * decay(0.6, 3.5, 0.12), 0.4, 0.06))


def guard_break(rng):
    return mix(
        (thump(0.25, 230, 80, 30, 16, 2.0), 1.0, 0.0),
        (ring(0.6, (520, 815, 1290, 1870), 6), 0.4, 0.0),
        (shatter(rng, 0.75, 0.3, 14), 0.6, 0.05))


def brute_raise(rng):
    """The ground trembling under the 1 s wind-up of the shock."""
    t = times(0.98)
    rumble = noise(rng, 0.98, 32, 170)[:len(t)] * swell(0.98, 1.3)
    pebbles = [(noise(rng, 0.03, 700, 2600) * decay(0.03, 110), 0.12 + 0.2 * at, at) for at in np.sort(rng.random(16)) * 0.92]
    return mix((rumble, 1.0, 0.0), (glide(0.98, 62, 105, (1.0, 0.6, 0.4)) * swell(0.98, 1.8), 0.5, 0.0), *pebbles)


def brute_shock(rng):
    """The axe coming down, then slab after slab breaking out for 0.2 s."""
    slabs = [(mix((thump(0.2, 150 - 6 * i, 55, 26, 17, 1.9), 0.9, 0.0),
                  (noise(rng, 0.12, 250, 1700) * decay(0.12, 30), 0.6, 0.0)), 0.5, 0.03 + 0.024 * i) for i in range(8)]
    return mix((thump(0.7, 135, 36, 15, 6, 2.6), 1.0, 0.0), (noise(rng, 0.1, 700, 4200) * decay(0.1, 45), 0.4, 0.0),
               *slabs, (debris(rng, 0.9, 18, 200, 1800), 0.4, 0.18))


# --- Knight ------------------------------------------------------------------------------------
def knight_invuln(rng):
    return mix((ring(0.7, (660, 990, 1485, 2220), 5), 0.7, 0.0), (thump(0.2, 200, 90, 30, 18), 0.5, 0.0))


def knight_ward(rng):
    chord = mix(*[(bell(freq, 1.3), gain, at) for freq, gain, at in ((523.25, 0.8, 0.0), (659.26, 0.6, 0.05), (783.99, 0.6, 0.1))])
    return mix((chord, 0.8, 0.0), (pad(261.63, 1.2, 0.25, 0.6), 0.35, 0.0), (noise(rng, 0.6, 4500, 9000) * decay(0.6, 6, 0.08), 0.06, 0.02))


def ward_break(rng):
    return mix((shatter(rng, 1.25, 0.18, 9), 0.9, 0.0), (bell(1046.5, 0.5), 0.3, 0.0))


## name: (synth, peak, takes)
SOUNDS = {
    "grunt_windup": (grunt_windup, 0.6, 1), "grunt_slash": (grunt_slash, 0.85, 1), "grunt_stab": (grunt_stab, 0.85, 1),
    "archer_draw": (archer_draw, 0.7, 1), "archer_loose": (archer_loose, 0.8, 1), "archer_volley": (archer_volley, 0.85, 2),
    "sniper_draw": (sniper_draw, 0.7, 1), "sniper_lock": (sniper_lock, 0.75, 1), "sniper_shot": (sniper_shot, 0.92, 1),
    "assassin_gather": (assassin_gather, 0.7, 1), "assassin_dash": (assassin_dash, 0.85, 1),
    "bomber_fuse": (bomber_fuse, 0.7, 1), "bomber_leap": (bomber_leap, 0.75, 1), "bomber_dud": (bomber_dud, 0.7, 1),
    "bomb_throw": (bomb_throw, 0.75, 1), "fire_burst": (fire_burst, 0.9, 1), "cluster_split": (cluster_split, 0.9, 1),
    "seed_ticks": (seed_ticks, 0.6, 1), "seed_pop": (seed_pop, 0.8, 3),
    "rider_rear": (rider_rear, 0.8, 1), "rider_charge": (rider_charge, 0.85, 1), "rider_hit": (rider_hit, 0.95, 1),
    "rider_slash": (rider_slash, 0.88, 1), "phantom_rise": (phantom_rise, 0.7, 1), "phantom_charge": (phantom_charge, 0.8, 1),
    "scythe_throw": (scythe_throw, 0.82, 1), "scythe_fly": (scythe_fly, 0.75, 1), "scythe_catch": (scythe_catch, 0.8, 1),
    "guard_up": (guard_up, 0.88, 1), "guard_break": (guard_break, 0.92, 1), "brute_raise": (brute_raise, 0.8, 1),
    "brute_shock": (brute_shock, 0.95, 1),
    "knight_invuln": (knight_invuln, 0.75, 1), "knight_ward": (knight_ward, 0.8, 1), "ward_break": (ward_break, 0.75, 1),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    base.OUT = OUT
    wanted = sys.argv[1:] or list(SOUNDS)
    for index, (name, (synth, peak, takes)) in enumerate(SOUNDS.items()):
        if name not in wanted:
            continue
        # A seed of its own for each sound, so changing one leaves the others as they are.
        rng = np.random.default_rng(400 + index)
        for take in range(takes):
            signal = synth(rng, (1.0, 1.12, 0.9)[take]) if name == "seed_pop" else synth(rng)
            base.save(name if takes == 1 else "%s_%d" % (name, take + 1), signal, peak)


if __name__ == "__main__":
    main()
