"""Makes the Sacrifice Hierophant's sounds in audio/sfx/hierophant/ and the list that names them, audio/hierophant_sfx.tres.
Synthesized with numpy, no recordings: wet, heavy, of the body. Its heart is what it is known by.

Usage: python tools/audio/make_hierophant_sfx.py
Needs numpy, scipy and ffmpeg on PATH. The same script always gives the same sounds.
"""

import re
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from scipy.signal import fftconvolve, iirpeak, lfilter

from sfx_synth import SR, band, export_ogg, highpass, lowpass

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "audio" / "sfx" / "hierophant"
RNG = np.random.default_rng(66)


def times(seconds):
    return np.arange(int(seconds * SR)) / SR


def silence(seconds):
    return np.zeros(int(seconds * SR))


def add(track, at, sound, level=1.0):
    start = max(int(at * SR), 0)
    end = min(start + len(sound), len(track))
    if end > start:
        track[start:end] += sound[:end - start] * level
    return track


def noise(seconds, low, high):
    return band(RNG.standard_normal(int(seconds * SR)), low, high) * 3.0


def fall(seconds, rate, attack=0.004):
    t = times(seconds)
    return np.minimum(t / attack, 1.0) * np.exp(-t * rate)


def swell(seconds, power=2.0, end=0.04):
    """Grows to its end and is cut off there."""
    t = times(seconds) / seconds
    return t ** power * np.minimum((1.0 - t) * seconds / end, 1.0)


def hump(seconds, peak=0.4):
    t = times(seconds) / seconds
    return np.where(t < peak, t / peak, (1.0 - t) / (1.0 - peak)) ** 1.5


def sweep(seconds, start, end, curve=1.0):
    """A sine that goes from one pitch to another."""
    t = times(seconds)
    f = start + (end - start) * (t / seconds) ** curve
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def dirt(y, amount):
    return np.tanh(y * amount) / np.tanh(amount)


def room(y, seconds, level, dark=2500.0):
    """The echo of a big dead place."""
    tail = lowpass(RNG.standard_normal(int(seconds * SR)), dark) * np.exp(-times(seconds) * 5.0 / seconds)
    tail[: int(0.012 * SR)] = 0.0
    wet = fftconvolve(y, tail)
    wet *= np.max(np.abs(y)) / (np.max(np.abs(wet)) + 1e-9)
    out = np.zeros(len(wet))
    out[: len(y)] = y
    return out + wet * level


def drop(pitch=420.0, seconds=0.09):
    """One drop falling into something thick."""
    t = times(seconds)
    return np.sin(2 * np.pi * (pitch * t + pitch * 3.2 * t * t)) * fall(seconds, 38, 0.002)


def drops(seconds, count, low=240.0, high=620.0, first=0.0):
    y = silence(seconds + 0.15)
    for at in np.sort(RNG.uniform(first, seconds, count)):
        add(y, at, drop(RNG.uniform(low, high), RNG.uniform(0.06, 0.13)), RNG.uniform(0.3, 1.0))
    return y


def slosh(seconds, low=90.0, high=900.0, rate=5.0, thick=1.0):
    """Thick liquid that is moved: slow gulps in a low noise."""
    n = int(seconds * SR)
    gulp = lowpass(RNG.standard_normal(n), rate)
    gulp = np.clip(gulp / (np.std(gulp) + 1e-9), -2, 2) * 0.5
    body = noise(seconds, low, high) * (0.25 + np.maximum(gulp, 0.0) ** 2) * thick
    return body + drops(seconds, int(seconds * 14), 130, 340)[:n] * 0.5


def squelch(seconds, pitch=520.0, wet=1.0):
    """Flesh that is pulled or pressed: a narrow band that slides, broken up."""
    t = times(seconds)
    y = silence(seconds)
    for _ in range(max(3, int(seconds * 26))):
        length = RNG.uniform(0.03, 0.1)
        grain = noise(length, 180, 2600) * hump(length, 0.25)
        b, a = iirpeak(RNG.uniform(0.6, 1.8) * pitch, 4.0, fs=SR)
        add(y, RNG.uniform(0, max(seconds - length, 0.01)), lfilter(b, a, grain) * 3.0, RNG.uniform(0.4, 1.0))
    return y * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t)) * wet


