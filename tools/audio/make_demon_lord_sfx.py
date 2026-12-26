"""Builds the Demon Lord's own sounds into audio/sfx/demon_lord/.

Three layers, each kept apart so that a sound says which of them it is about: steel, stone, bone and flesh for his body
and his sword; fire and pressed air for his power; whispers, reversed swells and a long room for the abyss. A wind-up
climbs and has no attack, a blow starts with its attack, so the two are never taken for each other.

Synthesised with the helpers of the other generators; the roars start from the CC0 Monster Cry already in the project
(audio/CREDITS.md), pitched far down.

Run from the project root: python tools/audio/make_demon_lord_sfx.py [name ...]
"""
import os
import sys
import zlib

import numpy as np

import make_bulwark_sfx as base
import make_chained_dragon_sfx as iron
from make_boss_sfx import growl, horn, rumble
from make_bulwark_sfx import RATE, band, cry, debris, decay, mix, noise, ring, sweep, thump, times
from make_combat_sfx import crunch

OUT = os.path.join(base.ROOT, "audio", "sfx", "demon_lord")
GREATSWORD = [87, 214, 391, 655, 1012, 1490, 2230]
CHAIN = [540, 1130, 1870, 2790, 4100]
SOUNDS = {}


def sound(name, peak=0.9):
    def keep(build):
        SOUNDS[name] = (build, peak)
        return build
    return keep


# --- The abyss -------------------------------------------------------------------------------

def hall(signal, seconds, wet, low=120, high=2600, seed=3):
    """The sound in a deep, dark room."""
    rng = np.random.default_rng(seed)
    t = times(seconds)
    room = band(rng.standard_normal(len(t)), low, high) * np.exp(-t * 5.5 / seconds)
    total = len(signal) + len(room)
    tail = np.fft.irfft(np.fft.rfft(signal, total) * np.fft.rfft(room, total), total)
    tail *= np.abs(signal).max() / (np.abs(tail).max() + 1e-9)
    dry = np.zeros(total)
    dry[:len(signal)] = signal
    return dry + wet * tail


def backwards(signal, seconds):
    """An echo that comes before its sound: swells up out of nothing and stops."""
    return hall(signal, seconds, 1.0)[::-1]


def whisper(rng, seconds, pace=5.0, low=False):
    """Many mouths, no words: breath shaped by vowels that never settle."""
    t = times(seconds)
    out = np.zeros(len(t))
    for voice in range(3):
        breath = rng.standard_normal(len(t))
        shape = np.zeros(len(t))
        at = rng.uniform(0, 0.15)
        while at < seconds - 0.06:
            length = rng.uniform(0.6, 1.4) / pace
            i = int(at * RATE)
            size = min(int(length * RATE), len(t) - i)
            formant = rng.choice([420, 640, 900, 1250]) * (0.6 if low else 1.0)
            piece = band(breath[i:i + size] * np.hanning(size), formant * 0.8, formant * 1.25)
            piece += 0.5 * band(breath[i:i + size] * np.hanning(size), formant * 2.3, formant * 3.1)
            shape[i:i + size] += piece / (np.abs(piece).max() + 1e-9) * rng.uniform(0.4, 1.0)
            at += length * rng.uniform(0.5, 1.1)
        out += shape
    fade = np.minimum(1.0, t / 0.1) * np.minimum(1.0, (seconds - t) / 0.2)
    return out / (np.abs(out).max() + 1e-9) * fade


def swell(rng, seconds, low, high, bend=2.0):
    """Air drawn in: noise that rises and brightens to its end."""
    out = sweep(rng, seconds, low, high, 0.96)
    return out * np.linspace(0, 1, len(out)) ** (bend - 1)


def drone(seconds, freq, end=None, rough=6.0):
    """A low tone with its own beat in it, bending from freq to end."""
    t = times(seconds)
    bend = freq * ((end or freq) / freq) ** (t / seconds)
    phase = 2 * np.pi * np.cumsum(bend) / RATE
    out = np.sin(phase) + 0.6 * np.sin(phase * 1.503) + 0.45 * np.sin(phase * 2.01) + 0.25 * np.sin(phase * 3.02)
    out *= 0.75 + 0.25 * np.sin(2 * np.pi * rough * t)
    return np.tanh(out * 1.3) * np.minimum(1.0, t / (seconds * 0.35)) * np.minimum(1.0, (seconds - t) / 0.12)


def tear(rng, seconds):
    """Space coming apart: a ripping crackle whose rips come faster and faster."""
    t = times(seconds)
    out = np.zeros(len(t))
    at = 0.0
    while at < seconds * 0.9:
        out_i = int(at * RATE)
        length = rng.uniform(0.012, 0.04)
        burst = noise(rng, length, rng.uniform(500, 1200), rng.uniform(2500, 6000)) * decay(length, 90)
        end = min(out_i + len(burst), len(out))
        out[out_i:end] += burst[:end - out_i] * rng.uniform(0.4, 1.0)
        at += rng.uniform(0.01, 0.07) * (1.3 - at / seconds)
    return out


def climb(signal, bend=1.0):
    """Makes a wind-up a wind-up: it grows all the way to its end."""
    return signal * np.linspace(0.06, 1, len(signal)) ** bend


def shelf(signal):
    """Takes the weight off the lowest octave and gives it to where a blow is heard to be hard: several of these play at
    once, and a small speaker has only the upper part of them."""
    spectrum = np.fft.rfft(signal)
    freq = np.fft.rfftfreq(len(signal), 1.0 / RATE)
    gain = 0.42 + 0.58 * np.clip((freq - 45) / 110, 0, 1)
    gain *= 1 + 0.9 * np.exp(-(np.log2(np.maximum(freq, 1) / 1900) / 1.1) ** 2)
    return np.fft.irfft(spectrum * gain, len(signal))


def heart(freq=52, gap=0.24):
    """Two knocks, pressed until a small speaker hears them too."""
    first = thump(0.3, freq * 2.6, freq, 30, 14, 4.0)
    second = thump(0.34, freq * 2.2, freq * 0.9, 26, 13, 3.5)
    return mix((first, 1.0, 0.0), (second, 0.75, gap))


# --- Bodies ----------------------------------------------------------------------------------

def steel(seconds, rate, pitch=1.0, partials=None):
    return ring(seconds, [f * pitch for f in (partials or GREATSWORD)], rate)


