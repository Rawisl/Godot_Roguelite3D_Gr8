"""Builds the Brood Queen's own sounds into audio/sfx/brood_queen/.

Every large sound has three layers: a short one where it starts or strikes, a body that tells how heavy it is, and a tail
that burns out, crumbles or hums. Fire is dry and full of small snaps; her body is low, with bone knocking in it; the nest
is wet shell and bone; the cover is glass that hums; what she eats is drawn in backwards. The names with _loop join onto
themselves.

Synthesised with the helpers of the other generators; the roars start from the CC0 Monster Cry already in the project
(audio/CREDITS.md), pitched down, and the whelps' cries from the same one pitched up.

Run from the project root: python tools/audio/make_brood_queen_sfx.py [name ...]
"""
import os
import sys
import zlib

import numpy as np

import make_bulwark_sfx as base
from make_boss_sfx import growl, rumble
from make_bulwark_sfx import RATE, band, cry, debris, decay, mix, noise, ring, sweep, thump, times
from make_combat_sfx import crunch

OUT = os.path.join(base.ROOT, "audio", "sfx", "brood_queen")
GLASS = [523, 1181, 1907, 2843, 4021]
SOUNDS = {}


def sound(name, peak=0.9):
    def keep(build):
        SOUNDS[name] = (build, peak)
        return build
    return keep


# --- What they are made of --------------------------------------------------------------------

def flame(rng, seconds, low=160, high=1900, flutter=12, snaps=14):
    """Dry fire: a rough breath with small explosions in it."""
    t = times(seconds)
    rough = band(rng.standard_normal(len(t)), 2, flutter)
    out = noise(rng, seconds, low, high)[:len(t)] * (0.6 + 0.4 * rough / (np.abs(rough).max() + 1e-9))
    for _ in range(int(seconds * snaps)):
        i = rng.integers(0, max(1, len(t) - 900))
        snap = noise(rng, 0.018, 1300, 6000) * decay(0.018, 240, 0.0005)
        out[i:i + len(snap)] += snap[:len(out) - i] * rng.uniform(0.2, 0.75)
    return out


def drawn(signal, bend=1.8):
    """It grows all the way to its end: a wind-up is never taken for a blow."""
    return signal * np.linspace(0.04, 1, len(signal)) ** bend


def dying(signal, bend=1.6):
    return signal * np.linspace(1, 0, len(signal)) ** bend


def embers(rng, seconds, count):
    out = np.zeros(int((seconds + 0.05) * RATE))
    for i in range(count):
        snap = noise(rng, 0.02, 1500, 7000) * decay(0.02, 230, 0.0005)
        j = int((i / count) ** 1.4 * seconds * RATE)
        out[j:j + len(snap)] += snap * rng.uniform(0.2, 0.8) * (1 - 0.7 * i / count)
    return out


def split(rng, pitch=1.0, count=6, seconds=0.3):
    """Stone or shell giving way: a hard first crack and the ones that run out from it."""
    out = np.zeros(int((seconds + 0.2) * RATE))
    for i in range(count):
        at = 0.0 if i == 0 else rng.uniform(0.01, seconds) * i / count
        length = rng.uniform(0.02, 0.07)
        crack = noise(rng, length, 420 * pitch, rng.uniform(2000, 4200) * pitch) * decay(length, 70, 0.0006)
        j = int(at * RATE)
        out[j:j + len(crack)] += crack * (1.0 if i == 0 else rng.uniform(0.25, 0.65))
    return out


def bones(rng, count, seconds, pitch=1.0):
    out = np.zeros(int((seconds + 0.4) * RATE))
    for i in range(count):
        snap = crunch(rng, pitch * rng.uniform(0.7, 1.2))
        j = int((i + rng.uniform(0, 0.7)) / count * seconds * RATE)
        out[j:j + len(snap)] += snap[:len(out) - j] * rng.uniform(0.4, 1.0)
    return out


def wet(rng, seconds, pitch=1.0):
    """Something alive that shifts in a shell: slow bubbles under a skin."""
    t = times(seconds)
    out = np.zeros(len(t))
    at = 0.0
    while at < seconds - 0.12:
        length = rng.uniform(0.05, 0.12)
        s = times(length)
        rise = 110 * pitch * (1 + 2.2 * (s / length) ** 2)
        blob = np.sin(2 * np.pi * np.cumsum(rise) / RATE) * np.hanning(len(s))
        i = int(at * RATE)
        out[i:i + len(blob)] += blob * rng.uniform(0.3, 1.0)
        at += rng.uniform(0.04, 0.14)
    return out + 0.35 * noise(rng, seconds, 200, 900)[:len(t)] * np.abs(out)