def crack(sharp=1.0):
    """One dry bone."""
    seconds = 0.07
    f = RNG.uniform(700, 1900) * sharp
    t = times(seconds)
    return noise(seconds, 900, 6500) * fall(seconds, 130, 0.0008) + np.sin(2 * np.pi * f * t) * fall(seconds, 95, 0.0008) * 0.7


def bones(seconds, count, sharp=1.0, first=0.0):
    y = silence(seconds + 0.1)
    for at in np.sort(RNG.uniform(first, seconds, count)):
        add(y, at, crack(sharp), RNG.uniform(0.3, 1.0))
    return y


def clots(seconds, count=16):
    """Hard blood breaking: glassy, but dull."""
    y = silence(seconds)
    for _ in range(count):
        length = RNG.uniform(0.05, 0.16)
        t = times(length)
        f = RNG.uniform(1100, 3300)
        bit = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 1.53 * t)) * fall(length, RNG.uniform(30, 70), 0.001)
        add(y, RNG.uniform(0, seconds * 0.45) ** 1.3, bit, RNG.uniform(0.15, 0.5))
    return lowpass(y, 5200)


def thump(seconds=0.35, start=92.0, end=36.0, rate=11.0):
    return dirt(sweep(seconds, start, end, 0.5) * fall(seconds, rate, 0.003), 1.8)


def knock(heavy=1.0, pitch=1.0):
    """One beat of its heart: two thumps in flesh."""
    y = silence(0.75)
    for at, level, start in ((0.0, 1.0, 74.0), (0.23, 0.72, 62.0)):
        add(y, at, thump(0.42, start * pitch, 31.0 * pitch, 9.0 / heavy ** 0.5), level)
        add(y, at, lowpass(noise(0.12, 60, 500), 420) * fall(0.12, 34, 0.004), 0.3 * level)
        add(y, at + 0.05, squelch(0.1, 260), 0.12 * level)
    return y


def suck(seconds, low=200.0, high=2600.0, power=2.2):
    """Air and blood drawn in, higher and higher, and shut off."""
    y = silence(seconds)
    steps = 7
    for i in range(steps):
        centre = low * (high / low) ** (i / (steps - 1))
        at = np.exp(-((times(seconds) / seconds - 0.15 - 0.8 * i / (steps - 1)) / 0.17) ** 2)
        y += noise(seconds, centre * 0.7, centre * 1.4) * at * 0.7
    return y * swell(seconds, power) + slosh(seconds, 120, 700, 11) * swell(seconds, power) * 0.7


def formants(y, places):
    out = np.zeros(len(y))
    for f, q, level in places:
        b, a = iirpeak(f, q, fs=SR)
        out += lfilter(b, a, y) * level
    return out


def throat(seconds, start, end, rough=0.3):
    """A voice from a chest with nothing alive in it."""
    t = times(seconds)
    f = start + (end - start) * t / seconds
    f = f * (1 + 0.02 * np.sin(2 * np.pi * 5.1 * t) + rough * 0.05 * lowpass(RNG.standard_normal(len(t)), 30) * 6)
    phase = np.cumsum(f) / SR
    saw = 2 * (phase % 1.0) - 1
    return formants(lowpass(saw, 1800) + noise(seconds, 200, 1500) * rough * 0.4, ((330, 4, 1.4), (620, 5, 1.0), (1150, 6, 0.45)))


def whispers(seconds, voices=5):
    """Many mouths, backwards."""
    y = silence(seconds)
    for _ in range(voices):
        at = RNG.uniform(0, seconds * 0.25)
        while at < seconds - 0.12:
            length = RNG.uniform(0.07, 0.2)
            breath = noise(length, 900, 6500)
            word = formants(breath, ((RNG.uniform(900, 1700), 3, 1.0), (RNG.uniform(2200, 3800), 4, 0.8)))
            add(y, at, word * np.exp(-times(length) * 14)[::-1], RNG.uniform(0.3, 1.0))
            at += length * RNG.uniform(0.9, 1.9)
    return y * hump(seconds, 0.5) ** 0.6


