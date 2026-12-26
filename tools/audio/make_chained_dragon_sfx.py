"""Makes the Chained Dragon's sounds in audio/sfx/chained_dragon/: synthesized with numpy, no recordings.

Usage: python tools/audio/make_chained_dragon_sfx.py [name ...]
Needs numpy, scipy and ffmpeg on PATH. Its world is dry and heavy: struck iron, chains under load, weight on the ground,
a throat. Fire is only ever heat on metal. A big blow is built in four layers: the crack of the contact, a low body,
debris that comes down, and what rings on after it.

A chain is many heavy links that knock, slide and bind (strike, run, drag, strain), crowded and uneven. What makes them
steel and not plastic is above 1.5 kHz: a hard contact, and high partials that go on ringing.
"""

import sys
import zlib
from pathlib import Path

import numpy as np
from scipy.signal import fftconvolve

from sfx_synth import SR, band, churn, export_ogg, highpass, lowpass

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "chained_dragon"
RNG = np.random.default_rng(20261224)
# Partials of a bar and of a ring of iron: never a clean chord.
BAR = (1.0, 2.76, 5.40, 8.93)
RING = (1.0, 1.58, 2.24, 2.92, 3.73, 5.1)


def times(seconds):
    return np.arange(int(seconds * SR)) / SR


def silence(seconds):
    return np.zeros(int(seconds * SR))


def noise(seconds, low, high):
    return band(RNG.standard_normal(int(seconds * SR)), low, high)


def decay(seconds, rate, attack=0.002):
    t = times(seconds)
    return np.minimum(t / attack, 1.0) * np.exp(-t * rate)


def swell(seconds, up, down=None):
    """Up over a share of its length, down over the rest."""
    s = times(seconds) / seconds
    return np.where(s < up, s / up, np.maximum(1.0 - (s - up) / (1.0 - up), 0.0) ** (down or 1.0))


def add(track, at, sound, level=1.0):
    start = int(at * SR)
    end = min(start + len(sound), len(track))
    if end > start:
        track[start:end] += sound[:end - start] * level


def tone(freqs):
    return np.sin(2 * np.pi * np.cumsum(freqs) / SR)


def glide(seconds, start, end, power=1.0):
    return tone(start + (end - start) * (times(seconds) / seconds) ** power)


# --- Iron --------------------------------------------------------------------------------------------------------------
def clang(seconds, base, rate, partials=RING, dull=0.6):
    """Struck iron: partials that die the faster the higher they are, and the tick of the contact."""
    t = times(seconds)
    y = np.zeros(len(t))
    for i, p in enumerate(partials):
        f = base * p * RNG.uniform(0.985, 1.015)
        y += np.sin(2 * np.pi * f * t + RNG.uniform(0, 6.28)) * np.exp(-t * rate * (1 + i * dull)) / (1 + i * 0.7)
    add(y, 0, noise(0.012, 1200, 9000) * decay(0.012, 300, 0.0004), 0.9)
    return y


# How a closed ring of steel swings: in its plane, out of it and in twist, each a little off the next.
LINK = (1.0, 1.09, 1.94, 2.83, 3.02, 4.17, 5.42, 5.71, 6.95, 8.77, 9.16, 10.9, 12.87, 13.4, 15.6, 17.7)


def strike(size=1.0, hard=0.6, ring=0.25, seconds=0.5):
    """One link on another. size 1 is as long as a hand; hard (0 to 1) is how bright the contact is; ring, how long it is
    free to sound before its neighbours choke it."""
    t = times(seconds)
    base = 500 / size * RNG.uniform(0.84, 1.2)
    top = 3000 + 3800 * hard
    choke = 26 * (1 - ring) ** 2
    y = np.zeros(len(t))
    for i, ratio in enumerate(LINK):
        f = base * ratio * RNG.uniform(0.975, 1.025)
        if f > 15000:
            break
        level = RNG.uniform(0.4, 1.0) * np.exp(-(f / top) ** 2) * min(1.0, (f / 900) ** 0.6)
        # Steel swallows little: even the high ones ring on for a good part of a second.
        fall = (4.5 + choke + 9.0 * (f / 4500) ** 1.2) * RNG.uniform(0.75, 1.3)
        # Never quite round, so every part of it beats against itself.
        for off in (-1, 1):
            y += np.sin(2 * np.pi * f * (1 + off * RNG.uniform(0.0008, 0.004)) * t + RNG.uniform(0, 6.28)) * np.exp(-t * fall) * level * 0.5
    y *= np.minimum(t / 0.0002, 1)
    add(y, 0, noise(0.004, 1500, 8000) * decay(0.004, 1100, 0.0001), 0.4 + 0.6 * hard)
    if size > 1.5:
        # A heavy one is held in lighter ones, and they answer.
        add(y, 0.002, strike(size * 0.5, hard * 0.8, ring * 0.7, seconds), 0.42)
    # It bounces before it lies still.
    out = y.copy()
    at, level = 0.0, 1.0
    for _ in range(RNG.integers(0, 3)):
        at += RNG.uniform(0.007, 0.022)
        level *= RNG.uniform(0.25, 0.5)
        add(out, at, y, level)
    return out