def drone(seconds, freq, end=None, rough=6.0):
    t = times(seconds)
    phase = 2 * np.pi * np.cumsum(freq * ((end or freq) / freq) ** (t / seconds)) / RATE
    out = np.sin(phase) + 0.6 * np.sin(phase * 1.503) + 0.4 * np.sin(phase * 2.01) + 0.2 * np.sin(phase * 3.02)
    out *= 0.75 + 0.25 * np.sin(2 * np.pi * rough * t)
    return np.tanh(out * 1.2) * np.minimum(1.0, t / (seconds * 0.3)) * np.minimum(1.0, (seconds - t) / 0.12)


def room(rng, signal, seconds, wet_share, low=120, high=2600):
    t = times(seconds)
    walls = band(rng.standard_normal(len(t)), low, high) * np.exp(-t * 5.5 / seconds)
    total = len(signal) + len(walls)
    tail = np.fft.irfft(np.fft.rfft(signal, total) * np.fft.rfft(walls, total), total)
    out = tail * (np.abs(signal).max() / (np.abs(tail).max() + 1e-9)) * wet_share
    out[:len(signal)] += signal
    return out


def slam(rng, pitch=1.0, length=0.8, hard=1.0):
    return mix((noise(rng, 0.03, 700, 6500) * decay(0.03, 150, 0.0005), 0.9 * hard, 0.0), (split(rng, pitch), 0.65 * hard, 0.004),
               (thump(length, 160 * pitch, 40 * pitch, 20, 5.0 / length, 3.0), 1.0, 0.0), (debris(rng, length * 1.2, 12, 500, 3500), 0.35, 0.07))


def whoomp(rng, seconds, pitch=1.0):
    """Fire catching all at once."""
    return mix((thump(0.45, 130 * pitch, 44 * pitch, 14, 8, 2.4), 0.9, 0.0), (dying(flame(rng, seconds, 120 * pitch, 2600)), 1.0, 0.0),
               (sweep(rng, min(0.3, seconds), 300 * pitch, 2400 * pitch, 0.3), 0.6, 0.0))


def roar(rng, pitch, seconds, far=0.45):
    voice = mix((cry(pitch, seconds), 1.0, 0.0), (cry(pitch * 1.42, seconds * 0.8), 0.45, 0.05), (growl(rng, seconds, 18, 28), 0.6, 0.0), (rumble(rng, seconds, 40, 200), 0.4, 0.0))
    return room(rng, np.tanh(voice / np.abs(voice).max() * 2.0), 1.0, far)


def chirp(rng, pitch, seconds):
    return cry(pitch, seconds) * (0.8 + 0.2 * np.sin(2 * np.pi * 19 * times(seconds))[:len(cry(pitch, seconds))])


def glass(seconds, rate, pitch=1.0):
    return ring(seconds, [f * pitch for f in GLASS], rate)


def hum(seconds, freq):
    """What the cover sounds like while it is drawn out: a clear tone with a slow beat."""
    t = times(seconds)
    return (np.sin(2 * np.pi * freq * t) + np.sin(2 * np.pi * freq * 1.006 * t) + 0.5 * np.sin(2 * np.pi * freq * 2.257 * t)) * np.hanning(len(t)) ** 0.5


def stroke(rng, pitch=1.0, seconds=0.5):
    """One beat of a wing."""
    return mix((sweep(rng, seconds, 460 * pitch, 85 * pitch, 0.28), 1.0, 0.0), (thump(0.32, 125 * pitch, 46 * pitch, 18, 11, 1.7), 0.6, 0.05))


def joined(signal, seconds):
    """Cut to a length whose end runs into its beginning."""
    size = int(seconds * RATE)
    over = min(len(signal) - size, int(0.4 * RATE))
    out = signal[:size].copy()
    fade = np.linspace(0, 1, over)
    out[:over] = out[:over] * np.sqrt(fade) + signal[size:size + over] * np.sqrt(1 - fade)
    return out


# --- Claw ---------------------------------------------------------------------------------------

@sound("claw_windup", 0.6)
def _(rng):
    scrape = noise(rng, 0.3, 700, 3200) * np.hanning(int(0.3 * RATE)) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 34 * times(0.3))))
    return mix((drawn(flame(rng, 0.7, 260, 3400, 16)), 1.0, 0.0), (scrape, 0.5, 0.04), (growl(rng, 0.6, 14, 20) * 0.6, 0.5, 0.05))