def hum(seconds, freq=87.0, climb=1.0):
    """A long blade that starts to shake in the hand."""
    t = times(seconds)
    share = t / seconds
    phase = 2 * np.pi * np.cumsum(freq * (1 + climb * 0.35 * share ** 2)) / RATE
    out = np.sin(phase) + 0.5 * np.sin(phase * 2.46) + 0.35 * np.sin(phase * 4.5) + 0.2 * np.sin(phase * 7.53)
    shake = 0.7 + 0.3 * np.sin(2 * np.pi * np.cumsum(9 + 16 * share) / RATE)
    return out * shake * share ** 1.3 * np.clip((seconds - t) / 0.03, 0, 1)


def flame(rng, seconds, low=140, high=1500, flutter=11):
    t = times(seconds)
    rough = band(rng.standard_normal(len(t)), 2, flutter)
    rough = 0.6 + 0.4 * rough / (np.abs(rough).max() + 1e-9)
    out = noise(rng, seconds, low, high)[:len(t)] * rough
    for _ in range(int(seconds * 9)):
        i = rng.integers(0, max(1, len(t) - 900))
        snap = noise(rng, 0.02, 1200, 5200) * decay(0.02, 220)
        out[i:i + len(snap)] += snap[:len(out) - i] * rng.uniform(0.15, 0.5)
    return out


def rising_fire(rng, seconds):
    t = times(seconds)
    return flame(rng, seconds, 220, 2600, 15) * (t / seconds) ** 1.8 * np.clip((seconds - t) / 0.03, 0, 1)


def stone(rng, pitch=1.0, count=7, seconds=0.35):
    """Rock splitting: a hard first crack and the ones that run out from it."""
    out = np.zeros(int((seconds + 0.2) * RATE))
    for i in range(count):
        at = 0.0 if i == 0 else rng.uniform(0.01, seconds) * (i / count)
        length = rng.uniform(0.03, 0.08)
        crack = noise(rng, length, 380 * pitch, rng.uniform(1800, 3600) * pitch) * decay(length, 60, 0.0008)
        j = int(at * RATE)
        out[j:j + len(crack)] += crack * (1.0 if i == 0 else rng.uniform(0.25, 0.6))
    return out


def slam(rng, pitch=1.0, length=0.9, hard=1.0):
    """Something far too heavy meets the ground. The attack is a crack, not a hum."""
    return mix(
        (noise(rng, 0.03, 700, 6500) * decay(0.03, 150, 0.0005), 0.9 * hard, 0.0),
        (stone(rng, pitch), 0.7 * hard, 0.004),
        (thump(length, 165 * pitch, 38 * pitch, 20, 5.0 / length, 3.2), 1.0, 0.0),
        (noise(rng, length, 50, 480) * decay(length, 5.5 / length, 0.01), 0.55, 0.012),
        (debris(rng, length * 1.2, 12, 500, 3500), 0.35, 0.08))


def links(rng, seconds, count, pitch=1.0, late=0.0):
    """Heavy iron links running over each other."""
    out = np.zeros(int((seconds + 0.3) * RATE))
    for i in range(count):
        share = rng.uniform(late, 1.0)
        length = rng.uniform(0.07, 0.2)
        hit = ring(length, [f * pitch * rng.uniform(0.85, 1.15) for f in CHAIN], 34)
        hit += 0.6 * noise(rng, length, 900, 5000)[:len(hit)] * decay(length, 90)[:len(hit)]
        j = int(share * seconds * RATE)
        out[j:j + len(hit)] += hit * rng.uniform(0.25, 0.9)
    return out


def bones(rng, count, seconds, pitch=1.0):
    out = np.zeros(int((seconds + 0.3) * RATE))
    for i in range(count):
        snap = mix((crunch(rng, pitch * rng.uniform(0.8, 1.3)), 0.8, 0.0),
                   (noise(rng, 0.018, 900, 4200) * decay(0.018, 200, 0.0005), 0.8, 0.0))
        j = int((i + rng.uniform(0, 0.7)) / count * seconds * RATE)
        out[j:j + len(snap)] += snap[:len(out) - j] * rng.uniform(0.5, 1.0)
    return out


def leather(rng, seconds):
    """A wing skin drawn tight: a creak that sticks and slips."""
    t = times(seconds)
    rate = 26 + 30 * (t / seconds)
    slip = np.maximum(0, np.sin(2 * np.pi * np.cumsum(rate) / RATE)) ** 6
    return noise(rng, seconds, 260, 1500)[:len(t)] * slip * np.hanning(len(t))


def beat(rng, pitch=1.0, seconds=0.55):
    """One stroke of a wing six metres long."""
    return mix((sweep(rng, seconds, 420 * pitch, 85 * pitch, 0.28), 1.0, 0.0),
               (thump(0.35, 120 * pitch, 46 * pitch, 18, 11, 1.6), 0.5, 0.06),
               (leather(rng, 0.3), 0.3, 0.0))


def roar(rng, pitch, seconds, far=0.5):
    voice = mix((cry(pitch, seconds), 1.0, 0.0), (cry(pitch * 1.48, seconds * 0.8), 0.4, 0.05),
                (growl(rng, seconds, 17, 27), 0.6, 0.0), (rumble(rng, seconds, 38, 190), 0.4, 0.0))
    voice = np.tanh(voice / np.abs(voice).max() * 2.2)
    return hall(voice, 1.1, far)


def swing(rng, seconds, pitch, peak=0.6):
    return mix((sweep(rng, seconds, 170 * pitch, 1500 * pitch, peak), 1.0, 0.0),
               (sweep(rng, seconds, 70 * pitch, 460 * pitch, peak), 0.9, 0.0),
               (steel(seconds, 7, 1.0) * np.hanning(int(seconds * RATE)), 0.16, 0.0))


def shards(rng, seconds, count, pitch=1.0):
    out = np.zeros(int((seconds + 0.3) * RATE))
    for i in range(count):
        length = rng.uniform(0.05, 0.16)
        hit = ring(length, [f * pitch * rng.uniform(0.8, 1.3) for f in (1250, 2110, 3340)], 40)
        j = int((i / count) ** 1.6 * seconds * RATE)
        out[j:j + len(hit)] += hit * rng.uniform(0.2, 0.7) * (1 - 0.6 * i / count)
    return out


# --- Stage 1: steel and stone ------------------------------------------------------------------

@sound("sword_windup", 0.75)
def _(rng):
    return climb(mix((hum(1.1), 0.8, 0.0), (rising_fire(rng, 1.1), 0.7, 0.0), (drone(1.1, 48, 72, 9), 0.3, 0.0)), 0.6)


@sound("sword_windup_light", 0.65)
def _(rng):
    return mix((hum(0.9, 104, 1.4), 0.8, 0.0), (links(rng, 0.7, 5, 0.5) * 0.5, 0.35, 0.0), (rising_fire(rng, 0.9), 0.4, 0.0))