def scrape(seconds, low=1500.0):
    """Steel drawn over bone."""
    t = times(seconds)
    rough = np.abs(lowpass(RNG.standard_normal(len(t)), 70))
    rough /= np.max(rough) + 1e-9
    y = noise(seconds, low * 0.6, low * 3.5) * rough
    return formants(y, ((low, 9, 1.0), (low * 1.62, 12, 0.8), (low * 2.71, 14, 0.5))) * 2.0 + bones(seconds, int(seconds * 16), 0.8)[: len(t)] * 0.3


def rumble(seconds, low=28.0, high=130.0):
    return dirt(noise(seconds, low, high) * 1.4, 1.5)


# --- The sounds ------------------------------------------------------------------------------------------------

def heart():
    return knock(1.0)


def heart_heavy():
    y = add(silence(1.5), 0.0, knock(2.4, 0.86), 1.3)
    return room(add(y, 0.0, rumble(0.9) * fall(0.9, 5), 0.35), 1.1, 0.35, 700)


def reap_windup():
    y = add(silence(0.95), 0.0, scrape(0.8, 1350) * hump(0.8, 0.75), 0.75)
    add(y, 0.05, slosh(0.8) * swell(0.8, 1.3), 0.8)
    return add(y, 0.0, throat(0.8, 52, 74) * swell(0.8, 1.0), 0.25)


def reap_swing():
    y = silence(0.65)
    whoosh = noise(0.32, 240, 1900) * hump(0.32, 0.45)
    add(y, 0.0, whoosh, 1.0)
    add(y, 0.02, sweep(0.3, 190, 70) * hump(0.3, 0.4), 0.45)
    add(y, 0.03, scrape(0.28, 2300) * hump(0.28, 0.4), 0.45)
    return add(y, 0.13, squelch(0.32, 760), 0.75)


def clot_break(k):
    y = silence(0.75)
    add(y, 0.0, clots(0.6, 18), 0.8)
    add(y, 0.0, squelch(0.25, 420 + 60 * k), 0.8)
    add(y, 0.0, thump(0.3, 120, 48, 14), 0.7)
    return add(y, 0.3, drops(0.35, 5), 0.35)


def orb_cast():
    y = add(silence(1.0), 0.0, slosh(0.85, 110, 1100, 8) * swell(0.85, 0.8), 1.0)
    t = times(0.85)
    round_it = sweep(0.85, 95, 230) * (0.5 + 0.5 * np.sin(2 * np.pi * (3 * t + 6 * t * t))) * swell(0.85, 0.8)
    return room(add(y, 0.0, round_it, 0.55), 0.6, 0.25)


def orb_launch():
    y = add(silence(0.55), 0.0, thump(0.35, 170, 52, 12), 1.0)
    add(y, 0.0, noise(0.35, 180, 1200) * hump(0.35, 0.15), 0.8)
    return add(y, 0.02, squelch(0.28, 330), 0.9)


def orb_burst(k):
    y = add(silence(0.8), 0.0, thump(0.42, 130, 40, 10), 1.0)
    add(y, 0.0, squelch(0.4, 380 + 70 * k), 1.2)
    add(y, 0.05, clots(0.6, 22), 0.75)
    return add(y, 0.35, drops(0.4, 7), 0.4)


def rain_charge():
    y = silence(1.5)
    for i in range(9):
        add(y, 0.11 * i, sweep(0.5, 118 + 9 * i, 112 + 9 * i) * hump(0.5, 0.3), 0.18)
    add(y, 0.0, rumble(1.3, 40, 150) * hump(1.3, 0.7), 0.5)
    return room(add(y, 0.1, drops(1.1, 12, 300, 800), 0.4), 0.9, 0.3)


def rain_fall():
    y = noise(0.45, 700, 3200) * swell(0.45, 2.0) * 0.6
    return y + sweep(0.45, 720, 260) * swell(0.45, 1.6) * 0.3


def rain_hit(k):
    y = add(silence(0.5), 0.0, thump(0.24, 140 - 12 * k, 55, 17), 0.8)
    add(y, 0.0, noise(0.2, 250, 1900) * fall(0.2, 22), 0.7)
    add(y, 0.01, squelch(0.2, 480 + 90 * k), 0.8)
    return add(y, 0.04, clots(0.3, 8), 0.45)