def run(seconds, rate, size=1.0, hard=0.5, ring=0.12, tail=0.35):
    """Links going by: rate(share) of them a second, in uneven bunches, a few heard far over the rest."""
    y = silence(seconds + tail)
    kinds = [strike(size * RNG.uniform(0.75, 1.3), hard * RNG.uniform(0.6, 1.2), ring, 0.35) for _ in range(18)]
    at = RNG.uniform(0, 0.02)
    while at < seconds:
        level = min(1.4, RNG.lognormal(-1.15, 0.65))
        spot = at
        for _ in range(1 if RNG.uniform() < 0.6 else RNG.integers(2, 5)):
            add(y, spot, kinds[RNG.integers(len(kinds))], level)
            spot += RNG.uniform(0.006, 0.02)
            level *= RNG.uniform(0.45, 0.95)
        at += RNG.uniform(0.35, 1.75) / max(rate(at / seconds), 0.5)
    return y


def rattle(seconds, count, size=1.0, shape=None, level=0.35):
    """A chain that is shaken; shape(share) is how dense the knocks are."""
    dense = shape or (lambda share: 1.0)
    return run(seconds, lambda share: count / seconds * 0.75 * dense(share), size * 1.1, tail=0.2) * level * 1.5


def drag(seconds, size=1.0):
    """Iron pulled over stone: grit through what the links let through, and the ground under it."""
    grit = noise(seconds, 700, 6500) * churn(RNG, int(seconds * SR), 34, 0.95)
    y = silence(seconds)
    for ratio in LINK[2:12]:
        f = 540 / size * ratio * RNG.uniform(0.95, 1.05)
        y += band(grit, f * 0.985, f * 1.015) * RNG.uniform(0.6, 1.2)
    return y * 2.6 + grit * 0.09 + noise(seconds, 60, 240) * churn(RNG, int(seconds * SR), 16, 0.8) * 0.2


def strain(seconds, start=16, end=62, size=1.0):
    """A chain pulled tight: it slips a hair, holds, slips again, ever faster, and all its length answers."""
    pulls = silence(seconds)
    at = 0.0
    while at < seconds:
        share = at / seconds
        pulls[int(at * SR)] = RNG.uniform(0.25, 1.0) * (0.35 + 0.65 * share)
        at += RNG.uniform(0.45, 1.6) / (start + (end - start) * share ** 1.4)
    t = times(0.5)
    slack, tight = np.zeros(len(t)), np.zeros(len(t))
    for ratio in LINK[:13]:
        f, turn = 300 / size * ratio * RNG.uniform(0.96, 1.04), RNG.uniform(0, 6.28)
        fade = np.exp(-t * (9 + 9 * (f / 5000)) * RNG.uniform(0.8, 1.3)) * np.exp(-(f / 3200) ** 2)
        fade = fade * np.minimum(t / 0.0008, 1)
        slack += np.sin(2 * np.pi * f * t + turn) * fade
        tight += np.sin(2 * np.pi * f * 1.32 * t + turn) * fade
    share = times(seconds) / seconds
    y = fftconvolve(pulls, slack)[:len(share)] * (1 - share) + fftconvolve(pulls, tight)[:len(share)] * share
    return y * 0.45 + noise(seconds, 55, 150) * churn(RNG, len(share), 11, 0.7) * share * 0.3


def cavern(y, wet=0.16, seconds=0.45):
    """The rock round it answers, close by."""
    back = lowpass(RNG.standard_normal(int(seconds * SR)), 3400) * decay(seconds, 11, 0.012)
    back = np.concatenate([silence(0.014), back / np.sqrt(np.sum(back ** 2))])
    return y + fftconvolve(y, back)[:len(y)] * wet


def creak(seconds, start, end, rough=34.0):
    """Metal under a load it can hardly bear: a stick-slip shriek, low."""
    n = int(seconds * SR)
    f = start + (end - start) * np.linspace(0, 1, n) ** 1.6
    f = f * (1 + 0.05 * lowpass(RNG.standard_normal(n), 9) * 12)
    slip = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(rough * (1 + 0.5 * lowpass(RNG.standard_normal(n), 6) * 10)) / SR))
    y = tone(f) + 0.6 * tone(f * 1.51) + 0.4 * tone(f * 2.37)
    return band(np.tanh(y * 1.4) * (0.35 + 0.65 * lowpass(slip, 180)), 120, 5200)