@sound("cleave_swing", 0.85)
def _(rng):
    return swing(rng, 0.38, 0.8, 0.7)


@sound("sweep_swing", 0.85)
def _(rng):
    return mix((swing(rng, 0.6, 1.0, 0.5), 1.0, 0.0), (sweep(rng, 0.7, 60, 230, 0.5), 0.6, 0.0))


@sound("fist_swing", 0.75)
def _(rng):
    return sweep(rng, 0.32, 520, 110, 0.55)


@sound("cleave_impact", 0.98)
def _(rng):
    return mix((slam(rng, 0.95, 1.0), 1.0, 0.0), (steel(1.1, 5.5), 0.55, 0.0), (flame(rng, 0.8) * decay(0.8, 5), 0.35, 0.05))


@sound("sweep_end", 0.75)
def _(rng):
    return mix((thump(0.3, 150, 60, 26, 13, 2.2), 0.8, 0.0), (noise(rng, 0.05, 700, 4500) * decay(0.05, 80), 0.6, 0.0),
               (shards(rng, 0.45, 12), 0.45, 0.04))


@sound("fists_windup", 0.65)
def _(rng):
    return climb(mix((swell(rng, 0.85, 130, 900), 0.9, 0.0), (drone(0.85, 58, 116, 13), 0.5, 0.0)))


@sound("fists_impact", 0.98)
def _(rng):
    return mix((slam(rng, 1.0, 0.8), 1.0, 0.0), (slam(rng, 1.16, 0.7, 0.9), 0.85, 0.055), (rumble(rng, 1.1, 36, 170, 0.1), 0.4, 0.05))


@sound("chain_windup", 0.6)
def _(rng):
    # Heavy links wound round the wrist: the chained dragon's iron (make_chained_dragon_sfx).
    return mix((iron.run(0.9, lambda s: 6 + 26 * s, 1.7, 0.45, 0.1), 0.9, 0.0), (swell(rng, 1.0, 120, 800), 0.45, 0.0))


@sound("chain_throw", 0.8)
def _(rng):
    return mix((sweep(rng, 0.34, 200, 1500, 0.4), 0.7, 0.0), (iron.run(0.3, lambda s: 80, 1.4, 0.5, 0.08), 0.9, 0.0))


@sound("chain_hit", 0.88)
def _(rng):
    return mix((iron.strike(2.3, 0.7, 0.55, 0.8), 1.0, 0.0), (thump(0.25, 170, 60, 30, 15, 2.4), 0.8, 0.0),
               (iron.run(0.35, lambda s: 40 * (1 - s) + 6, 1.6, 0.45, 0.1), 0.6, 0.06))


@sound("chain_miss", 0.75)
def _(rng):
    return mix((stone(rng, 1.0, 5, 0.2), 0.8, 0.0), (thump(0.25, 150, 56, 28, 15), 0.7, 0.0),
               (iron.run(0.5, lambda s: 44 * (1 - s) ** 1.4 + 4, 1.6, 0.4, 0.1), 0.8, 0.02))


@sound("plant_windup", 0.8)
def _(rng):
    return climb(mix((hum(1.5, 78, 1.6), 0.8, 0.0), (rising_fire(rng, 1.5), 0.8, 0.0), (drone(1.5, 40, 80, 7), 0.45, 0.0)))


@sound("plant_impact", 1.0)
def _(rng):
    burst = flame(rng, 1.0, 90, 1900, 13) * decay(1.0, 3.5, 0.03)
    return mix((slam(rng, 0.85, 1.1), 1.0, 0.0), (steel(1.4, 4.2, 0.86), 0.6, 0.0), (stone(rng, 0.9, 11, 0.6), 0.55, 0.05), (burst, 0.7, 0.04))


@sound("throne_fire", 0.6)
def _(rng):
    # Burns for the four seconds of the ring, a throat somewhere in it, and is sucked down at the end.
    t = times(4.0)
    fire = flame(rng, 4.0, 95, 1100, 9)[:len(t)] * np.minimum(1.0, t / 0.4) * np.clip((4.0 - t) / 0.7, 0, 1)
    throat = growl(rng, 3.4, 13, 19) * 0.45
    return mix((fire, 1.0, 0.0), (throat, 0.6, 0.2), (sweep(rng, 0.7, 900, 90, 0.5), 0.55, 3.3))


@sound("charge_windup", 0.75)
def _(rng):
    # The point of the sword is dragged through the stone behind him, and the weight goes on his front foot.
    t = times(1.1)
    grind = noise(rng, 1.1, 420, 2400)[:len(t)] * (0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(21 + 26 * t) / RATE)) * (t / 1.1)
    return climb(mix((grind, 0.6, 0.0), (hum(1.1, 78, 1.2), 0.5, 0.0), (growl(rng, 1.0, 15, 26), 0.6, 0.05)), 0.5)


@sound("lunge", 0.92)
def _(rng):
    # The blade goes first and sings; he is only the weight behind it.
    t = times(0.75)
    song = steel(0.75, 3.2, 1.5)[:len(t)] * np.minimum(1, t / 0.05)
    return mix((sweep(rng, 0.7, 160, 2100, 0.35), 1.0, 0.0), (sweep(rng, 0.7, 60, 420, 0.45), 0.9, 0.0), (song, 0.5, 0.0), (thump(0.3, 150, 48, 26, 13, 2.6), 0.8, 0.0))


@sound("hammer_windup", 0.7)
def _(rng):
    # A block of stone leaves the ground, and hangs.
    t = times(1.2)
    drag = noise(rng, 0.5, 160, 1200) * np.hanning(int(0.5 * RATE))
    return climb(mix((drag, 0.5, 0.0), (swell(rng, 1.2, 70, 620), 0.9, 0.0), (drone(1.2, 44, 70, 9), 0.6, 0.0), (rising_fire(rng, 1.2), 0.4, 0.0)), 0.6)


@sound("hammer_impact", 1.0)
def _(rng):
    # Heavier than his fists and duller than his sword: one blow, a bell of iron in it, and the ground after it.
    return mix((slam(rng, 0.72, 1.3, 1.1), 1.0, 0.0), (iron.strike(3.4, 0.5, 0.5, 0.9), 0.5, 0.0), (stone(rng, 0.8, 14, 0.7), 0.7, 0.03),
               (rumble(rng, 1.4, 32, 140, 0.1), 0.6, 0.04), (debris(rng, 1.0, 14, 260, 2000), 0.3, 0.15))