def whisper():
    return room(add(silence(1.6), 0.0, whispers(1.4, 6), 1.0), 1.2, 0.5, 3500)


def vein_link():
    y = add(silence(1.4), 0.0, slosh(1.2, 100, 800, 10) * swell(1.2, 0.9), 0.9)
    for i, at in enumerate((0.0, 0.38, 0.68, 0.9, 1.06)):
        add(y, at, thump(0.2, 88 + 6 * i, 45, 17), 0.65)
    return add(y, 0.2, suck(1.0, 240, 1500, 1.4), 0.4)


def squeeze():
    y = add(silence(0.6), 0.0, squelch(0.5, 340) * swell(0.5, 0.8), 1.1)
    add(y, 0.05, bones(0.45, 9, 0.7), 0.7)
    return add(y, 0.0, throat(0.5, 95, 150, 0.6) * swell(0.5, 0.9), 0.5)


def body_burst():
    y = add(silence(1.0), 0.0, thump(0.5, 125, 34, 8), 1.1)
    add(y, 0.0, squelch(0.5, 300), 1.4)
    add(y, 0.0, noise(0.25, 200, 2600) * fall(0.25, 18), 0.8)
    add(y, 0.02, bones(0.35, 12), 0.6)
    return add(y, 0.35, drops(0.55, 9), 0.45)


def absorb():
    y = add(silence(1.25), 0.0, suck(0.7), 1.0)
    return add(y, 0.62, knock(1.4, 0.95)[: int(0.6 * SR)], 0.9)


def chain_cast():
    y = add(silence(1.0), 0.0, squelch(0.7, 600) * hump(0.7, 0.3), 0.7)
    creak = sweep(0.85, 130, 330, 1.6) * (0.4 + 0.6 * np.abs(np.sin(2 * np.pi * 17 * times(0.85))))
    add(y, 0.0, creak * swell(0.85, 0.7), 0.4)
    return add(y, 0.1, slosh(0.8) * hump(0.8, 0.6), 0.7)


def chain_pulse():
    y = add(silence(0.5), 0.0, thump(0.3, 78, 40, 13), 0.9)
    return add(y, 0.08, suck(0.3, 200, 900, 1.2), 0.4)


def chain_taut(k):
    y = silence(0.6)
    t = times(0.5)
    string = np.sin(2 * np.pi * (104 + 14 * k) * t) + 0.6 * np.sin(2 * np.pi * (211 + 28 * k) * t) + 0.3 * np.sin(2 * np.pi * (322 + 40 * k) * t)
    add(y, 0.0, dirt(string * fall(0.5, 7, 0.01) * (1 + 0.5 * np.sin(2 * np.pi * 26 * t)), 1.6), 0.7)
    return add(y, 0.0, squelch(0.35, 700), 0.6)


def chain_yank():
    y = add(silence(0.7), 0.0, noise(0.14, 300, 3500) * fall(0.14, 30, 0.001), 0.9)
    add(y, 0.0, thump(0.4, 150, 42, 10), 1.0)
    add(y, 0.02, sweep(0.28, 420, 120) * fall(0.28, 12), 0.4)
    return add(y, 0.05, squelch(0.4, 450), 1.0)


def chain_snap():
    y = add(silence(0.9), 0.0, crack(0.7), 0.7)
    add(y, 0.0, squelch(0.25, 800), 0.8)
    add(y, 0.05, drops(0.6, 13), 0.7)
    return add(y, 0.2, suck(0.5, 200, 900, 1.2), 0.35)


def seal_sign():
    y = add(silence(0.55), 0.0, noise(0.1, 700, 3500) * hump(0.1, 0.3), 0.3)
    t = times(0.5)
    bell = sum(np.sin(2 * np.pi * f * t) * a for f, a in ((196, 1.0), (207, 0.6), (467, 0.4), (781, 0.2)))
    return add(y, 0.02, bell * fall(0.5, 8, 0.004), 0.5)


def seal_tick():
    y = add(silence(0.9), 0.0, thump(0.4, 105, 44, 9), 1.0)
    t = times(0.8)
    toll = sum(np.sin(2 * np.pi * f * t) * a for f, a in ((131, 1.0), (138.5, 0.7), (313, 0.5), (547, 0.25)))
    return add(y, 0.0, toll * fall(0.8, 5, 0.003), 0.4)