def snap(size=1.0):
    """One link of iron torn through."""
    y = silence(0.5)
    add(y, 0, noise(0.012, 500, 13000) * decay(0.012, 330, 0.0002), 1.5)
    add(y, 0, strike(1.25 * size, 0.95, 0.72, 0.5), 0.5)
    add(y, 0, glide(0.16, 170, 48, 0.5) * decay(0.16, 21), 1.1)
    return y


def heat(seconds, share_of_end=1.0):
    """Metal that glows: hiss that thickens, ticks as it swells."""
    s = times(seconds) / seconds
    y = noise(seconds, 2200, 9500) * (0.08 + 0.4 * s ** 2) * churn(RNG, len(s), 14, 0.6)
    y += tone(150 + 220 * s) * 0.07 * s
    for _ in range(int(22 * seconds)):
        add(y, RNG.uniform(0.1, 1.0) * seconds, noise(0.006, 2500, 9000) * decay(0.006, 600, 0.0003), 0.5 * RNG.uniform())
    return y * share_of_end


# --- Weight and ground ------------------------------------------------------------------------------------------------
def thud(seconds=0.6, start=95, end=34, rate=8.0):
    y = glide(seconds, start, end, 0.4) * decay(seconds, rate, 0.003)
    y += lowpass(noise(seconds, 30, 700), 420) * decay(seconds, rate * 1.8) * 1.4
    return np.tanh(y * 1.5)


def rubble(seconds, count, low=250, high=2600, front=1.6):
    y = silence(seconds)
    for _ in range(count):
        at = RNG.uniform() ** front
        d = RNG.uniform(0.02, 0.09)
        f = RNG.uniform(low, high)
        add(y, at * (seconds - 0.1), noise(d, f * 0.6, f * 1.7) * decay(d, 3.5 / d, 0.001), (1 - at * 0.8) * RNG.uniform(0.2, 1.0))
    return y


def ground_crack(seconds=0.5):
    y = silence(seconds)
    at = 0.0
    while at < seconds * 0.7:
        add(y, at, noise(0.03, 250, 5500) * decay(0.03, 110, 0.0005), RNG.uniform(0.4, 1.0) * (1 - at / seconds))
        at += RNG.uniform(0.008, 0.05)
    return y + lowpass(rubble(seconds, 18), 1500) * 0.7


def impact(weight, seconds=1.6):
    """Contact, body, debris and tail."""
    y = silence(seconds)
    add(y, 0, noise(0.04, 500, 9000) * decay(0.04, 95, 0.0004), 1.0)
    add(y, 0, thud(min(0.9, seconds), 105 + 20 * weight, 28, 7.5 - 2.5 * weight), 1.6 * weight)
    add(y, 0.01, ground_crack(0.5), 0.55 * weight)
    add(y, 0.12, rubble(seconds - 0.2, int(34 * weight)), 0.42)
    add(y, 0.05, lowpass(noise(seconds - 0.1, 30, 260), 150) * decay(seconds - 0.1, 3.0, 0.05), 0.9 * weight)
    return y


def rush_of_air(seconds, low, high, peak=0.5, sharp=2.0):
    """Something heavy cutting through the air."""
    s = times(seconds) / seconds
    shape = np.exp(-((s - peak) / 0.2) ** 2)
    y = noise(seconds, low, high) * shape
    n = noise(seconds, high * 0.8, high * 2.4) * shape ** sharp
    return y + n * 0.5


# --- Throat -----------------------------------------------------------------------------------------------------------
def throat(seconds, pitch, open_to, rough=0.7, breath=0.5):
    """A voice out of a very large throat. pitch and open_to are functions of the share of its length: Hz of the cords,
    and Hz the mouth lets through."""
    n = int(seconds * SR)
    s = np.linspace(0, 1, n)
    f = pitch(s) * (1 + 0.035 * lowpass(RNG.standard_normal(n), 11) * 14)
    phase = np.cumsum(f) / SR
    saw = 2 * (phase % 1) - 1
    sub = 2 * ((phase * 0.5) % 1) - 1
    fry = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(23 + 9 * lowpass(RNG.standard_normal(n), 4) * 12) / SR)
    voice = np.tanh((saw + 0.8 * sub) * 1.3) * (1 - rough + rough * fry)
    voice += noise(seconds, 180, 3400) * breath * (0.5 + 0.5 * fry)
    opened = open_to(s)
    out = np.zeros(n)
    # The mouth: three bands that open as it does.
    for at, width, level in ((0.45, 0.5, 1.0), (1.0, 0.45, 0.8), (2.3, 0.5, 0.4)):
        lo, hi = band(voice, 300 * at * (1 - width), 300 * at * (1 + width)), band(voice, 760 * at * (1 - width), 760 * at * (1 + width))
        share = np.clip((opened - 300) / 460, 0, 1)
        out += (lo * (1 - share) + hi * share) * level
    out += lowpass(voice, 150) * 0.9
    return np.tanh(out * 1.6)