@sound("sword_stuck", 0.95)
def _(rng):
    # It bites, and the whole length of the blade goes on shaking in the stone.
    t = times(1.5)
    shiver = steel(1.5, 2.6, 1.25)[:len(t)] * (0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(17 - 5 * t / 1.5) / RATE))
    return mix((stone(rng, 0.95, 9, 0.3), 0.9, 0.0), (thump(0.4, 190, 58, 24, 11, 2.8), 0.9, 0.0), (shiver, 0.6, 0.02), (debris(rng, 0.8, 9, 400, 2600), 0.3, 0.15))


@sound("side_open", 0.7)
def _(rng):
    # A seam of the plate gives, and what burns under it can be heard.
    return mix((stone(rng, 1.5, 3, 0.08), 0.8, 0.0), (steel(0.45, 12, 1.9), 0.4, 0.0), (flame(rng, 0.8, 300, 2400, 14) * decay(0.8, 4, 0.06), 0.5, 0.04))


@sound("plate_off", 0.95)
def _(rng):
    # Rivets, the plate torn from its strap, and the clang of it on the stone a moment later.
    return mix((noise(rng, 0.03, 900, 6000) * decay(0.03, 130, 0.0005), 0.8, 0.0), (tear(rng, 0.22), 0.6, 0.0), (thump(0.35, 180, 58, 24, 11, 2.6), 0.9, 0.0),
               (steel(0.9, 6, 1.4), 0.55, 0.01), (cry(0.5, 0.7), 0.4, 0.08), (steel(0.5, 12, 1.85), 0.45, 0.52), (thump(0.2, 160, 70, 32, 20), 0.5, 0.52))


@sound("pillar_fall", 0.95)
def _(rng):
    # It cracks through at the foot, groans over, and is down after 0.85 seconds (pillar_fall.gd).
    t = times(0.8)
    groan = noise(rng, 0.8, 110, 620)[:len(t)] * np.maximum(0, np.sin(2 * np.pi * np.cumsum(13 + 34 * (t / 0.8) ** 2) / RATE)) ** 3
    down = mix((slam(rng, 0.78, 1.1), 1.0, 0.0), (stone(rng, 0.8, 14, 0.7), 0.7, 0.02), (debris(rng, 1.3, 22, 260, 2200), 0.5, 0.1))
    return mix((stone(rng, 0.9, 8, 0.25), 0.7, 0.0), (thump(0.3, 150, 52, 26, 13, 2.2), 0.6, 0.0), (groan, 0.5, 0.05), (down, 1.0, 0.85))


# --- Stage 2: the rite ---------------------------------------------------------------------------
# The two grounds of the sun sound as unlike as they look: what burns at his feet is fire, low; what burns far off is a
# choir of glass, high.

def choir(rng, seconds, notes, waver=4.5):
    """Voices with no mouth: thin tones that lean on each other."""
    t = times(seconds)
    out = np.zeros(len(t))
    for note in notes:
        for off in (0.994, 1.0, 1.007):
            bend = note * off * (1 + 0.006 * np.sin(2 * np.pi * waver * t + rng.uniform(0, 6.28)))
            out += np.sin(2 * np.pi * np.cumsum(bend) / RATE + rng.uniform(0, 6.28))
    return out / (3 * len(notes))


@sound("sun_near", 0.75)
def _(rng):
    return climb(mix((rising_fire(rng, 1.8), 1.0, 0.0), (drone(1.8, 41, 82, 8), 0.6, 0.0), (growl(rng, 1.7, 12, 22), 0.35, 0.05)), 0.7)


@sound("sun_far", 0.62)
def _(rng):
    t = times(1.8)
    voices = choir(rng, 1.8, (392, 466, 587), 5.5) * (t / 1.8) ** 1.2 * np.clip((1.8 - t) / 0.04, 0, 1)
    return hall(mix((voices, 1.0, 0.0), (swell(rng, 1.8, 500, 3200), 0.5, 0.0), (whisper(rng, 1.8, 7), 0.35, 0.0)), 0.6, 0.3, 300, 5000)


@sound("sun_burn", 0.95)
def _(rng):
    burst = flame(rng, 1.2, 80, 1500, 12) * decay(1.2, 3.2, 0.02)
    return mix((slam(rng, 0.9, 0.9), 0.9, 0.0), (burst, 1.0, 0.02), (sweep(rng, 0.7, 900, 90, 0.2), 0.6, 0.0))


@sound("sun_burst", 0.95)
def _(rng):
    # All round and far out: no one point it comes from, and splinters that fall for a while.
    wave = mix((sweep(rng, 1.0, 2200, 130, 0.12), 1.0, 0.0), (thump(0.7, 170, 40, 16, 6, 2.8), 0.9, 0.0), (shards(rng, 1.0, 26, 0.8), 0.5, 0.05))
    return hall(mix((wave, 1.0, 0.0), (choir(rng, 0.9, (196, 233, 294)) * decay(0.9, 4), 0.35, 0.0)), 1.1, 0.4, 100, 4000)


@sound("sun_rises", 0.85)
def _(rng):
    low = drone(2.4, 33, 66, 4)
    return hall(mix((low, 0.9, 0.0), (horn(55, 2.4, 0.5), 0.4, 0.0), (choir(rng, 2.4, (131, 196, 233), 3) * np.hanning(int(2.4 * RATE)), 0.6, 0.0),
                    (backwards(noise(rng, 0.5, 300, 2500), 1.0), 0.4, 0.3)), 1.2, 0.45)


@sound("stone_rise", 0.85)
def _(rng):
    t = times(0.5)
    grind = noise(rng, 0.5, 160, 1300)[:len(t)] * (0.6 + 0.4 * np.sin(2 * np.pi * 34 * t)) * np.hanning(len(t))
    return mix((grind, 0.9, 0.0), (stone(rng, 1.0, 9, 0.35), 0.7, 0.0), (thump(0.35, 130, 50, 24, 12, 2.4), 0.8, 0.38), (debris(rng, 0.7, 10, 400, 2600), 0.3, 0.3))


@sound("pit_draw", 0.75)
def _(rng):
    # The ground breathes in for two and a half seconds, in pulls that come faster.
    t = times(2.5)
    pulls = 0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(1.6 + 3.4 * (t / 2.5) ** 2) / RATE - 1.57)
    air = swell(rng, 2.5, 70, 900, 1.7)[:len(t)] * pulls
    return mix((air, 1.0, 0.0), (drone(2.5, 58, 34, 5), 0.6, 0.0), (whisper(rng, 2.4, 5, True), 0.3, 0.0), (debris(rng, 2.3, 26, 500, 3000)[::-1], 0.22, 0.0))