def seal_collapse():
    return suck(0.42, 260, 4200, 1.8)


def seal_burst():
    y = add(silence(1.7), 0.0, thump(0.8, 118, 28, 5), 1.3)
    add(y, 0.0, noise(0.5, 110, 2400) * fall(0.5, 9), 1.0)
    add(y, 0.02, squelch(0.5, 340), 1.1)
    add(y, 0.05, clots(0.9, 34), 0.8)
    return room(y, 1.4, 0.5, 1800)


def seal_break():
    y = add(silence(0.9), 0.0, clots(0.7, 30), 1.0)
    return add(y, 0.0, suck(0.4, 200, 1600, 0.6)[::-1], 0.6)


def earth():
    y = add(silence(1.4), 0.0, rumble(1.25, 26, 160) * hump(1.25, 0.65), 1.1)
    add(y, 0.1, bones(1.0, 22, 0.55), 0.35)
    return room(add(y, 0.15, throat(1.0, 58, 46) * hump(1.0, 0.5), 0.5), 0.9, 0.3, 900)


def corpse_rise(k):
    y = add(silence(1.0), 0.0, rumble(0.4, 40, 260) * fall(0.4, 9), 0.9)
    add(y, 0.0, noise(0.35, 200, 1600) * fall(0.35, 12), 0.6)
    add(y, 0.05, squelch(0.7, 330 + 60 * k), 1.0)
    return add(y, 0.1, bones(0.65, 14, 0.85), 0.7)


def corpse_breath(k):
    y = throat(0.95, 82 + 16 * k, 58 + 9 * k, 0.8) * hump(0.95, 0.35)
    return room(y + noise(0.95, 350, 2200) * hump(0.95, 0.5) * 0.25, 0.7, 0.3)


def altar_rise():
    y = add(silence(1.5), 0.0, rumble(1.1, 26, 200) * hump(1.1, 0.3), 1.1)
    grind = noise(1.0, 160, 1100) * (0.3 + 0.7 * np.abs(lowpass(RNG.standard_normal(SR), 22) * 9))
    add(y, 0.0, np.clip(grind, -2, 2) * hump(1.0, 0.4), 0.6)
    add(y, 0.25, bones(0.75, 26, 0.7), 0.8)
    return room(add(y, 0.95, thump(0.45, 95, 33, 8), 1.0), 0.8, 0.25, 900)


def shield_form():
    y = add(silence(1.0), 0.0, slosh(0.7, 150, 1500, 12) * swell(0.7, 0.7), 0.9)
    add(y, 0.0, sweep(0.75, 70, 165) * swell(0.75, 0.6), 0.5)
    return add(y, 0.66, clots(0.3, 14), 0.6)


def shield_hit(k):
    t = times(0.5)
    f = 148 + 17 * k
    skin = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 1.51 * t)) * (1 + 0.6 * np.sin(2 * np.pi * 21 * t)) * fall(0.5, 9, 0.002)
    return add(add(silence(0.55), 0.0, skin, 0.7), 0.0, squelch(0.2, 560), 0.6)


def void_crack():
    y = add(silence(1.1), 0.0, noise(1.0, 40, 320) * swell(1.0, 1.0), 0.8)
    for at in np.cumsum(RNG.uniform(0.04, 0.17, 9)):
        add(y, at, crack(0.45), 0.8)
        add(y, at, sweep(0.16, 900, 120) * fall(0.16, 22), 0.25)
    return room(y, 1.0, 0.45, 1300)


def void_emerge():
    y = add(silence(1.0), 0.0, squelch(0.85, 240) * swell(0.85, 0.5), 1.2)
    add(y, 0.1, bones(0.7, 13, 0.5), 0.6)
    return add(y, 0.0, throat(0.85, 38, 66, 0.5) * swell(0.85, 0.7), 0.7)


def void_slam():
    y = add(silence(1.0), 0.0, thump(0.6, 105, 27, 7), 1.4)
    add(y, 0.0, noise(0.3, 90, 1500) * fall(0.3, 15), 1.0)
    add(y, 0.01, bones(0.2, 6, 0.5), 0.6)
    return room(y, 0.8, 0.35, 900)