def rise_fall(s, up=0.18, down=0.6):
    return np.minimum(s / up, 1) * np.clip((1 - s) / (1 - down), 0, 1) ** 1.3


def growl(seconds, pitch=42, level=1.0):
    y = throat(seconds, lambda s: pitch * (1 + 0.25 * np.sin(np.pi * s)), lambda s: 330 + 120 * np.sin(np.pi * s), 0.85, 0.35)
    return y * rise_fall(np.linspace(0, 1, len(y)), 0.25, 0.5) * level


def roar_voice(seconds, high=92, low=48):
    y = throat(seconds, lambda s: low + (high - low) * np.sin(np.pi * np.minimum(s * 1.15, 1) ** 0.6), lambda s: 320 + 520 * np.sin(np.pi * s ** 0.7), 0.6, 0.75)
    return y * rise_fall(np.linspace(0, 1, len(y)), 0.09, 0.55)


def breath_out(seconds, low=160, high=1500, voice=0.35):
    s = times(seconds) / seconds
    y = noise(seconds, low, high) * np.sin(np.pi * s ** 0.55) ** 1.4
    return y + growl(seconds, 36) * voice


# --- The sounds -------------------------------------------------------------------------------------------------------
def idle_breath_01():
    y = silence(1.9)
    add(y, 0.0, noise(0.8, 220, 1100) * swell(0.8, 0.6) ** 1.5, 0.35)
    add(y, 0.85, breath_out(1.0), 0.8)
    return y


def idle_growl_01():
    y = growl(1.7, 40)
    add(y, 0.5, rattle(0.7, 7), 0.25)
    return y


def footstep(seed):
    def make():
        y = silence(0.6)
        add(y, 0, thud(0.45, 80 + 6 * seed, 32, 11), 1.2)
        add(y, 0.0, noise(0.05, 300, 3000) * decay(0.05, 70), 0.4)
        add(y, 0.03, rubble(0.35, 7 + seed), 0.3)
        add(y, 0.02, rattle(0.2, 2 + seed % 3), 0.18)
        return y
    return make


def tail_swing():
    y = silence(0.95)
    add(y, 0, rush_of_air(0.6, 90, 700, 0.62), 1.3)
    add(y, 0.36, clang(0.55, 240, 8, BAR), 0.35)
    return y


def chain_drag():
    y = silence(0.9)
    shape = swell(0.85, 0.3, 1.4)
    add(y, 0, drag(0.85, 1.5) * shape, 0.8)
    add(y, 0, run(0.62, lambda s: 6 + 26 * np.sin(np.pi * s), 1.4, 0.62, 0.1), 0.95)
    add(y, 0.03, strike(2.1, 0.45, 0.2), 0.5)
    return cavern(y, 0.1)


def chain_tension():
    """The slack goes out of it link by link, then it holds and groans."""
    y = silence(1.35)
    add(y, 0, run(0.55, lambda s: 14 + 46 * s, 1.7, 0.45, 0.1), 0.75)
    add(y, 0.5, strike(2.4, 0.6, 0.6, 0.7), 1.0)
    add(y, 0.2, strain(1.12, 14, 66, 1.3) * (0.25 + 0.75 * times(1.12) / 1.12), 0.95)
    for at in (0.78, 0.97, 1.1, 1.19):
        add(y, at + RNG.uniform(-0.03, 0.03), strike(1.6, 0.7, 0.4, 0.3), RNG.uniform(0.3, 0.6))
    return cavern(y, 0.14)


def chain_heat():
    return heat(1.35)


def chain_break():
    """It parts with a crack, the ends whip off and fall in a heap."""
    y = silence(1.1)
    add(y, 0, snap(1.3), 1.8)
    add(y, 0.028, snap(0.95), 0.95)
    add(y, 0.02, rush_of_air(0.26, 420, 3000, 0.4), 0.4)
    add(y, 0.17, run(0.5, lambda s: 40 * (1 - s) ** 1.3 + 4, 1.4, 0.5, 0.16), 0.75)
    add(y, 0.3, strike(2.2, 0.35, 0.3), 0.55)
    add(y, 0.3, thud(0.25, 100, 42, 20), 0.18)
    return cavern(y)


def chain_impact():
    y = silence(0.5)
    add(y, 0, strike(2.0, 0.6, 0.45), 1.0)
    add(y, 0, thud(0.2, 110, 45, 24), 0.22)
    add(y, 0.045, run(0.16, lambda s: 34 * (1 - s) + 5, 1.4, 0.4, 0.1, 0.2), 0.7)
    return cavern(y, 0.12)