@sound("pit_burst", 1.0)
def _(rng):
    return mix((slam(rng, 0.7, 1.4), 1.0, 0.0), (sweep(rng, 0.9, 160, 1600, 0.25), 0.7, 0.0), (stone(rng, 0.85, 14, 0.6), 0.7, 0.03),
               (shards(rng, 0.8, 16, 0.7), 0.35, 0.06), (rumble(rng, 1.4, 34, 150, 0.1), 0.5, 0.03))


@sound("rift_windup", 0.7)
def _(rng):
    crackle = tear(rng, 1.15)
    return climb(mix((crackle, 0.6, 0.0), (drone(1.15, 52, 104, 11), 0.6, 0.0), (rumble(rng, 1.15, 40, 220), 0.5, 0.0)), 0.8)


@sound("rift_open", 0.95)
def _(rng):
    # One crack that runs away from him six ways at once.
    out = [(slam(rng, 1.05, 0.7), 0.9, 0.0), (tear(rng, 0.5)[::-1], 0.6, 0.0)]
    for i in range(6):
        out.append((stone(rng, 1.0 + 0.12 * i, 3, 0.1), 0.65 - 0.07 * i, 0.03 + 0.045 * i))
    return mix(*out, (shards(rng, 0.5, 14, 0.75), 0.4, 0.12))


@sound("chains_windup", 0.8)
def _(rng):
    # The slack is gathered in, all of it, and holds: the last quarter only strains.
    return climb(mix((iron.run(1.35, lambda s: 8 + 44 * s, 1.8, 0.45, 0.1), 0.8, 0.0), (iron.drag(1.4, 1.6), 0.4, 0.0),
               (iron.strain(0.75, 20, 62, 1.4), 0.5, 1.15), (drone(1.9, 46, 60, 8), 0.5, 0.0), (swell(rng, 1.9, 90, 700), 0.4, 0.0)), 0.6)


@sound("chains_fan", 0.95)
def _(rng):
    out = [(sweep(rng, 0.5, 170, 1500, 0.35), 0.9, 0.0), (thump(0.4, 150, 48, 22, 10, 2.6), 0.8, 0.02)]
    for i in range(5):
        out.append((iron.strike(rng.uniform(1.8, 2.6), 0.6, 0.35, 0.6), 0.5, 0.26 + 0.035 * i))
    return mix(*out, (iron.run(0.6, lambda s: 95 * (1 - s) + 8, 1.6, 0.45, 0.1), 0.8, 0.02))


@sound("chains_take", 0.9)
def _(rng):
    # They come up out of the ground round the fox, close, and are pulled tight at 0.42.
    return mix((stone(rng, 1.1, 6, 0.15), 0.6, 0.0), (iron.run(0.42, lambda s: 30 + 60 * s, 1.5, 0.5, 0.1), 0.8, 0.0),
               (iron.strike(2.6, 0.7, 0.7, 0.9), 1.0, 0.42), (thump(0.25, 150, 60, 30, 16, 2.4), 0.6, 0.42), (iron.strain(0.8, 26, 48, 1.5), 0.45, 0.46))


@sound("chains_cut", 1.0)
def _(rng):
    # The greatsword goes through iron and does not stop.
    return mix((noise(rng, 0.03, 800, 7000) * decay(0.03, 140, 0.0005), 1.0, 0.0), (iron.snap(1.3), 0.9, 0.0), (slam(rng, 0.9, 1.0), 0.9, 0.01),
               (steel(1.3, 4.5, 1.1), 0.5, 0.0), (iron.run(0.6, lambda s: 46 * (1 - s) ** 1.3 + 4, 1.5, 0.45, 0.14), 0.6, 0.14))


@sound("gate_cast", 0.7)
def _(rng):
    return hall(mix((drone(1.5, 44, 66, 5), 0.8, 0.0), (whisper(rng, 1.4, 4), 0.45, 0.0), (swell(rng, 1.5, 90, 700), 0.5, 0.0)), 0.9, 0.35)


@sound("gate_open", 0.8)
def _(rng):
    return hall(mix((tear(rng, 1.2), 0.8, 0.0), (drone(1.6, 72, 36, 4), 0.8, 0.0), (sweep(rng, 1.4, 1200, 110, 0.7), 0.4, 0.0)), 1.2, 0.4)


@sound("soul_absorb", 0.8)
def _(rng):
    t = times(0.3)
    warm = np.sin(2 * np.pi * np.cumsum(240 + 260 * t / 0.3) / RATE) * decay(0.3, 11, 0.01)
    return mix((heart(56, 0.2), 1.0, 0.03), (warm, 0.35, 0.0), (noise(rng, 0.05, 400, 2600) * decay(0.05, 70), 0.4, 0.0))


# --- Stage 3: the true body ----------------------------------------------------------------------

@sound("wing_windup", 0.7)
def _(rng):
    return mix((bones(rng, 5, 0.55, 1.1), 0.7, 0.0), (leather(rng, 0.8), 0.6, 0.05), (swell(rng, 0.9, 120, 1000), 1.1, 0.0))


@sound("wing_beat", 0.9)
def _(rng):
    return beat(rng, 0.9, 0.6)


@sound("wing_dash", 0.85)
def _(rng):
    return mix((sweep(rng, 0.65, 230, 1300, 0.6), 1.0, 0.0), (sweep(rng, 0.65, 75, 330, 0.6), 0.8, 0.0))


@sound("wing_close", 0.8)
def _(rng):
    return mix((beat(rng, 1.25, 0.35), 1.0, 0.0), (bones(rng, 3, 0.12, 1.2), 0.5, 0.05), (sweep(rng, 0.3, 380, 2100, 0.3), 0.5, 0.02))


@sound("leap_air", 0.55)
def _(rng):
    return climb(mix((sweep(rng, 1.5, 240, 700, 0.8), 0.9, 0.0), (drone(1.5, 42, 84, 6), 0.5, 0.0)))


@sound("pounce_impact", 1.0)
def _(rng):
    grown = mix((stone(rng, 1.2, 9, 0.35), 0.9, 0.0), (bones(rng, 5, 0.3, 0.8), 0.6, 0.0))
    return mix((slam(rng, 0.8, 1.1), 1.0, 0.0), (slam(rng, 0.92, 0.9), 0.8, 0.06), (grown, 0.6, 0.12), (rumble(rng, 1.3, 34, 150, 0.1), 0.45, 0.04))


@sound("kneel", 0.8)
def _(rng):
    return mix((slam(rng, 1.25, 0.45, 0.6), 0.9, 0.0), (bones(rng, 3, 0.25, 0.8), 0.5, 0.03), (growl(rng, 1.3, 15, 10), 0.6, 0.35))