@sound("claw_impact", 0.92)
def _(rng):
    # Three nails, each a moment after the last.
    cuts = [(sweep(rng, 0.2, 900 * p, 4200 * p, 0.35), 0.75, d) for p, d in ((1.0, 0.0), (1.18, 0.026), (0.86, 0.055))]
    return mix(*cuts, (slam(rng, 1.15, 0.55), 1.0, 0.03), (split(rng, 0.7, 9, 0.35), 0.5, 0.13), (whoomp(rng, 0.45, 1.3), 0.5, 0.05), (embers(rng, 0.9, 16), 0.35, 0.35))


# --- Tail ---------------------------------------------------------------------------------------

@sound("tail_windup", 0.6)
def _(rng):
    return mix((drawn(rumble(rng, 0.85, 40, 260)), 1.0, 0.0), (bones(rng, 6, 0.65, 0.8), 0.6, 0.05), (drawn(flame(rng, 0.85, 200, 2000)), 0.5, 0.0))


@sound("tail_swing", 0.85)
def _(rng):
    return mix((sweep(rng, 0.62, 90, 900, 0.45), 1.0, 0.0), (sweep(rng, 0.55, 45, 300, 0.45), 0.9, 0.02), (flame(rng, 0.55, 200, 2400) * np.hanning(int(0.55 * RATE)), 0.5, 0.05))


@sound("tail_impact", 0.95)
def _(rng):
    club = ring(0.5, [96, 233, 418, 702, 1105], 9)
    return mix((slam(rng, 0.8, 1.0), 1.0, 0.0), (club, 0.45, 0.0), (whoomp(rng, 0.7), 0.7, 0.02), (sweep(rng, 0.6, 60, 260, 0.25), 0.8, 0.05), (split(rng, 0.75, 14, 0.4), 0.6, 0.08), (embers(rng, 1.0, 18), 0.3, 0.4))


# --- Breath and what it leaves ----------------------------------------------------------------------

@sound("breath_windup", 0.7)
def _(rng):
    inhale = sweep(rng, 1.25, 120, 900, 0.95)
    return mix((inhale, 0.9, 0.0), (drawn(flame(rng, 1.3, 200, 3000, 16, 22), 2.2), 0.9, 0.0), (drawn(drone(1.3, 44, 92, 9), 1.4), 0.4, 0.0))


@sound("breath_fire", 0.95)
def _(rng):
    pour = flame(rng, 0.75, 70, 1500, 18, 8)
    high = flame(rng, 0.75, 1400, 6500, 22, 30)
    held = np.clip(times(0.75) / 0.03, 0, 1) * np.clip((0.75 - times(0.75)) / 0.22, 0, 1)
    return mix((whoomp(rng, 0.5, 0.8), 1.0, 0.0), (pour[:len(held)] * held, 1.0, 0.03), (high[:len(held)] * held, 0.4, 0.03), (rumble(rng, 0.9, 32, 120), 0.7, 0.0),
               (slam(rng, 0.9, 0.5, 0.4), 0.4, 0.14), (dying(flame(rng, 0.9, 200, 2200)), 0.4, 0.65), (embers(rng, 0.9, 18), 0.4, 0.8))


@sound("burn_loop", 0.5)
def _(rng):
    return joined(flame(rng, 3.6, 180, 1700, 9, 12), 3.0)


# --- Nest -----------------------------------------------------------------------------------------

@sound("nest_open", 0.75)
def _(rng):
    return mix((bones(rng, 9, 0.7, 0.75), 0.8, 0.0), (split(rng, 0.6, 8, 0.6), 0.5, 0.1), (drawn(wet(rng, 1.05, 0.8)), 0.9, 0.05), (drawn(drone(1.05, 58, 74, 5)), 0.5, 0.0))


@sound("egg_throw", 0.6)
def _(rng):
    return mix((thump(0.16, 210, 90, 25, 22, 1.5), 0.7, 0.0), (wet(rng, 0.16, 1.4), 0.5, 0.0), (sweep(rng, 0.42, 320, 1500, 0.35), 0.9, 0.03))


@sound("egg_land", 0.8)
def _(rng):
    return mix((slam(rng, 1.25, 0.45, 0.7), 1.0, 0.0), (wet(rng, 0.25, 0.7), 0.5, 0.03), (split(rng, 1.1, 7, 0.3), 0.6, 0.05), (dying(drone(0.7, 72, 60, 11)), 0.3, 0.12))