def energy_charge(seconds, low, high):
    def make():
        s = times(seconds) / seconds
        y = tone(low + (high - low) * s ** 2.2) * (0.2 + 0.8 * s ** 1.5) * 0.8
        y += tone((low + (high - low) * s ** 2.2) * 1.49) * s ** 2 * 0.35
        y += noise(seconds, 300, 3200) * s ** 2.5 * churn(RNG, len(s), 18, 0.5) * 0.7
        y += growl(seconds, 38) * 0.6
        return y * np.minimum((1 - s) / 0.04, 1)
    return make


def neck_thrust():
    y = silence(1.0)
    add(y, 0, rush_of_air(0.42, 160, 1500, 0.35), 1.5)
    add(y, 0.03, roar_voice(0.4, 120, 70), 0.8)
    add(y, 0.11, noise(0.02, 700, 9000) * decay(0.02, 200, 0.0003), 1.2)
    add(y, 0.11, thud(0.5, 110, 40, 10), 0.9)
    add(y, 0.3, noise(0.5, 200, 1800) * swell(0.5, 0.2), 0.22)
    return y


def chain_whirl():
    """Round and round, faster: each pass a whoosh with the whole length of it clattering by."""
    y = silence(1.05)
    at, gap = 0.0, 0.26
    while at < 0.78:
        level = 0.55 + 0.6 * at
        add(y, at, rush_of_air(0.28, 110 + 260 * at, 900 + 1300 * at, 0.5), level)
        pass_by = run(0.24, lambda s: 95 * np.exp(-((s - 0.5) / 0.22) ** 2) + 4, 1.5 - 0.4 * at, 0.4 + 0.3 * at, 0.08, 0.1)
        add(y, at, pass_by * np.pad(swell(0.24, 0.5), (0, len(pass_by) - int(0.24 * SR))), level)
        at += gap
        gap = max(gap * 0.72, 0.055)
    s = times(0.9) / 0.9
    add(y, 0, noise(0.9, 60, 210) * churn(RNG, len(s), 9, 0.7) * s, 0.7)
    add(y, 0, heat(0.85), 0.25)
    return cavern(y, 0.08)


def chain_whirl_hit():
    y = silence(1.5)
    add(y, 0, rush_of_air(0.36, 120, 1300, 0.25), 1.1)
    add(y, 0.04, strike(2.9, 0.75, 0.75, 1.0), 1.0)
    add(y, 0.04, noise(0.012, 700, 11000) * decay(0.012, 300, 0.0002), 1.2)
    add(y, 0.05, impact(0.7, 1.2), 0.7)
    # The rest of its length comes down after the head.
    add(y, 0.09, run(0.75, lambda s: 62 * (1 - s) ** 1.6 + 4, 1.7, 0.45, 0.14), 0.95)
    add(y, 0.38, strike(2.4, 0.4, 0.4, 0.7), 0.6)
    return cavern(y)


def binding_breath():
    """Gas let out under pressure, not a fire: a hard front, a tight roar, no crackle."""
    n = int(1.5 * SR)
    s = np.linspace(0, 1, n)
    shape = np.minimum(s / 0.03, 1) * np.where(s < 0.45, 1.0, np.clip(1 - (s - 0.45) / 0.5, 0, 1) ** 1.6)
    y = noise(1.5, 260, 2400) * shape * churn(RNG, n, 32, 0.35) * 1.1
    y += noise(1.5, 2400, 7800) * shape ** 2 * 0.45
    y += band(np.tanh(throat(1.5, lambda v: 55 - 14 * v, lambda v: 520 - 160 * v, 0.5, 0.9)), 60, 1200) * shape * 0.7
    add(y, 0, thud(0.4, 120, 45, 11), 0.8)
    add(y, 0.45, ground_crack(0.8), 0.3)
    add(y, 0.5, rattle(0.6, 7), 0.25)
    return y


def chain_harpoon():
    """Loosed, it pays out behind the head, bites, and is pulled tight."""
    y = silence(1.2)
    add(y, 0, strike(1.5, 0.8, 0.2), 0.7)
    add(y, 0, run(0.13, lambda s: 170, 1.0, 0.6, 0.05, 0.1), 0.75)
    add(y, 0, rush_of_air(0.2, 380, 2800, 0.5), 1.0)
    add(y, 0.12, noise(0.012, 600, 12000) * decay(0.012, 300, 0.0002), 1.4)
    add(y, 0.12, strike(2.1, 0.85, 0.65, 0.8), 1.1)
    add(y, 0.12, thud(0.3, 120, 46, 15), 0.5)
    add(y, 0.2, run(0.3, lambda s: 26 + 60 * s, 1.5, 0.45, 0.1), 0.6)
    add(y, 0.48, strike(2.3, 0.6, 0.5, 0.6), 0.7)
    add(y, 0.45, strain(0.7, 34, 52, 1.2) * swell(0.7, 0.2), 0.6)
    return cavern(y, 0.13)