@sound("breath", 0.4)
def _(rng):
    return mix((sweep(rng, 0.55, 260, 700, 0.5), 0.7, 0.0), (growl(rng, 0.7, 16, 12), 0.7, 0.45), (sweep(rng, 0.7, 600, 180, 0.3), 0.6, 0.5))


@sound("eye_windup", 0.75)
def _(rng):
    speech = backwards(whisper(rng, 1.3, 5), 0.9)[:int(2.0 * RATE)]
    return climb(mix((speech, 1.0, 0.0), (drone(2.0, 36, 74, 5), 0.6, 0.0), (swell(rng, 2.0, 80, 900), 0.4, 0.0)), 0.7)


@sound("eye_open", 0.75)
def _(rng):
    t = times(0.5)
    wet = np.zeros(len(t))
    for _ in range(9):
        length = rng.uniform(0.05, 0.11)
        x = times(length)
        drop = np.sin(2 * np.pi * np.cumsum(rng.uniform(130, 330) * (1 + 2.2 * x / length)) / RATE) * np.hanning(len(x))
        i = rng.integers(0, len(t) - len(x))
        wet[i:i + len(x)] += drop
    return hall(mix((tear(rng, 0.45), 0.7, 0.0), (wet, 0.5, 0.05), (noise(rng, 0.5, 180, 900) * np.hanning(int(0.5 * RATE)), 0.4, 0.0)), 0.7, 0.35)


@sound("eye_lock", 0.5)
def _(rng):
    t = times(0.8)
    climb = 620 * (2.2 ** (t / 0.8))
    tone = np.sin(2 * np.pi * np.cumsum(climb) / RATE) + 0.6 * np.sin(2 * np.pi * np.cumsum(climb * 1.012) / RATE)
    return hall(tone * (t / 0.8) ** 1.4 * np.clip((0.8 - t) / 0.02, 0, 1), 0.4, 0.4, 400, 4000)


@sound("eye_hit", 1.0)
def _(rng):
    # The blow, and then the world heard through water.
    t = times(1.5)
    deaf = np.sin(2 * np.pi * 196 * t) * np.exp(-t * 2.2) + 0.5 * np.sin(2 * np.pi * 203 * t) * np.exp(-t * 2.0)
    pulse = mix((noise(rng, 0.05, 500, 7000) * decay(0.05, 80, 0.0005), 1.0, 0.0), (thump(0.9, 240, 36, 14, 5.5, 3.2), 1.0, 0.0))
    return mix((pulse, 1.0, 0.0), (deaf, 0.28, 0.08), (noise(rng, 1.4, 40, 260) * decay(1.4, 3, 0.05), 0.5, 0.05))


@sound("eye_close", 0.7)
def _(rng):
    return hall(mix((thump(0.2, 170, 80, 30, 18), 0.8, 0.0), (crunch(rng, 0.8), 0.6, 0.0), (shards(rng, 0.4, 8, 0.7), 0.4, 0.04)), 1.3, 0.55)


@sound("ruin_start", 0.95)
def _(rng):
    return mix((roar(rng, 0.38, 1.8, 0.7), 1.0, 0.1), (heart(46, 0.26), 0.8, 0.0), (drone(2.2, 34, 50, 4), 0.6, 0.0))


@sound("ruin_blast", 0.9)
def _(rng):
    return mix((noise(rng, 0.04, 600, 6500) * decay(0.04, 110, 0.0005), 0.9, 0.0), (stone(rng, 1.15, 10, 0.3), 0.9, 0.0),
               (thump(0.45, 210, 56, 24, 10, 2.8), 0.9, 0.0), (shards(rng, 0.4, 10, 0.75), 0.4, 0.05))


@sound("ruin_last", 1.0)
def _(rng):
    return mix((slam(rng, 0.68, 1.6), 1.0, 0.0), (slam(rng, 0.8, 1.2), 0.8, 0.06), (stone(rng, 0.8, 16, 0.9), 0.6, 0.1),
               (roar(rng, 0.42, 1.5, 0.6), 0.55, 0.25), (rumble(rng, 2.0, 30, 130, 0.15), 0.6, 0.05))


@sound("power_return", 0.7)
def _(rng):
    return mix((swell(rng, 1.15, 140, 1500, 2.2), 0.8, 0.0), (heart(48, 0.26), 1.0, 1.2))


@sound("echo_left", 0.55)
def _(rng):
    # The end of a blow, played before it: his shape stays behind.
    return backwards(mix((sweep(rng, 0.25, 900, 200, 0.3), 0.8, 0.0), (whisper(rng, 0.3, 9), 0.5, 0.0)), 0.6)


@sound("echo_dash", 0.65)
def _(rng):
    return hall(mix((sweep(rng, 0.55, 200, 1000, 0.55), 1.0, 0.0), (whisper(rng, 0.5, 9), 0.5, 0.0)), 0.8, 0.6)


@sound("echo_strike", 0.8)
def _(rng):
    # A blow heard through a wall: its body and its room, and none of its edge.
    return hall(mix((thump(0.6, 140, 42, 18, 7, 2.6), 1.0, 0.0), (noise(rng, 0.5, 60, 700) * decay(0.5, 8, 0.004), 0.7, 0.0), (shards(rng, 0.4, 8, 0.7), 0.3, 0.05)), 0.9, 0.55)


@sound("wave_out", 0.9)
def _(rng):
    t = times(0.9)
    run = noise(rng, 0.9, 90, 1300)[:len(t)] * np.minimum(1, t / 0.05) * np.exp(-t * 2.6) * (0.7 + 0.3 * np.sin(2 * np.pi * 17 * t))
    return mix((run, 1.0, 0.0), (thump(0.5, 160, 44, 20, 8, 2.6), 0.8, 0.0), (stone(rng, 1.0, 12, 0.6), 0.5, 0.03), (flame(rng, 0.8) * decay(0.8, 4), 0.4, 0.04))


@sound("breath_draw", 0.8)
def _(rng):
    # He draws breath: it goes in through the ribs, and something lights at the bottom of it.
    t = times(1.5)
    air = sweep(rng, 1.5, 180, 1400, 0.9)
    rattle_in = growl(rng, 1.4, 22, 12)[::-1]
    return climb(mix((air, 1.0, 0.0), (rattle_in, 0.5, 0.05), (rising_fire(rng, 1.5), 0.6, 0.0), (bones(rng, 5, 0.8, 0.9), 0.3, 0.1),
                     (np.sin(2 * np.pi * np.cumsum(70 * 2 ** (t / 1.5)) / RATE), 0.25, 0.0)), 0.7)