def void_close():
    y = add(silence(0.75), 0.0, suck(0.5, 110, 1300, 1.4), 1.0)
    return add(y, 0.48, thump(0.25, 85, 38, 16), 0.8)


def trade_cast():
    y = add(silence(0.9), 0.0, suck(0.75, 160, 1500, 0.9), 0.8)
    return add(y, 0.0, slosh(0.8, 90, 700, 9) * swell(0.8, 0.6), 0.8)


def trade_melt():
    y = add(silence(0.75), 0.0, squelch(0.6, 420) * hump(0.6, 0.3), 1.1)
    add(y, 0.0, slosh(0.65, 90, 1300, 13) * hump(0.65, 0.5), 1.0)
    return add(y, 0.1, noise(0.5, 260, 1700) * hump(0.5, 0.6), 0.5)


def trade_form():
    y = add(silence(0.8), 0.0, suck(0.3, 200, 1500, 0.8), 0.8)
    add(y, 0.1, squelch(0.45, 360), 0.9)
    return add(y, 0.18, bones(0.45, 15, 0.9), 0.8)


def thick_burst():
    y = add(silence(0.95), 0.0, thump(0.55, 112, 33, 8), 1.2)
    add(y, 0.0, noise(0.35, 130, 1700) * fall(0.35, 14), 0.9)
    return room(add(y, 0.0, squelch(0.45, 310), 1.2), 0.6, 0.35, 1300)


def chant():
    y = silence(1.7)
    for start in (55.0, 82.5, 110.6):
        add(y, 0.0, throat(1.55, start, start * 0.985, 0.25) * hump(1.55, 0.45), 0.5)
    return room(add(y, 0.1, whispers(1.3, 4), 0.45), 1.3, 0.5, 1800)


def drain():
    seconds = 4.4
    y = slosh(seconds, 110, 900, 7)
    y += noise(seconds, 220, 1300) * (0.45 + 0.3 * np.sin(2 * np.pi * 1.43 * times(seconds))) * 0.5
    y += rumble(seconds, 30, 90) * 0.35
    t = times(seconds)
    return y * np.minimum(t / 0.3, 1.0) * np.minimum((seconds - t) / 0.4, 1.0)


def rite_absorb():
    y = add(silence(1.4), 0.0, suck(1.2, 130, 2300, 1.1), 1.0)
    for i, at in enumerate((0.25, 0.55, 0.8, 0.98)):
        add(y, at, squelch(0.16, 700 + 120 * i), 0.45)
    creak = sweep(1.1, 80, 210, 1.7) * (0.3 + 0.7 * np.abs(np.sin(2 * np.pi * 13 * times(1.1))))
    return add(y, 0.1, creak * swell(1.1, 1.0), 0.4)


def rite_pulse():
    y = add(silence(1.1), 0.0, thump(0.75, 96, 27, 5.5), 1.3)
    add(y, 0.0, noise(0.5, 80, 900) * fall(0.5, 8, 0.01), 0.8)
    return room(add(y, 0.02, squelch(0.3, 280), 0.6), 0.9, 0.35, 900)


def rite_final():
    y = add(silence(2.2), 0.0, thump(1.2, 110, 24, 3.6), 1.5)
    add(y, 0.0, noise(0.9, 70, 1900) * fall(0.9, 6), 1.0)
    add(y, 0.0, squelch(0.6, 320), 1.0)
    add(y, 0.05, clots(1.1, 40), 0.7)
    add(y, 0.75, knock(1.0, 0.8), 0.5)
    return room(y, 2.0, 0.6, 1500)


def band_hit(k):
    y = add(silence(0.5), 0.0, thump(0.3, 115 - 9 * k, 45, 13), 0.9)
    return add(y, 0.0, noise(0.22, 180, 1600) * fall(0.22, 19), 0.8)


def stage():
    y = add(silence(1.9), 0.0, throat(1.5, 72, 41, 0.9) * hump(1.5, 0.2), 1.0)
    add(y, 0.0, squelch(0.7, 300), 0.7)
    return room(add(y, 0.1, slosh(1.2, 90, 1000, 9) * hump(1.2, 0.3), 0.6), 1.4, 0.5, 1500)