def chain_cage():
    y = silence(0.8)
    for i in range(6):
        add(y, 0.03 * i, rush_of_air(0.3, 260 + 50 * i, 1800, 0.5), 0.4)
        add(y, 0.03 * i, run(0.36, lambda s: 14 + 30 * s, RNG.uniform(1.1, 1.8), 0.45, 0.08), 0.42)
    return cavern(y, 0.12)


def cage_shut():
    """Six locks, one after the other, and the weight of the whole falling home."""
    y = silence(1.0)
    for i in range(6):
        add(y, 0.02 + 0.045 * i, strike(1.5 + 0.12 * i, 0.7, 0.25, 0.4), 0.6 + 0.05 * i)
    add(y, 0.3, strike(3.3, 0.7, 0.85, 0.7), 1.2)
    add(y, 0.3, thud(0.35, 95, 36, 13), 0.45)
    add(y, 0.34, run(0.25, lambda s: 36 * (1 - s) + 4, 1.5, 0.35, 0.1), 0.45)
    return cavern(y, 0.2)


def stake_mark():
    y = silence(0.9)
    for i in range(3):
        add(y, 0.0, tone(np.full(int(0.85 * SR), 392.0 * (1 + 0.504 * i) * (1 + 0.002 * i))) * decay(0.85, 4 + i, 0.03), 0.5 / (i + 1))
    return y


def stake_drive():
    y = silence(1.1)
    for i, at in enumerate((0.0, 0.018, 0.04, 0.055)):
        add(y, at, clang(0.6, 230 + 28 * i, 9, BAR), 0.5)
    add(y, 0, impact(0.65, 1.0), 0.9)
    return y


def stake_hit():
    y = silence(0.6)
    add(y, 0, clang(0.55, 290, 9, BAR), 1.0)
    add(y, 0, noise(0.02, 1000, 9000) * decay(0.02, 180, 0.0003), 0.8)
    add(y, 0.06, rubble(0.3, 6), 0.3)
    return y


def demonic_link():
    """Chains that crawl: close, uneven, something breathing under them."""
    y = silence(1.4)
    add(y, 0, run(1.1, lambda s: 8 + 44 * abs(np.sin(s * 11)) ** 1.5, 1.4, 0.35, 0.08), 0.85)
    crawl = drag(1.25, 1.2) * swell(1.25, 0.65) * (0.35 + 0.65 * np.abs(np.sin(times(1.25) * 9.5)))
    add(y, 0, crawl, 0.7)
    s = times(1.3) / 1.3
    add(y, 0, (tone(np.full(len(s), 61.0)) + tone(np.full(len(s), 64.7))) * np.sin(np.pi * s) * 0.3)
    return cavern(y, 0.2)


def link_connect():
    y = silence(1.2)
    for i, at in enumerate((0.0, 0.05, 0.1)):
        add(y, at, strike(1.3 + 0.35 * i, 0.75, 0.25, 0.4), 0.7)
    add(y, 0.12, strike(3.4, 0.65, 0.88, 1.0), 1.2)
    add(y, 0.12, thud(0.3, 92, 38, 14), 0.35)
    t = times(1.0)
    add(y, 0.15, (np.sin(2 * np.pi * 73 * t) + np.sin(2 * np.pi * 77.5 * t)) * decay(1.0, 3, 0.05), 0.3)
    return cavern(y, 0.2)


def roar():
    y = silence(1.9)
    add(y, 0, roar_voice(1.6), 1.0)
    add(y, 0.02, roar_voice(1.5, 61, 34), 0.7)
    add(y, 0.1, lowpass(noise(1.6, 40, 400), 260) * swell(1.6, 0.2), 0.4)
    return y


def roar_cut():
    y = silence(1.2)
    cry = roar_voice(0.75, 98, 60)
    cry *= np.clip((0.42 - times(0.75)) / 0.03, 0, 1)
    add(y, 0, cry, 1.0)
    add(y, 0.45, breath_out(0.7, 200, 1300), 0.5)
    return y


def leg_break():
    """The load, link after link going, the irons flying off, and only then the weight that comes down."""
    y = silence(2.7)
    for i, at in enumerate((0.0, 0.04, 0.075, 0.13, 0.19, 0.27)):
        add(y, at, snap(1.4 - 0.1 * i), 0.95 - 0.08 * i)
    add(y, 0.02, impact(1.5, 2.2), 1.0)
    add(y, 0.2, creak(0.5, 380, 160) * swell(0.5, 0.1), 0.4)
    for _ in range(16):
        add(y, RNG.uniform(0.45, 1.7), clang(0.4, RNG.uniform(260, 620), 13), RNG.uniform(0.15, 0.45))
    add(y, 0.4, rattle(1.3, 26, 1.7, lambda s: 1 - s), 0.55)
    return y