@sound("breath_beam", 0.9)
def _(rng):
    # As long as the beam turns, 2.6 seconds, and it does not swell: it is on, and then it is off.
    seconds = 2.7
    t = times(seconds)
    shape = np.minimum(1.0, t / 0.03) * np.clip((seconds - t) / 0.18, 0, 1)
    fire = flame(rng, seconds, 110, 2100, 19)[:len(t)]
    core = np.tanh((np.sin(2 * np.pi * np.cumsum(82 + 3 * np.sin(2 * np.pi * 5.1 * t)) / RATE)
                    + 0.7 * np.sin(2 * np.pi * np.cumsum(123.5 + 4 * np.sin(2 * np.pi * 3.7 * t)) / RATE)) * 1.6)
    voice = growl(rng, seconds, 24, 28)[:len(t)]
    start = mix((noise(rng, 0.05, 500, 6000) * decay(0.05, 80, 0.0005), 1.0, 0.0), (thump(0.5, 200, 50, 20, 8, 3.0), 1.0, 0.0))
    return mix((fire * shape, 1.0, 0.0), (core * shape, 0.4, 0.0), (voice * shape[:len(voice)], 0.45, 0.0), (start, 0.9, 0.0))


@sound("breath_end", 0.7)
def _(rng):
    return mix((sweep(rng, 0.9, 1300, 110, 0.12), 1.0, 0.0), (growl(rng, 0.9, 18, 9), 0.5, 0.1), (debris(rng, 0.8, 8, 300, 1800), 0.25, 0.1))


@sound("ruin_gather", 0.9)
def _(rng):
    # Three and a half seconds with nowhere to go: a heart under it that runs faster, and all sound sucked out at the end.
    seconds = 3.5
    out = [(swell(rng, seconds, 60, 1500, 2.2), 0.8, 0.0), (drone(seconds, 33, 88, 7), 0.6, 0.0), (whisper(rng, seconds, 6), 0.35, 0.0)]
    at, gap = 0.1, 0.62
    while at < seconds - 0.35:
        out.append((heart(50, min(0.2, gap * 0.42)), 0.3 + 0.55 * at / seconds, at))
        at += gap
        gap = max(gap * 0.87, 0.26)
    whole = mix(*out)[:int(seconds * RATE)]
    left = np.clip((seconds - np.arange(len(whole)) / RATE) / 0.09, 0, 1)
    return whole * np.linspace(0.25, 1, len(whole)) * left


@sound("reap_gone", 0.65)
def _(rng):
    # Every light and every sound of him goes in at one point.
    return mix((swell(rng, 0.55, 200, 2200, 2.4), 0.9, 0.0), (thump(0.4, 90, 34, 18, 9, 2.4), 0.8, 0.52), (hall(whisper(rng, 0.5, 9), 0.9, 0.6), 0.5, 0.4))


@sound("eyes_flash", 0.65)
def _(rng):
    # Two eyes: two tones a hair apart, and a breath behind them.
    t = times(0.55)
    pair = (np.sin(2 * np.pi * 311 * t) + np.sin(2 * np.pi * 329.6 * t)) * decay(0.55, 7, 0.004)
    return hall(mix((pair, 0.6, 0.0), (thump(0.3, 130, 55, 24, 13, 2.4), 0.8, 0.0), (whisper(rng, 0.3, 10), 0.4, 0.0)), 0.8, 0.45)


@sound("eyes_last", 0.9)
def _(rng):
    # The third is no third of the same: higher, hard, and it says now.
    t = times(0.5)
    pair = (np.sin(2 * np.pi * 622 * t) + np.sin(2 * np.pi * 659.3 * t) + 0.6 * np.sin(2 * np.pi * 933 * t)) * decay(0.5, 6, 0.001)
    return mix((noise(rng, 0.03, 1200, 7000) * decay(0.03, 140, 0.0004), 0.9, 0.0), (pair, 0.6, 0.0), (steel(0.6, 8, 2.1), 0.6, 0.0), (steel(0.5, 9, 3.4), 0.4, 0.0), (thump(0.3, 200, 60, 26, 13, 2.8), 0.9, 0.0))


@sound("reap_miss", 0.8)
def _(rng):
    return mix((sweep(rng, 0.4, 300, 1900, 0.35), 0.9, 0.0), (bones(rng, 4, 0.14, 1.1), 0.7, 0.1), (growl(rng, 0.9, 20, 12), 0.6, 0.3))


@sound("fist_takes", 0.9)
def _(rng):
    return mix((thump(0.3, 190, 60, 30, 14, 2.8), 1.0, 0.0), (noise(rng, 0.05, 400, 3200) * decay(0.05, 70, 0.001), 0.7, 0.0), (bones(rng, 4, 0.18, 0.9), 0.6, 0.02),
               (leather(rng, 0.4), 0.5, 0.05))


@sound("maw_bites", 1.0)
def _(rng):
    # The ribs shut on it, and for a moment there is only that.
    shut = mix((crunch(rng, 0.55), 1.0, 0.0), (bones(rng, 6, 0.16, 0.7), 0.9, 0.0), (thump(0.7, 210, 36, 16, 6, 3.2), 1.0, 0.0))
    return mix((shut, 1.0, 0.0), (growl(rng, 1.0, 18, 30), 0.6, 0.12), (hall(whisper(rng, 0.7, 9), 0.9, 0.6), 0.4, 0.1))


@sound("maw_throws", 0.9)
def _(rng):
    return mix((sweep(rng, 0.45, 260, 1700, 0.5), 1.0, 0.0), (cry(0.55, 0.8), 0.6, 0.0), (beat(rng, 0.9, 0.5), 0.6, 0.02))


# --- Between the stages --------------------------------------------------------------------------

@sound("armour_crack", 0.95)
def _(rng):
    out = [(slam(rng, 1.2, 0.5, 1.0), 0.8, 0.0), (steel(0.9, 6, 1.5), 0.5, 0.0), (drone(2.4, 40, 82, 6), 0.4, 0.1)]
    for i in range(6):
        at = 0.35 + 1.9 * (i / 6) ** 0.8
        out.append((mix((stone(rng, 1.5, 3, 0.08), 1.0, 0.0), (steel(0.3, 16, 2.0), 0.4, 0.0)), 0.3 + 0.07 * i, at))
    return mix(*out)