@sound("egg_wake", 0.4)
def _(rng):
    return mix((wet(rng, 0.6, 1.1), 0.9, 0.0), (split(rng, 1.7, 3, 0.35), 0.45, 0.2), (drone(0.7, 96, 104, 13), 0.35, 0.0))


@sound("egg_break", 0.55)
def _(rng):
    cracks = [(split(rng, 1.5 + 0.12 * i, 3, 0.1), 0.35 + 0.08 * i, 1.1 * (i / 8) ** 0.7) for i in range(9)]
    return mix(*cracks, (drawn(drone(1.3, 110, 190, 17)), 0.4, 0.0), (drawn(wet(rng, 1.2, 1.5)), 0.4, 0.05))


@sound("hatch", 0.8)
def _(rng):
    return mix((split(rng, 1.35, 14, 0.28), 1.0, 0.0), (whoomp(rng, 0.4, 1.5), 0.7, 0.03), (wet(rng, 0.25, 1.2), 0.4, 0.02), (chirp(rng, 2.6, 0.55), 0.55, 0.16), (embers(rng, 0.5, 8), 0.3, 0.3))


@sound("kindle_windup", 0.7)
def _(rng):
    eggs = [(drawn(drone(0.55, f, f * 1.15, 12), 0.8), 0.35, d) for f, d in ((98, 0.35), (123, 0.55), (147, 0.72))]
    return mix((drawn(flame(rng, 1.2, 220, 2800, 15, 20), 2.0), 1.0, 0.0), (sweep(rng, 1.1, 130, 700, 0.95), 0.6, 0.0), *eggs)


@sound("nest_blast", 0.9)
def _(rng):
    return mix((split(rng, 1.2, 9, 0.16), 0.7, 0.0), (whoomp(rng, 0.8, 0.95), 1.0, 0.03), (slam(rng, 1.0, 0.6, 0.5), 0.6, 0.03), (dying(flame(rng, 0.9, 200, 2400)), 0.4, 0.4))


@sound("clutch_windup", 0.8)
def _(rng):
    return mix((bones(rng, 13, 0.95, 0.65), 0.8, 0.0), (drawn(wet(rng, 1.3, 0.65)), 0.9, 0.0), (drawn(drone(1.35, 46, 80, 7), 1.2), 0.8, 0.0), (drawn(flame(rng, 1.3, 180, 2400)), 0.6, 0.0))


@sound("clutch_link", 0.92)
def _(rng):
    return mix((roar(rng, 0.62, 1.1, 0.4), 0.9, 0.0), (thump(1.1, 92, 41, 9, 3.4, 2.6), 0.9, 0.0), (drone(1.6, 82, 80, 6), 0.7, 0.05), (whoomp(rng, 0.7, 0.9), 0.6, 0.0))


# --- Calling ----------------------------------------------------------------------------------------

@sound("call_roar", 0.95)
def _(rng):
    return mix((drawn(growl(rng, 0.65, 13, 22)), 0.5, 0.0), (roar(rng, 0.55, 1.5, 0.6), 1.0, 0.6))


@sound("portal_open", 0.75)
def _(rng):
    return mix((drawn(sweep(rng, 1.3, 180, 2100, 0.96)), 0.7, 0.0), (drone(2.4, 52, 58, 4), 0.7, 0.2), (whoomp(rng, 0.7, 0.75), 0.9, 1.25), (flame(rng, 1.4, 240, 1500) * np.hanning(int(1.4 * RATE)), 0.4, 1.1))


@sound("whelp_out", 0.7)
def _(rng):
    return mix((whoomp(rng, 0.35, 1.7), 0.9, 0.0), (thump(0.18, 260, 110, 24, 18, 1.6), 0.6, 0.0), (chirp(rng, 2.9, 0.42), 0.5, 0.08))


@sound("portal_close", 0.75)
def _(rng):
    return mix((drawn(sweep(rng, 0.45, 1600, 180, 0.95), 1.2), 1.0, 0.0), (thump(0.4, 180, 40, 15, 10, 2.6), 0.9, 0.42), (embers(rng, 0.4, 8), 0.3, 0.46))


# --- Cover ------------------------------------------------------------------------------------------

@sound("cover_windup", 0.6)
def _(rng):
    return mix((stroke(rng, 0.8, 0.55), 0.9, 0.0), (drawn(hum(0.8, 392)), 0.45, 0.0), (drawn(hum(0.5, 588)), 0.3, 0.3))