def death_cry():
    y = silence(2.3)
    for start, end, level in ((118, 48, 1.0), (79, 36, 0.8), (163, 61, 0.4)):
        add(y, 0.0, throat(1.9, start, end, 1.0) * hump(1.9, 0.12), level)
    add(y, 0.05, whispers(1.6, 6), 0.4)
    add(y, 0.0, squelch(0.6, 360), 0.8)
    return room(y, 1.6, 0.5, 1900)


def scythe_fall():
    y = add(silence(1.0), 0.0, bones(0.16, 6, 0.9), 0.8)
    t = times(0.8)
    ring = sum(np.sin(2 * np.pi * f * t) * a for f, a in ((611, 1.0), (1447, 0.6), (2390, 0.35))) * fall(0.8, 7, 0.001)
    add(y, 0.0, ring, 0.35)
    add(y, 0.0, thump(0.25, 130, 60, 18), 0.8)
    return add(y, 0.27, add(silence(0.4), 0.0, bones(0.2, 5, 1.1), 0.6), 0.7)


def death_drag():
    y = add(silence(0.95), 0.0, squelch(0.7, 250), 1.4)
    add(y, 0.0, thump(0.45, 100, 34, 9), 0.9)
    add(y, 0.04, bones(0.55, 14, 0.6), 0.8)
    add(y, 0.0, slosh(0.8, 80, 900, 12) * hump(0.8, 0.25), 0.9)
    return add(y, 0.0, throat(0.7, 66, 44, 0.8) * hump(0.7, 0.3), 0.5)


def death_burst():
    y = add(silence(3.0), 0.0, suck(0.12, 200, 1800, 1.0), 0.7)
    add(y, 0.08, thump(1.3, 105, 22, 3.2), 1.6)
    add(y, 0.08, noise(1.3, 90, 2300) * fall(1.3, 4.2, 0.01), 1.0)
    add(y, 0.1, squelch(0.9, 330), 1.0)
    add(y, 0.7, slosh(1.4, 120, 1500, 9) * hump(1.4, 0.2), 0.7)
    add(y, 0.9, drops(1.6, 34), 0.6)
    return room(y, 1.8, 0.45, 1600)


## id: (maker, how many takes, loudness in dB, least game seconds between two, sound priority)
SOUNDS = {
    "heart": (heart, 1, -4.0, 0.2), "heart_heavy": (heart_heavy, 1, 0.0, 0.3),
    "reap_windup": (reap_windup, 1, -7.0, 0.1), "reap_swing": (reap_swing, 1, -3.0, 0.1), "clot_break": (clot_break, 2, -5.0, 0.08),
    "orb_cast": (orb_cast, 1, -6.0, 0.1), "orb_launch": (orb_launch, 1, -4.0, 0.05), "orb_burst": (orb_burst, 3, -3.0, 0.05),
    "rain_charge": (rain_charge, 1, -7.0, 0.1), "rain_fall": (rain_fall, 1, -13.0, 0.1), "rain_hit": (rain_hit, 4, -6.0, 0.05),
    "whisper": (whisper, 1, -7.0, 0.3), "vein_link": (vein_link, 1, -5.0, 0.1), "squeeze": (squeeze, 1, -5.0, 0.1),
    "body_burst": (body_burst, 1, -1.0, 0.1), "absorb": (absorb, 1, -3.0, 0.2),
    "chain_cast": (chain_cast, 1, -6.0, 0.1), "chain_pulse": (chain_pulse, 1, -9.0, 0.2), "chain_taut": (chain_taut, 2, -7.0, 0.25),
    "chain_yank": (chain_yank, 1, -1.0, 0.1), "chain_snap": (chain_snap, 1, -5.0, 0.1),
    "seal_sign": (seal_sign, 1, -9.0, 0.05), "seal_tick": (seal_tick, 1, -8.0, 0.2), "seal_collapse": (seal_collapse, 1, -3.0, 0.1),
    "seal_burst": (seal_burst, 1, 1.0, 0.1), "seal_break": (seal_break, 1, -4.0, 0.1),
    "earth": (earth, 1, -4.0, 0.2), "corpse_rise": (corpse_rise, 3, -6.0, 0.04), "corpse_breath": (corpse_breath, 3, -9.0, 0.07),
    "altar_rise": (altar_rise, 1, -2.0, 0.2), "shield_form": (shield_form, 1, -5.0, 0.2), "shield_hit": (shield_hit, 3, -10.0, 0.12),
    "void_crack": (void_crack, 1, -4.0, 0.2), "void_emerge": (void_emerge, 1, -4.0, 0.2), "void_slam": (void_slam, 1, 0.0, 0.1), "void_close": (void_close, 1, -5.0, 0.1),
    "trade_cast": (trade_cast, 1, -6.0, 0.1), "trade_melt": (trade_melt, 1, -4.0, 0.1), "trade_form": (trade_form, 1, -4.0, 0.1), "thick_burst": (thick_burst, 1, -1.0, 0.1),
    "chant": (chant, 1, -4.0, 0.3), "drain": (drain, 1, -8.0, 0.5),
    "rite_absorb": (rite_absorb, 1, -3.0, 0.2), "rite_pulse": (rite_pulse, 1, -2.0, 0.2), "rite_final": (rite_final, 1, 2.0, 0.3), "band_hit": (band_hit, 3, -8.0, 0.06),
    "stage": (stage, 1, -2.0, 0.5),
    "death_cry": (death_cry, 1, 0.0, 0.5), "scythe_fall": (scythe_fall, 1, -5.0, 0.2), "death_drag": (death_drag, 1, -2.0, 0.2), "death_burst": (death_burst, 1, 3.0, 0.5),
}