@sound("armour_burst", 1.0)
def _(rng):
    # Plates off their hinges, one after another, a horn under it, and the voice once the last is gone.
    out = [(horn(58, 2.6, 0.35), 0.45, 0.0), (roar(rng, 0.5, 1.6, 0.6), 0.9, 0.7)]
    for i in range(6):
        out.append((mix((noise(rng, 0.03, 900, 6000) * decay(0.03, 130, 0.0005), 0.8, 0.0), (steel(0.5, 10, 1.3 + 0.12 * (i % 3)), 0.5, 0.0),
                        (thump(0.3, 170, 62, 26, 13, 2.4), 0.6, 0.0)), 0.55 + 0.09 * i, 0.1 * i))
    return mix(*out)


@sound("plate_clank", 0.7)
def _(rng):
    return mix((steel(0.5, 13, 1.9), 0.7, 0.0), (thump(0.2, 170, 72, 34, 20, 2.0), 0.8, 0.0), (noise(rng, 0.03, 900, 5000) * decay(0.03, 130), 0.5, 0.0))


@sound("body_opens", 0.95)
def _(rng):
    return mix((bones(rng, 12, 1.0, 0.75), 0.9, 0.0), (leather(rng, 0.9), 0.6, 0.25), (heart(48, 0.24), 0.7, 0.05), (heart(52, 0.22), 0.8, 0.62),
               (growl(rng, 1.2, 14, 24), 0.6, 0.0), (drone(1.3, 38, 64, 5), 0.4, 0.0))


@sound("wings_out", 1.0)
def _(rng):
    return mix((beat(rng, 0.75, 0.7), 0.9, 0.0), (roar(rng, 0.42, 1.9, 0.7), 1.0, 0.1), (horn(49, 2.4, 0.3), 0.4, 0.0))


@sound("fall", 0.95)
def _(rng):
    return mix((roar(rng, 0.36, 1.9, 0.8), 1.0, 0.0), (bones(rng, 9, 0.8, 0.7), 0.5, 0.2), (heart(44, 0.3), 0.7, 1.5))


@sound("fall_body", 0.95)
def _(rng):
    return hall(mix((slam(rng, 0.62, 1.2, 0.8), 1.0, 0.0), (bones(rng, 12, 0.7, 0.6), 0.45, 0.03), (leather(rng, 0.7), 0.5, 0.05),
                    (steel(0.7, 9, 0.8), 0.3, 0.12), (debris(rng, 0.8, 8, 200, 1800), 0.35, 0.15)), 0.9, 0.3)


@sound("burn_out", 0.9)
def _(rng):
    # He burns, those he ate get away, and what is left of him goes up at two seconds.
    burning = flame(rng, 2.1) * np.linspace(0.35, 1.0, len(times(2.1)))
    end = mix((slam(rng, 0.5, 1.2, 0.5), 1.0, 0.0), (flame(rng, 1.0) * decay(1.0, 3.5), 0.9, 0.0), (whisper(rng, 1.2, 6), 0.35, 0.05))
    return mix((burning, 0.5, 0.0), (whisper(rng, 2.2, 7), 0.6, 0.1), (backwards(steel(0.5, 6, 0.6), 1.3), 0.45, 0.7),
               (hall(end, 1.2, 0.5), 1.0, 2.0))


# --- What he sounds like when he does nothing ------------------------------------------------------

for _index, _pitch in enumerate((1.0, 0.92, 1.08)):
    @sound("step_armour_%d" % (_index + 1), 0.7)
    def _(rng, pitch=_pitch):
        return mix((thump(0.3, 130 * pitch, 50 * pitch, 26, 14, 2.4), 1.0, 0.0), (steel(0.3, 18, 1.7 * pitch), 0.35, 0.01),
                   (noise(rng, 0.05, 400, 2600) * decay(0.05, 70), 0.4, 0.0), (links(rng, 0.12, 3, 0.55), 0.2, 0.05))

    @sound("step_rite_%d" % (_index + 1), 0.5)
    def _(rng, pitch=_pitch):
        return hall(mix((thump(0.22, 140 * pitch, 66 * pitch, 26, 18), 0.8, 0.0), (whisper(rng, 0.3, 10), 0.3, 0.02)), 0.6, 0.45)

    @sound("step_flesh_%d" % (_index + 1), 0.75)
    def _(rng, pitch=_pitch):
        return mix((thump(0.38, 110 * pitch, 42 * pitch, 20, 11, 2.6), 1.0, 0.0), (crunch(rng, 0.75 * pitch), 0.5, 0.01),
                   (noise(rng, 0.12, 180, 1100) * decay(0.12, 28), 0.4, 0.01))


@sound("idle_armour", 0.35)
def _(rng):
    t = times(1.6)
    creak = noise(rng, 1.6, 300, 1300)[:len(t)] * np.maximum(0, np.sin(2 * np.pi * np.cumsum(17 + 9 * np.sin(2 * np.pi * 0.6 * t)) / RATE)) ** 5
    return mix((creak * np.hanning(len(t)), 0.5, 0.0), (growl(rng, 1.4, 13, 11), 0.7, 0.2), (steel(0.4, 12, 1.3), 0.12, 0.9))


@sound("idle_rite", 0.35)
def _(rng):
    return hall(mix((whisper(rng, 1.8, 4, True), 1.0, 0.0), (drone(1.9, 55, 52, 3), 0.35, 0.0)), 0.9, 0.5)


@sound("idle_flesh", 0.4)
def _(rng):
    return mix((growl(rng, 1.0, 14, 18), 0.8, 0.0), (sweep(rng, 0.9, 500, 170, 0.4), 0.5, 0.8), (leather(rng, 0.5), 0.4, 0.5), (growl(rng, 0.9, 12, 9), 0.6, 0.9))


@sound("heart", 0.6)
def _(rng):
    return heart(50, 0.23)


def main():
    os.makedirs(OUT, exist_ok=True)
    base.OUT = OUT
    wanted = sys.argv[1:] or list(SOUNDS)
    for name in wanted:
        build, peak = SOUNDS[name]
        # A seed of its own: making one again leaves the others as they were.
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        iron.RNG = rng
        signal = build(rng)
        # Low rumble below what a speaker can do only eats the room for the rest.
        signal = shelf(band(signal - signal.mean(), 28, 14000))
        signal = signal / (np.abs(signal).max() + 1e-9)
        # The peaks are pressed a little, so that a blow is loud and not only tall.
        signal = np.tanh(signal * 1.7) / np.tanh(1.7)
        quiet = np.abs(signal) > 0.004
        signal = signal[:len(signal) - int(np.argmax(quiet[::-1])) + int(0.02 * RATE)]
        base.save(name, signal, peak)
    print(len(wanted), "sounds in", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