@sound("ward_up", 0.7)
def _(rng):
    return mix((glass(1.4, 3.6, 0.5), 0.9, 0.0), (glass(0.9, 6, 0.75), 0.4, 0.05), (hum(1.3, 196), 0.6, 0.0), (thump(0.3, 160, 70, 18, 12, 1.5), 0.5, 0.0))


@sound("ward_hit", 0.7)
def _(rng):
    return mix((glass(0.7, 7, 0.82), 1.0, 0.0), (thump(0.2, 230, 110, 20, 18, 1.5), 0.6, 0.0), (hum(0.4, 294), 0.3, 0.02))


@sound("ward_break", 0.65)
def _(rng):
    chips = [(glass(rng.uniform(0.12, 0.35), 20, rng.uniform(0.8, 2.0)), rng.uniform(0.25, 0.7) * (1 - i / 16), 0.5 * (i / 13) ** 1.5) for i in range(13)]
    return mix(*chips, (split(rng, 1.9, 5, 0.12), 0.4, 0.0))


# --- Devouring ----------------------------------------------------------------------------------------

@sound("devour_windup", 0.7)
def _(rng):
    soul = np.sin(2 * np.pi * np.cumsum(620 + 260 * np.linspace(0, 1, RATE) ** 2 + 24 * np.sin(2 * np.pi * 5.5 * times(1.0))) / RATE)
    return mix((drawn(sweep(rng, 1.0, 1500, 240, 0.95)), 0.8, 0.0), (drawn(soul), 0.16, 0.0), (drawn(drone(1.0, 55, 82, 9)), 0.7, 0.0), (growl(rng, 0.7, 16, 26), 0.4, 0.2))


@sound("bite", 0.92)
def _(rng):
    return mix((crunch(rng, 0.7), 1.0, 0.0), (thump(0.4, 170, 52, 22, 9, 3.0), 1.0, 0.0), (wet(rng, 0.3, 0.6), 0.7, 0.02), (sweep(rng, 0.5, 1800, 200, 0.8)[::-1] * 0.7, 0.5, 0.1), (growl(rng, 0.6, 22, 14), 0.5, 0.15))


@sound("feed", 0.6)
def _(rng):
    tone = mix((hum(1.1, 247), 0.6, 0.0), (hum(1.0, 311), 0.45, 0.08), (hum(0.9, 370), 0.35, 0.16))
    return mix((tone, 0.8, 0.0), (sweep(rng, 0.8, 300, 1300, 0.6), 0.35, 0.0), (wet(rng, 0.5, 1.6), 0.25, 0.1))


# --- Flight -------------------------------------------------------------------------------------------

@sound("take_off", 0.88)
def _(rng):
    return mix((rumble(rng, 0.5, 40, 240), 0.5, 0.0), (stroke(rng, 0.62, 0.8), 1.0, 0.45), (debris(rng, 0.8, 12, 400, 2600), 0.4, 0.6), (slam(rng, 1.0, 0.4, 0.4), 0.4, 0.55))


for take, pitch in ((1, 0.8), (2, 0.87), (3, 0.74)):
    sound("wing_beat_%d" % take, 0.6)(lambda rng, p=pitch: stroke(rng, p, 0.42))


@sound("wind_loop", 0.45)
def _(rng):
    t = times(3.6)
    gusts = band(rng.standard_normal(len(t)), 0.4, 3)
    return joined(noise(rng, 3.6, 180, 850)[:len(t)] * (0.6 + 0.4 * gusts / np.abs(gusts).max()), 3.0)


@sound("drop_fall", 0.45)
def _(rng):
    return mix((sweep(rng, 0.38, 2200, 500, 0.85), 0.8, 0.0), (flame(rng, 0.38, 300, 2600) * np.linspace(0.3, 1, int(0.38 * RATE)), 0.6, 0.0))


@sound("drop_land", 0.7)
def _(rng):
    return mix((whoomp(rng, 0.45, 1.35), 1.0, 0.0), (slam(rng, 1.4, 0.3, 0.5), 0.4, 0.0), (embers(rng, 0.5, 8), 0.3, 0.2))


@sound("land", 0.92)
def _(rng):
    return mix((slam(rng, 0.62, 1.1), 1.0, 0.0), (bones(rng, 5, 0.3, 0.6), 0.4, 0.04), (stroke(rng, 0.7, 0.5), 0.5, 0.0))


# --- Wrath and what she sounds like at rest ----------------------------------------------------------------