def finished(y, name):
    y = highpass(y, 24)
    y = y / (np.max(np.abs(y)) + 1e-9)
    y = dirt(y, 1.25)
    tail = int(0.06 * SR)
    y[-tail:] *= np.linspace(1.0, 0.0, tail)
    return y / (np.max(np.abs(y)) + 1e-9) * 0.86


def library():
    """The list the game reads: one SfxEntry a sound, its other takes as variants."""
    files = [(name, k) for name, (_, takes, *_) in SOUNDS.items() for k in range(takes)]
    lines = ['[gd_resource type="Resource" script_class="SfxLibrary" format=3]', "",
             '[ext_resource type="Script" path="res://audio/sfx_entry.gd" id="1_entry"]',
             '[ext_resource type="Script" path="res://audio/sfx_library.gd" id="2_library"]']
    lines += ['[ext_resource type="AudioStream" path="res://audio/sfx/hierophant/%s.ogg" id="%s"]' % (path_of(n, k), path_of(n, k)) for n, k in files]
    for name, (_, takes, level, gap) in SOUNDS.items():
        lines += ["", '[sub_resource type="Resource" id="e_%s"]' % name, 'script = ExtResource("1_entry")', 'id = &"%s"' % name,
                  'stream = ExtResource("%s")' % path_of(name, 0), "volume_db = %s" % level, "priority = 2"]
        if takes > 1:
            lines.append("variants = Array[AudioStream]([%s])" % ", ".join('ExtResource("%s")' % path_of(name, k) for k in range(1, takes)))
        lines.append("min_gap = %s" % gap)
    lines += ["", "[resource]", 'script = ExtResource("2_library")',
              'entries = Array[ExtResource("1_entry")]([%s])' % ", ".join('SubResource("e_%s")' % n for n in SOUNDS), ""]
    return "\n".join(lines)


def path_of(name, k):
    return name if SOUNDS[name][1] == 1 else "%s_%d" % (name, k + 1)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    made = [(path_of(n, k), finished(maker(k) if takes > 1 else maker(), n)) for n, (maker, takes, *_) in SOUNDS.items() for k in range(takes)]
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(lambda one: export_ogg(one[1], OUT / (one[0] + ".ogg")), made))
    listed = ROOT / "audio" / "hierophant_sfx.tres"
    # Its uid stays: Godot has given it.
    uid = re.search(r' uid="[^"]+"', listed.read_text(encoding="utf-8").split("\n")[0]) if listed.exists() else None
    listed.write_text(library().replace("format=3]", "format=3%s]" % (uid.group() if uid else ""), 1), encoding="utf-8", newline="\n")
    print("%d sounds, %.1f s in all" % (len(made), sum(len(y) for _, y in made) / SR))