def charge_growl():
    y = silence(1.05)
    add(y, 0, growl(1.0, 47), 1.0)
    for at in (0.4, 0.68):
        add(y, at, noise(0.22, 250, 3600) * swell(0.22, 0.25) * churn(RNG, int(0.22 * SR), 60, 0.8), 0.7)
        add(y, at, rubble(0.25, 8), 0.35)
    return y


def charge():
    y = silence(1.9)
    for i, at in enumerate((0.0, 0.12, 0.23, 0.335, 0.435)):
        add(y, at, thud(0.4, 100, 36, 11), 0.75 + 0.06 * i)
    add(y, 0, rush_of_air(0.7, 80, 620, 0.55), 1.1)
    add(y, 0, rattle(0.65, 40, 1.4), 0.55)
    add(y, 0, noise(0.6, 1500, 7000) * swell(0.6, 0.6) * churn(RNG, int(0.6 * SR), 40, 0.9), 0.3)
    add(y, 0.55, impact(1.05, 1.3), 0.95)
    return y


def wing_break():
    """Eighteen links in six bursts, the skin of the wings pulled taut, the first of the air."""
    y = silence(2.5)
    for i in range(6):
        for k in range(3):
            add(y, 0.055 * i + 0.012 * k, snap(1.2 - 0.05 * i), 0.62)
    add(y, 0.0, impact(1.0, 1.6), 0.75)
    add(y, 0.08, noise(0.16, 120, 1600) * decay(0.16, 22, 0.01), 1.4)
    add(y, 0.14, noise(0.09, 300, 2600) * decay(0.09, 42, 0.004), 1.2)
    for _ in range(18):
        add(y, RNG.uniform(0.6, 1.8), clang(0.4, RNG.uniform(300, 760), 13), RNG.uniform(0.12, 0.4))
    add(y, 0.05, roar_voice(1.4, 104, 56), 0.55)
    return y


def wing_flap_heavy():
    y = silence(0.9)
    s = times(0.55) / 0.55
    add(y, 0, lowpass(noise(0.55, 40, 900), 520) * np.sin(np.pi * s ** 0.6) ** 2, 2.0)
    add(y, 0.12, glide(0.4, 72, 34, 0.6) * decay(0.4, 9, 0.03), 0.9)
    add(y, 0.3, noise(0.5, 300, 2200) * swell(0.5, 0.15), 0.25)
    return y


def dive_takeoff():
    y = silence(1.4)
    add(y, 0, impact(0.6, 0.9), 0.7)
    add(y, 0.05, wing_flap_heavy(), 0.9)
    add(y, 0.45, rush_of_air(0.9, 200, 1500, 0.85), 0.9)
    return y


def dive_impact():
    y = silence(2.8)
    add(y, 0, impact(1.7, 2.4), 1.2)
    add(y, 0.035, thud(1.0, 88, 24, 4.5), 1.2)
    add(y, 0.04, ground_crack(0.9), 0.8)
    add(y, 0.08, noise(0.7, 60, 700) * swell(0.7, 0.1), 0.8)
    add(y, 0.5, rubble(2.0, 40, 180, 1500, 1.2), 0.45)
    return y


def rampage_01():
    y = impact(1.0, 1.1)
    add(y, 0, growl(0.5, 60), 0.4)
    return y


def rampage_02():
    y = silence(0.8)
    add(y, 0, rush_of_air(0.3, 260, 2200, 0.3), 1.0)
    add(y, 0.05, roar_voice(0.3, 130, 80), 0.5)
    add(y, 0.1, noise(0.014, 900, 10000) * decay(0.014, 260, 0.0002), 1.6)
    add(y, 0.1, clang(0.12, 900, 60, BAR), 0.4)
    add(y, 0.1, thud(0.45, 115, 38, 11), 1.1)
    return y


def rampage_03():
    y = silence(1.2)
    add(y, 0, rush_of_air(0.5, 90, 800, 0.35), 1.4)
    add(y, 0.12, clang(0.9, 170, 5.5, BAR), 0.8)
    add(y, 0.12, impact(0.7, 1.0), 0.7)
    return y


def exhausted_breath():
    y = silence(0.95)
    add(y, 0, noise(0.03, 200, 1500) * decay(0.03, 60, 0.004), 0.5)
    add(y, 0, breath_out(0.9, 140, 1150, 0.7), 1.0)
    return y