@sound("wrath_up", 0.8)
def _(rng):
    return mix((thump(0.7, 88, 38, 10, 5, 2.4), 0.8, 0.0), (whoomp(rng, 0.8, 0.8), 0.8, 0.05), (cry(0.7, 0.8), 0.7, 0.05), (growl(rng, 0.8, 20, 28), 0.4, 0.0))


@sound("wrath_full", 0.95)
def _(rng):
    return mix((thump(1.3, 80, 33, 8, 2.8, 3.0), 1.0, 0.0), (roar(rng, 0.5, 1.7, 0.6), 1.0, 0.08), (whoomp(rng, 1.2, 0.7), 0.7, 0.05))


@sound("wrath_blow", 0.7)
def _(rng):
    return mix((dying(flame(rng, 0.8, 70, 900, 20, 6)), 1.0, 0.0), (growl(rng, 0.7, 24, 16), 0.6, 0.0), (thump(0.6, 70, 34, 10, 6, 2.5), 0.6, 0.0))


for take, pitch in ((1, 0.72), (2, 0.8), (3, 0.66)):
    sound("step_%d" % take, 0.6)(lambda rng, p=pitch: mix((thump(0.34, 120 * p, 42 * p, 20, 11, 2.4), 1.0, 0.0), (debris(rng, 0.3, 6, 400, 2200), 0.35, 0.02), (crunch(rng, 0.5 * p), 0.25, 0.01)))


@sound("idle_1", 0.4)
def _(rng):
    return mix((growl(rng, 1.4, 11, 15), 0.8, 0.0), (sweep(rng, 1.1, 420, 130, 0.4), 0.5, 0.9), (wet(rng, 0.8, 0.6), 0.3, 0.4))


@sound("idle_2", 0.4)
def _(rng):
    return mix((bones(rng, 4, 0.8, 0.6), 0.4, 0.0), (growl(rng, 1.2, 15, 10), 0.8, 0.3), (flame(rng, 1.5, 200, 1200) * np.hanning(int(1.5 * RATE)), 0.3, 0.0))


@sound("fall", 0.95)
def _(rng):
    # Laid along what is seen (BroodQueenDeath): the cry, her chest, a last look at the eggs, all of her, the fire, the end.
    souls = [(glass(0.9, 5, p), 0.12, 3.15 + 0.15 * i) for i, p in enumerate((0.5, 0.6, 0.67, 0.75, 0.9, 1.0, 1.2))]
    return mix((roar(rng, 0.6, 1.2, 0.6), 1.0, 0.0), (bones(rng, 5, 0.4, 0.6), 0.5, 0.6), (slam(rng, 0.7, 0.9), 0.8, 1.0), (cry(0.42, 0.9) * np.hanning(len(cry(0.42, 0.9))), 0.4, 1.4),
               (slam(rng, 0.52, 1.4), 1.0, 2.3), (split(rng, 0.8, 10, 0.5), 0.4, 2.35), (thump(0.4, 110, 45, 18, 9, 2.2), 0.6, 2.62), (drawn(flame(rng, 1.8, 130, 2400, 13, 20), 1.2), 0.7, 2.7), *souls,
               (whoomp(rng, 1.2, 0.62), 1.1, 4.25), (dying(drone(1.6, 60, 44, 4)), 0.4, 4.3), (embers(rng, 1.4, 22), 0.3, 4.4))


def main():
    os.makedirs(OUT, exist_ok=True)
    base.OUT = OUT
    wanted = sys.argv[1:] or list(SOUNDS)
    for name in wanted:
        build, peak = SOUNDS[name]
        # A seed of its own: making one again leaves the others as they were.
        signal = build(np.random.default_rng(zlib.crc32(name.encode())))
        signal = band(signal - signal.mean(), 30, 14000)
        signal = np.tanh(signal / (np.abs(signal).max() + 1e-9) * 1.6) / np.tanh(1.6)
        if name.endswith("_loop"):
            write_loop(name, signal, peak)
            continue
        quiet = np.abs(signal) > 0.004
        base.save(name, signal[:len(signal) - int(np.argmax(quiet[::-1])) + int(0.02 * RATE)], peak)
    print(len(wanted), "sounds in", os.path.normpath(OUT))


def write_loop(name, signal, peak):
    """No fade at its end: it runs on into its beginning."""
    import wave
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((signal * peak / np.abs(signal).max() * 32767).astype(np.int16).tobytes())


if __name__ == "__main__":
    main()