def death():
    """In step with DragonDeath: the last roar, the irons going, body, head and ball coming down, a breath, coal."""
    y = silence(5.2)
    cry = throat(1.45, lambda s: 96 - 58 * s ** 1.6, lambda s: 380 + 480 * np.sin(np.pi * np.minimum(s * 1.3, 1)), 0.65, 0.85)
    add(y, 0, cry * rise_fall(np.linspace(0, 1, len(cry)), 0.07, 0.5), 0.95)
    add(y, 0.1, creak(0.68, 260, 560) * swell(0.68, 0.9), 0.35)
    for i, at in enumerate((0.78, 0.8, 0.83, 0.87, 0.9, 0.95)):
        add(y, at, snap(1.4 - 0.1 * i), 0.75)
    for _ in range(14):
        add(y, RNG.uniform(1.05, 1.9), clang(0.4, RNG.uniform(260, 640), 13), RNG.uniform(0.12, 0.35))
    add(y, 1.12, thud(0.4, 90, 36, 11), 0.6)
    add(y, 1.45, impact(1.6, 1.9), 1.15)
    add(y, 1.98, impact(0.6, 0.8), 0.7)
    add(y, 2.24, impact(0.5, 0.7), 0.5)
    add(y, 2.24, clang(1.1, 150, 4.2, BAR), 0.5)
    add(y, 2.45, breath_out(1.0, 130, 800, 0.4), 0.4)
    s = times(1.6) / 1.6
    add(y, 2.95, noise(1.6, 1400, 7000) * np.sin(np.pi * s) * churn(RNG, len(s), 16, 0.8), 0.22)
    add(y, 2.95, rubble(1.7, 60, 500, 4200, 1.0), 0.4)
    t = times(1.1)
    add(y, 4.1, (np.sin(2 * np.pi * 98 * t) + 0.6 * np.sin(2 * np.pi * 147.4 * t)) * np.sin(np.pi * t / 1.1) ** 1.5, 0.22)
    return y


SOUNDS = {
    "rl_idle_breath_01": idle_breath_01, "rl_idle_growl_01": idle_growl_01,
    **{"rl_footstep_0%d" % i: footstep(i) for i in range(1, 5)},
    "rl_tail_swing": tail_swing, **{"rl_chain_drag_0%d" % i: chain_drag for i in range(1, 4)}, "rl_chain_tension": chain_tension, "rl_chain_heat": chain_heat,
    **{"rl_chain_break_0%d" % i: chain_break for i in range(1, 3)}, **{"rl_chain_impact_0%d" % i: chain_impact for i in range(1, 4)},
    "rl_energy_charge_small": energy_charge(0.9, 58, 150), "rl_energy_charge_large": energy_charge(1.1, 42, 175),
    "rl_neck_thrust": neck_thrust, "rl_chain_whirl": chain_whirl, "rl_chain_whirl_hit": chain_whirl_hit, "rl_binding_breath": binding_breath,
    "rl_chain_harpoon": chain_harpoon, "rl_chain_cage": chain_cage, "rl_cage_shut": cage_shut, "rl_stake_mark": stake_mark,
    "rl_stake_drive": stake_drive, "rl_stake_hit": stake_hit, "rl_demonic_link": demonic_link, "rl_link_connect": link_connect,
    "rl_roar": roar, "rl_roar_cut": roar_cut, "rl_leg_break": leg_break, "rl_charge_growl": charge_growl, "rl_charge": charge,
    "rl_wing_break": wing_break, "rl_wing_flap_heavy": wing_flap_heavy, "rl_dive_takeoff": dive_takeoff, "rl_dive_impact": dive_impact,
    "rl_rampage_01": rampage_01, "rl_rampage_02": rampage_02, "rl_rampage_03": rampage_03,
    "rl_exhausted_breath": exhausted_breath, "rl_death": death,
}


# Mostly knocks of iron: these keep their contacts, where the others are pressed for body.
KNOCKS = ("rl_chain_", "rl_cage_shut", "rl_demonic_link", "rl_link_connect")


def main():
    global RNG
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or SOUNDS:
        # Each from a seed of its own, so one made again alone comes out the same.
        RNG = np.random.default_rng([20261224, zlib.crc32(name.encode())])
        y = highpass(SOUNDS[name](), 24)
        fade = int(0.03 * SR)
        y[-fade:] *= np.linspace(1, 0, fade)
        # A soft ceiling: the body may be loud without the contact being cut.
        y = np.tanh(y / (np.percentile(np.abs(y), 99.7) + 1e-9) * (0.55 if name.startswith(KNOCKS) and name != "rl_chain_heat" else 1.1))
        export_ogg(y / np.max(np.abs(y)) * 0.9, str(OUT / f"{name}.ogg"), 5)
        print(f"{name} {len(y) / SR:.2f}s peak {np.max(np.abs(y)):.2f} rms {np.sqrt(np.mean(y ** 2)):.3f}")


if __name__ == "__main__":
    main()
