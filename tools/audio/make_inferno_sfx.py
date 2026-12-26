"""Builds the sounds of the Inferno monsters into audio/sfx/inferno/ and lists them in
audio/sfx_library.tres: each one's own attack, its skills, its steps and how it dies.

Built the way the game's other sounds are (make_combat_sfx.py, make_boss_sfx.py): a low blow, dull
noise for dirt and breath, and recordings already in the project for whatever should sound real,
which is every throat (the Monster Cry), every rock, fire and blade (audio/sfx/skills, CC0) and the
spell work (audio/sfx/necromancer). No notes, chimes or synthetic voices: they read as a toy.
Levelled toward -12 LUFS like the rest (audio/CREDITS.md).

Run from the project root: python tools/audio/make_inferno_sfx.py
Needs numpy, and ffmpeg on PATH.
"""
import os
import re
import subprocess
from pathlib import Path

import numpy as np

import make_bulwark_sfx as base
from defeat_sounds import master
from make_bulwark_sfx import RATE, band, debris, decay, mix, noise, sweep, thump, times

OUT = os.path.join(base.ROOT, "audio", "sfx", "inferno")
SOURCES = os.path.join(base.ROOT, "audio", "sfx")
LIBRARY = os.path.join(base.ROOT, "audio", "sfx_library.tres")
CRY = "565954__algoto__monster-cry.wav"
# These sit a little hotter than the older effects after levelling, so the library trims them back.
TRIM = 2.0

_cache = {}


def unit(signal):
    return signal / (np.abs(signal).max() + 1e-9)


def load(path):
    if path not in _cache:
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(SOURCES, path), "-f", "f32le", "-ac", "1",
                              "-ar", str(RATE), "-"], check=True, capture_output=True).stdout
        _cache[path] = unit(np.frombuffer(raw, np.float32).astype(float))
    return _cache[path]


def edged(signal, attack=0.004, release=0.06):
    """Faded in and out, so a cut piece of a recording does not click."""
    n = len(signal)
    t = np.arange(n) / RATE
    return signal * np.clip(t / attack, 0, 1) * np.clip((n / RATE - t) / release, 0, 1)


def rec(path, pitch=1.0, start=0.0, length=None, low=30, high=6500, attack=0.004, release=0.08):
    """A piece of a recording of the project: from start, pitch times as fast, length seconds of it."""
    x = load(path)[int(start * RATE):]
    x = np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)
    if length:
        x = x[: int(length * RATE)]
    return unit(edged(band(x, low, high), attack, release))


def bend(path, points, seconds, start=0.0, low=60, high=4000, release=0.2):
    """A recording drawn out with its pitch moving through (share of the time, speed) points: a howl
    or a yelp out of one cry."""
    x = load(path)[int(start * RATE):]
    share = np.linspace(0, 1, int(seconds * RATE))
    speed = np.interp(share, [p[0] for p in points], [p[1] for p in points])
    at = np.cumsum(speed)
    y = np.interp(at, np.arange(len(x)), x, right=0.0)
    return unit(edged(band(y, low, high), 0.03, release))


def room(signal, seconds=0.7, wet=0.3, seed=5):
    """The sound across open ground: a soft, dull tail."""
    rng = np.random.default_rng(seed)
    tail = unit(band(rng.standard_normal(int(seconds * RATE)), 90, 2200)) * np.exp(-times(seconds) * 5.0 / seconds)
    n = len(signal) + len(tail)
    echo = np.fft.irfft(np.fft.rfft(signal, n) * np.fft.rfft(tail, n), n)
    out = unit(echo) * wet
    out[: len(signal)] += signal
    return unit(out)


def env(seconds, attack, release):
    t = times(seconds)
    return np.clip(t / attack, 0, 1) * np.clip((seconds - t) / release, 0, 1)


def dull(rng, seconds, low, high, rate, attack=0.004):
    return noise(rng, seconds, low, high) * decay(seconds, rate, attack)


def blow(pitch=1.0, weight=1.0):
    """The low end of anything that lands."""
    return thump(0.3 * weight, 140 * pitch, 40 * pitch, 24, 13 / weight, 2.8)


def rasp(rng, seconds, rate, low, high):
    """The hiss and scrape of something with a shell: noise ground into quick pulses."""
    t = times(seconds)
    wander = band(rng.standard_normal(len(t)), 2, 18)
    phase = np.cumsum(rate * (1 + 0.3 * unit(wander))) / RATE
    teeth = (0.5 + 0.5 * np.sin(2 * np.pi * phase)) ** 3
    return unit(noise(rng, seconds, low, high)[: len(t)] * (0.25 + 0.75 * teeth))


def drone(rng, seconds, points, flutter):
    """Heavy wings: a low rough hum beating fast, the pitch moving through (share, Hz) points."""
    t = times(seconds)
    f = np.interp(t / seconds, [p[0] for p in points], [p[1] for p in points])
    phase = np.cumsum(f * (1 + 0.04 * unit(band(rng.standard_normal(len(t)), 3, 30)))) / RATE
    saw = 2 * (phase % 1.0) - 1
    beat = 0.55 + 0.45 * np.sin(2 * np.pi * flutter * t)
    body = unit(band(saw * beat, 60, 700))
    air = unit(noise(rng, seconds, 300, 1800)[: len(t)] * beat)
    return unit(body + 0.45 * air)


def wet(rng, pitch=1.0, seconds=0.24):
    """Something molten and thick slapping down: a heavy splat and its bubbles."""
    t = times(seconds)
    bubbles = unit(band(rng.standard_normal(len(t)), 8, 45))
    gurgle = noise(rng, seconds, 110 * pitch, 750 * pitch)[: len(t)] * np.clip(0.35 + bubbles, 0, 1)
    return unit(mix((dull(rng, 0.1, 200 * pitch, 1400 * pitch, 34, 0.008), 0.9, 0.0),
                    (unit(gurgle) * decay(seconds, 3.2 / seconds, 0.015), 1.0, 0.015),
                    (blow(1.1 * pitch, 0.6), 0.5, 0.0)))


def crunch(rng, pitch=1.0):
    """Shell or stick giving way."""
    return mix((rec("impactWood_light_001.wav", 0.75 * pitch), 1.0, 0.0), (dull(rng, 0.14, 250, 2300, 26), 0.6, 0.008))


def rock(index, pitch=1.0, length=None):
    return rec("skills/ground_pound_%d.ogg" % index, pitch, length=length, high=5000)


def fire(pitch, start, length, attack=0.03, release=0.15):
    return rec("skills/firebomb.ogg", pitch, start, length, 90, 6000, attack, release)


def creak(rng, seconds, low=150, high=1100):
    """Stone grinding on stone."""
    t = times(seconds)
    grain = band(rng.standard_normal(len(t)), 9, 28)
    return unit(noise(rng, seconds, low, high)[: len(t)] * np.clip(unit(grain) * 2.4, 0, 1) * env(seconds, 0.1, 0.18))


def rumble(rng, seconds, low=28, high=150):
    return noise(rng, seconds, low, high) * env(seconds, seconds * 0.22, seconds * 0.5)


def build(rng):
    """name -> (takes, volume_db, priority, crowd, min_gap, max_instances)."""
    out = {}

    def add(name, make, volume, priority=0, takes=1, crowd=False, gap=0.0, copies=0):
        pitches = [1.0, 0.91, 1.08][:takes]
        out[name] = ([make(p) for p in pitches], volume, priority, crowd, gap, copies)

    def attack(name, make, volume=-13.0):
        add("atk_" + name, make, volume, 0, takes=2, crowd=True, gap=0.12, copies=2)

    def death(name, make, volume=-10.0):
        add("die_" + name, make, volume, 0, takes=2, crowd=True, gap=0.1, copies=3)

    # Each monster's own blow.
    attack("slime", lambda p: wet(rng, p))
    attack("spider", lambda p: mix((rasp(rng, 0.14, 60, 900, 3200) * env(0.14, 0.01, 0.07), 0.5, 0.0),
                                   (crunch(rng, p), 0.9, 0.08), (blow(1.4 * p, 0.5), 0.7, 0.08)))
    attack("beetle", lambda p: mix((blow(0.9 * p), 1.0, 0.0), (rock(1, 1.25 * p, 0.2), 0.5, 0.0),
                                   (dull(rng, 0.16, 150, 900, 24), 0.5, 0.01)))
    attack("crab", lambda p: mix((sweep(rng, 0.14, 200 * p, 800 * p, 0.7), 0.45, 0.0), (crunch(rng, 0.8 * p), 1.0, 0.11),
                                 (blow(1.0 * p), 0.8, 0.11)))
    attack("wasp", lambda p: mix((drone(rng, 0.18, [(0, 150 * p), (1, 230 * p)], 34) * env(0.18, 0.02, 0.06), 0.6, 0.0),
                                 (rec("impactPunch_heavy_001.wav", 1.25 * p), 0.8, 0.13)))
    attack("wolf", lambda p: mix((rec(CRY, 1.12 * p, 0.14, 0.26, 120, 3000, 0.012, 0.1), 0.85, 0.0),
                                 (crunch(rng, p), 0.6, 0.13), (blow(1.1 * p, 0.6), 0.7, 0.13)))
    attack("spore", lambda p: mix((sweep(rng, 0.18, 160 * p, 650 * p, 0.6), 0.6, 0.0), (wet(rng, 0.8 * p, 0.2), 0.9, 0.1)))
    attack("golem", lambda p: mix((blow(0.8 * p, 1.3), 1.0, 0.0), (rock(1, 0.85 * p), 0.8, 0.0),
                                  (fire(p, 0.8, 0.3), 0.3, 0.02)))
    attack("spirit", lambda p: mix((fire(1.1 * p, 0.05, 0.36, 0.08), 0.8, 0.0), (sweep(rng, 0.3, 150 * p, 900 * p, 0.6), 0.8, 0.0),
                                   (blow(0.9 * p), 0.8, 0.18)))
    attack("furnace", lambda p: mix((blow(0.65 * p, 1.6), 1.0, 0.0), (rock(2, 0.7 * p), 0.8, 0.0),
                                    (fire(0.8 * p, 0.8, 0.45), 0.4, 0.03)), -11.0)
    attack("lava", lambda p: mix((rec("skills/sword_long.ogg", 0.72 * p, high=4000), 0.8, 0.0),
                                 (blow(0.9 * p), 0.9, 0.14), (rock(3, p, 0.25), 0.5, 0.14), (fire(p, 0.8, 0.3), 0.3, 0.15)), -11.0)
    attack("basalt", lambda p: mix((rumble(rng, 0.35), 0.6, 0.0), (rock(1, 0.6 * p), 1.0, 0.08), (blow(0.55 * p, 1.9), 1.0, 0.08)), -9.0)

    # How they die.
    death("small", lambda p: mix((wet(rng, 1.1 * p, 0.2), 0.9, 0.0), (fire(1.2 * p, 0.8, 0.35, 0.02), 0.45, 0.04)))
    death("slime", lambda p: mix((wet(rng, 0.75 * p, 0.4), 1.0, 0.0), (wet(rng, 1.15 * p, 0.22), 0.6, 0.11),
                                 (fire(0.8 * p, 0.8, 0.6), 0.35, 0.08)))
    death("bug", lambda p: mix((rasp(rng, 0.34, 42 * p, 700, 2800) * env(0.34, 0.02, 0.2), 0.7, 0.0), (crunch(rng, 0.8 * p), 1.0, 0.18),
                               (wet(rng, 1.2 * p, 0.16), 0.5, 0.2)))
    death("beast", lambda p: mix((bend(CRY, [(0, 1.05 * p), (0.3, 0.95 * p), (1, 0.55 * p)], 0.9, 0.12, release=0.4), 1.0, 0.0),
                                 (blow(0.8 * p), 0.7, 0.62), (dull(rng, 0.3, 90, 700, 14), 0.4, 0.62)))
    death("stone", lambda p: mix((rock(2, 0.62 * p), 1.0, 0.0), (blow(0.55 * p, 2.0), 1.0, 0.0), (rumble(rng, 1.1), 0.6, 0.05),
                                 (rock(1, 0.85 * p), 0.55, 0.3), (rock(3, 1.05 * p), 0.4, 0.52),
                                 (debris(rng, 1.1, 0, 200, 1800), 0.6, 0.12)), -8.0)
    death("spirit", lambda p: mix((rec("necromancer/phantom.wav", 0.82 * p, high=3500, release=0.3), 0.9, 0.0),
                                  (fire(0.75 * p, 0.0, 0.8, 0.02, 0.5), 0.55, 0.0), (sweep(rng, 0.8, 1100 * p, 90, 0.08), 0.7, 0.0)), -9.0)

    add("step_heavy", lambda p: mix((thump(0.28, 90 * p, 32 * p, 22, 14, 2.6), 1.0, 0.0), (dull(rng, 0.16, 80, 800, 24, 0.008), 0.4, 0.008)),
        -14.0, takes=3, crowd=True, gap=0.22, copies=2)
    add("burn", lambda p: mix((fire(1.15 * p, 0.8, 0.42, 0.01), 1.0, 0.0), (sweep(rng, 0.22, 250 * p, 1100 * p, 0.3), 0.6, 0.0),
                              (blow(1.2 * p, 0.5), 0.4, 0.0)), -9.0, 1, takes=2, gap=0.3)
    add("blast", lambda p: mix((rec("tower_destroyed.wav", 0.85 * p, release=0.25), 1.0, 0.0), (blow(0.7 * p, 2.0), 1.0, 0.0),
                               (fire(0.8 * p, 0.0, 0.8, 0.01, 0.5), 0.45, 0.02), (debris(rng, 0.8, 0, 200, 2200), 0.4, 0.08)),
        -5.0, 1, takes=2, gap=0.08, copies=3)

    # Slime.
    add("slime_leap", lambda p: mix((wet(rng, 1.15, 0.2), 0.9, 0.0), (sweep(rng, 0.3, 140, 700, 0.7), 0.7, 0.05)), -9.0, 1)
    add("slime_merge", lambda p: mix((wet(rng, 0.6, 0.55), 1.0, 0.0), (wet(rng, 0.85, 0.3), 0.7, 0.18),
                                     (rec("necromancer/poison.wav", 0.62, 0.1, 0.6, high=1800, release=0.25), 0.5, 0.05),
                                     (blow(0.6, 1.4), 0.6, 0.3)), -7.0, 1)
    # Spider: silk drawn out, hissing tight.
    add("thread", lambda p: mix((sweep(rng, 0.85, 500, 2200, 0.85), 0.7, 0.0),
                                (rasp(rng, 0.85, 26, 1200, 3800) * env(0.85, 0.3, 0.15), 0.45, 0.0),
                                (fire(1.3, 0.8, 0.5, 0.2), 0.35, 0.35), (crunch(rng, 1.3), 0.45, 0.78)), -10.0, 1)
    # Beetle.
    add("gather", lambda p: mix((debris(rng, 1.15, 0, 120, 1600), 1.0, 0.0), (creak(rng, 1.1, 120, 900), 0.6, 0.0),
                                (rock(1, 0.9), 0.6, 0.93)), -9.0, 1)
    add("ball_roll", lambda p: mix((rumble(rng, 0.6, 35, 220), 1.0, 0.0), (debris(rng, 0.6, 0, 150, 1200), 0.45, 0.0)),
        -14.0, 0, takes=2, crowd=True, gap=0.3, copies=2)
    add("ball_kick", lambda p: mix((blow(1.0, 1.2), 1.0, 0.0), (rock(1, 1.0), 0.9, 0.0), (sweep(rng, 0.5, 150, 800, 0.35), 0.7, 0.05)),
        -5.0, 2)
    # Wasp.
    add("wasp_aim", lambda p: drone(rng, 0.85, [(0, 80), (1, 190)], 22) * env(0.85, 0.25, 0.08), -12.0, 1)
    add("wasp_dive", lambda p: mix((drone(rng, 0.4, [(0, 240), (1, 130)], 40) * env(0.4, 0.02, 0.12), 0.75, 0.0),
                                   (rec("skills/whirlwind.ogg", 0.8, release=0.12), 0.8, 0.02)), -8.0, 1)
    add("sting", lambda p: mix((blow(1.1), 1.0, 0.0), (rock(3, 1.3, 0.3), 0.7, 0.0), (crunch(rng, 0.7), 0.6, 0.02)), -7.0, 1)
    add("wasp_stuck", lambda p: drone(rng, 0.3, [(0, 100 * p), (0.5, 175 * p), (1, 90 * p)], 15) * env(0.3, 0.04, 0.12),
        -15.0, 1, takes=3, gap=0.2)
    # Wolf.
    add("wolf_howl", lambda p: room(mix(
        (bend(CRY, [(0, 0.62), (0.18, 0.86), (0.7, 0.8), (1, 0.55)], 1.3, 0.1, 90, 2600, 0.5), 1.0, 0.0),
        (bend(CRY, [(0, 0.45), (0.3, 0.62), (1, 0.42)], 1.2, 0.2, 70, 1400, 0.5), 0.45, 0.14)), 1.0, 0.4), -7.0, 2)
    add("wolf_split", lambda p: mix((rec("necromancer/phantom.wav", 1.05, high=3000), 0.7, 0.0),
                                    (sweep(rng, 0.6, 120, 900, 0.5), 0.9, 0.0), (dull(rng, 0.5, 100, 900, 7, 0.02), 0.5, 0.1)), -7.0, 2)
    add("wolf_growl", lambda p: rec(CRY, 0.55 * p, 0.3, 0.5, 70, 1800, 0.1, 0.18), -9.0, 1, takes=2, gap=0.15)
    add("wolf_pounce", lambda p: mix((rec(CRY, 0.95 * p, 0.1, 0.24, 100, 2600, 0.01, 0.12), 0.8, 0.0),
                                     (sweep(rng, 0.34, 180, 1000 * p, 0.55), 0.8, 0.03)), -8.0, 1, takes=2, gap=0.1)
    add("wolf_fade", lambda p: mix((sweep(rng, 0.5, 900 * p, 110, 0.1), 0.9, 0.0), (dull(rng, 0.45, 90, 1100, 8, 0.01), 0.7, 0.0),
                                   (rec("necromancer/phantom.wav", 0.7 * p, 0.2, 0.45, high=1500), 0.35, 0.0)),
        -11.0, 1, takes=2, gap=0.05, copies=3)
    add("wolf_yelp", lambda p: mix((bend(CRY, [(0, 1.15), (0.25, 1.3), (1, 0.7)], 0.45, 0.14, 150, 3200, 0.2), 1.0, 0.0),
                                   (blow(1.0, 0.8), 0.8, 0.0)), -7.0, 2)
    # Spore fiend: a wet intake, a cough that throws it, and the splat.
    add("spore_inhale", lambda p: mix((sweep(rng, 0.75, 130, 620, 0.92), 0.8, 0.0),
                                      (rec("necromancer/poison.wav", 0.72, 0.25, 0.75, high=1700, attack=0.3, release=0.06), 0.55, 0.0),
                                      (creak(rng, 0.7, 150, 700), 0.35, 0.05)), -10.0, 1)
    add("spore_spit", lambda p: mix((blow(1.3, 0.6), 0.9, 0.0), (wet(rng, 1.2, 0.2), 1.0, 0.0),
                                    (sweep(rng, 0.35, 900, 200, 0.15), 0.6, 0.02)), -8.0, 1)
    add("spore_splat", lambda p: mix((wet(rng, 0.65, 0.5), 1.0, 0.0), (wet(rng, 1.0, 0.24), 0.6, 0.09), (blow(0.8), 0.6, 0.0),
                                     (rec("necromancer/poison.wav", 0.9, 0.3, 0.7, high=2400, release=0.3), 0.4, 0.05)), -8.0, 1)
    # Crab.
    add("crab_snap", lambda p: mix((crunch(rng, 0.8), 1.0, 0.0), (crunch(rng, 0.95), 0.85, 0.16), (blow(1.2, 0.5), 0.5, 0.16),
                                   (sweep(rng, 0.2, 180, 650, 0.6), 0.4, 0.28)), -9.0, 1)
    add("crab_grab", lambda p: mix((crunch(rng, 0.55), 1.0, 0.0), (blow(0.8, 1.5), 1.0, 0.0),
                                   (rec("impactPunch_heavy_001.wav", 0.7), 0.8, 0.0), (dull(rng, 0.25, 90, 900, 16), 0.5, 0.02)), -5.0, 2)
    add("crab_squeeze", lambda p: mix((creak(rng, 0.34, 140, 1000), 0.9, 0.0), (wet(rng, 0.9 * p, 0.18), 0.55, 0.12),
                                      (fire(p, 0.8, 0.3), 0.3, 0.08)), -10.0, 2, takes=2)
    # Ember golem.
    add("golem_wind", lambda p: mix((rumble(rng, 0.85, 45, 220), 0.8, 0.0), (creak(rng, 0.8, 130, 900), 0.9, 0.0),
                                    (fire(0.7, 0.0, 0.8, 0.45, 0.1), 0.45, 0.0)), -9.0, 1)
    add("fist_launch", lambda p: mix((blow(0.9, 1.3), 1.0, 0.0), (rock(3, 1.0), 0.7, 0.0),
                                     (fire(1.1, 0.0, 0.8, 0.01, 0.4), 0.7, 0.0), (sweep(rng, 0.8, 1200, 180, 0.18), 0.8, 0.04)), -6.0, 2)
    add("fist_hit", lambda p: mix((blow(0.9 * p, 1.2), 1.0, 0.0), (rock(1, 0.95 * p), 0.9, 0.0)), -6.0, 2, takes=2, gap=0.08)
    add("fist_catch", lambda p: mix((rock(2, 1.1), 1.0, 0.0), (rock(3, 0.9), 0.85, 0.09), (blow(0.9), 0.7, 0.09)), -8.0, 1)
    # Elementals.
    add("absorb", lambda p: mix((rec("necromancer/charge.wav", 1.5, 0.3, 0.65, high=2600, attack=0.2), 0.8, 0.0),
                                (sweep(rng, 0.65, 90, 900, 0.92), 0.8, 0.0)), -10.0, 1, gap=0.1, copies=3)
    add("grow", lambda p: mix((blow(0.6, 2.0), 1.0, 0.0), (rec(CRY, 0.6, 0.1, 0.7, 70, 2200, 0.03, 0.3), 0.8, 0.02),
                              (fire(0.65, 0.0, 0.6, 0.01, 0.4), 0.6, 0.0)), -6.0, 2)
    add("flame_cast", lambda p: mix((rec("necromancer/charge.wav", 1.1, 0.2, 0.95, high=3000, attack=0.3, release=0.1), 0.6, 0.0),
                                    (fire(0.9, 0.0, 0.95, 0.6, 0.06), 0.8, 0.0)), -10.0, 1)
    add("flame_throw", lambda p: mix((sweep(rng, 0.42, 200, 1500, 0.3), 1.0, 0.0), (fire(1.25, 0.05, 0.42, 0.02), 0.7, 0.0)), -8.0, 1)
    add("flame_land", lambda p: mix((fire(1.0, 0.8, 0.6, 0.005, 0.35), 0.9, 0.0), (blow(1.0), 0.8, 0.0),
                                    (sweep(rng, 0.55, 1300, 150, 0.08), 0.8, 0.0)), -9.0, 1)
    # The yellow one's balls: three catching one after another, and one bursting where it lands.
    add("orbs", lambda p: mix(*[(fire(p * (0.85 + 0.15 * i), 0.8, 0.4, 0.01), 0.8, 0.16 * i) for i in range(3)],
                              *[(blow(p * (1.0 + 0.15 * i), 0.5), 0.45, 0.16 * i) for i in range(3)],
                              (sweep(rng, 0.85, 120, 700, 0.8), 0.6, 0.0)), -8.0, 1)
    add("orb_burst", lambda p: mix((fire(1.05 * p, 0.0, 0.55, 0.004, 0.35), 0.9, 0.0), (blow(0.85 * p, 1.1), 1.0, 0.0),
                                   (rock(1, 1.2 * p, 0.18), 0.35, 0.0)), -8.0, 1, takes=2, gap=0.08, copies=3)
    # Furnace golem.
    add("golem_wrench", lambda p: mix((creak(rng, 0.55, 130, 900), 0.9, 0.0), (rock(3, 0.75), 1.0, 0.4), (blow(0.8), 0.7, 0.4),
                                      (debris(rng, 0.45, 0, 150, 1500), 0.5, 0.45)), -8.0, 1)
    add("fissure", lambda p: room(mix((blow(0.45, 2.6), 1.0, 0.0), (rec("fortress_heavy_hit.wav", 0.9, release=0.2), 0.9, 0.0),
                                      (rock(2, 0.55), 0.9, 0.0), (fire(0.7, 0.0, 1.2, 0.03, 0.7), 0.6, 0.05),
                                      (rumble(rng, 1.3, 30, 160), 0.6, 0.05)), 0.8, 0.25), -4.0, 3)
    add("fissure_step", lambda p: mix((rock(1, 0.8 * p, 0.3), 0.9, 0.0), (fire(1.0 * p, 0.8, 0.35, 0.01), 0.5, 0.0),
                                      (blow(0.8 * p, 0.7), 0.6, 0.0)), -10.0, 1, takes=3, gap=0.05, copies=3)
    # Lava champion.
    add("challenge", lambda p: room(mix((rec(CRY, 0.55, 0.05, 1.5, 60, 2800, 0.04, 0.5), 1.0, 0.0),
                                        (rec(CRY, 0.4, 0.15, 1.4, 45, 900, 0.1, 0.5), 0.6, 0.06), (rumble(rng, 1.3, 28, 130), 0.5, 0.0)),
                                    1.1, 0.3), -4.0, 2)
    add("ring", lambda p: mix((fire(0.8, 0.0, 1.4, 0.05, 0.7), 0.8, 0.0), (sweep(rng, 1.3, 80, 1100, 0.3), 0.9, 0.0),
                              (blow(0.5, 2.4), 0.9, 0.0), (rock(2, 0.6), 0.6, 0.05), (rock(1, 0.75), 0.45, 0.22),
                              (debris(rng, 0.9, 0, 150, 1500), 0.4, 0.1)), -6.0, 2)
    add("ring_touch", lambda p: mix((fire(1.3 * p, 0.8, 0.22, 0.005, 0.1), 0.9, 0.0), (blow(1.3 * p, 0.5), 0.6, 0.0)),
        -13.0, 0, takes=2, gap=0.25)
    add("swing_heavy", lambda p: mix((rec("skills/sword_long.ogg", 0.7 * p, high=3500), 0.9, 0.0),
                                     (sweep(rng, 0.34, 100 * p, 650 * p, 0.55), 0.9, 0.0)), -8.0, 1, takes=3, gap=0.05)
    add("slam", lambda p: mix((blow(0.6 * p, 2.0), 1.0, 0.0), (rock(2, 0.7 * p), 1.0, 0.0), (rumble(rng, 0.8), 0.55, 0.02),
                              (debris(rng, 0.8, 0, 150, 1800), 0.5, 0.08)), -5.0, 2, takes=2, gap=0.1)
    # Basalt golem.
    add("clank", lambda p: mix((rock(3, 1.35 * p, 0.14), 0.9, 0.0), (rec("impactWood_light_001.wav", 1.2 * p), 0.6, 0.0),
                               (blow(1.5 * p, 0.35), 0.5, 0.0)), -12.0, 1, takes=3, gap=0.1, copies=2)
    add("crack", lambda p: room(mix((rock(2, 0.8), 1.0, 0.0), (rock(1, 0.55), 1.0, 0.03), (blow(0.5, 2.4), 1.0, 0.0),
                                    (rec(CRY, 0.48, 0.1, 1.2, 50, 1800, 0.05, 0.5), 0.7, 0.18),
                                    (debris(rng, 1.3, 0, 150, 2000), 0.6, 0.12), (fire(0.75, 0.0, 1.1, 0.05, 0.6), 0.4, 0.1)),
                                0.9, 0.25), -3.0, 3)
    add("golem_curl", lambda p: mix((creak(rng, 0.7, 120, 900), 0.8, 0.0), (rock(1, 0.85), 0.6, 0.12), (rock(3, 0.7), 0.7, 0.34),
                                    (rock(2, 0.6), 0.9, 0.6), (blow(0.7, 1.4), 0.8, 0.6)), -8.0, 1)
    add("golem_roll", lambda p: mix((rumble(rng, 1.0, 30, 200), 1.0, 0.0), (debris(rng, 1.0, 0, 120, 1300), 0.55, 0.0),
                                    *[(blow(0.75, 0.9), 0.55, 0.06 + i * 0.22) for i in range(4)],
                                    *[(rock(1 + i % 3, 0.8, 0.2), 0.3, 0.06 + i * 0.22) for i in range(4)]), -6.0, 2)
    add("golem_storm", lambda p: mix((creak(rng, 0.8, 120, 800), 0.6, 0.0), (rumble(rng, 0.9, 40, 260), 0.8, 0.0),
                                     (rec("necromancer/charge.wav", 0.8, 0.2, 0.9, high=1600), 0.45, 0.0),
                                     (rock(3, 0.65), 0.6, 0.55)), -7.0, 2)
    add("golem_whirl", lambda p: mix((rec("skills/whirlwind.ogg", 0.58 * p, high=2400, release=0.15), 1.0, 0.0),
                                     (rock(1, 1.0 * p, 0.14), 0.35, 0.12), (blow(0.8 * p, 0.7), 0.4, 0.1)), -9.0, 1, takes=3, gap=0.2)
    add("golem_fling", lambda p: mix((rec(CRY, 0.7, 0.14, 0.45, 70, 2000, 0.02, 0.2), 0.6, 0.0),
                                     (sweep(rng, 0.6, 140, 900, 0.3), 1.0, 0.02), (rock(3, 0.9), 0.6, 0.0)), -6.0, 2)
    add("golem_land", lambda p: mix((blow(0.75 * p, 1.6), 1.0, 0.0), (rock(2, 0.8 * p), 0.8, 0.0),
                                    (wet(rng, 0.8 * p, 0.3), 0.45, 0.02), (fire(p, 0.8, 0.5, 0.01), 0.45, 0.02)),
        -7.0, 2, takes=2, gap=0.06, copies=3)
    return out


def library(sounds):
    """Rewrites this map's entries of the sound library (ids beginning inf_)."""
    with open(LIBRARY, "rb") as f:
        raw = f.read()
    crlf = b"\r\n" in raw
    text = raw.decode("utf-8").replace("\r\n", "\n")
    text = re.sub(r'\[ext_resource [^\n]*id="inferno_file_[^\n]*\n', "", text)
    text = re.sub(r'\[sub_resource type="Resource" id="entry_inf_[^\]]*\]\n(?:[^\n]+\n)*\n', "", text)
    text = re.sub(r', SubResource\("entry_inf_[^"]*"\)', "", text)

    files, entries, listed = "", "", ""
    for name, (takes, volume, priority, crowd, gap, copies) in sounds.items():
        stems = [name if len(takes) == 1 else "%s_%d" % (name, i + 1) for i in range(len(takes))]
        for stem in stems:
            files += '[ext_resource type="AudioStream" path="res://audio/sfx/inferno/%s.wav" id="inferno_file_%s"]\n' % (stem, stem)
        entry = ['[sub_resource type="Resource" id="entry_inf_%s"]' % name, 'script = ExtResource("1_entry")',
                 'id = &"inf_%s"' % name, 'stream = ExtResource("inferno_file_%s")' % stems[0], 'bus = &"SFX"',
                 "volume_db = %.1f" % (volume - TRIM), "priority = %d" % priority]
        if len(stems) > 1:
            entry.append("variants = Array[AudioStream]([%s])" %
                         ", ".join('ExtResource("inferno_file_%s")' % s for s in stems[1:]))
        if gap:
            entry.append("min_gap = %s" % gap)
        if copies:
            entry.append("max_instances = %d" % copies)
        if crowd:
            entry.append("crowd = true")
        entries += "\n".join(entry) + "\n\n"
        listed += ', SubResource("entry_inf_%s")' % name

    first_sub = text.index("[sub_resource ")
    text = text[:first_sub].rstrip("\n") + "\n" + files + "\n" + text[first_sub:]
    at = text.index("[resource]")
    text = text[:at] + entries + text[at:]
    text, done = re.subn(r"(\nentries = [^\n]*)\]\)", lambda m: m.group(1) + listed + "])", text)
    assert done == 1
    with open(LIBRARY, "wb") as f:
        f.write((text.replace("\n", "\r\n") if crlf else text).encode("utf-8"))


def main():
    os.makedirs(OUT, exist_ok=True)
    sounds = build(np.random.default_rng(31))
    wanted = set()
    for name, (takes, *_rest) in sounds.items():
        for i, take in enumerate(takes):
            stem = name if len(takes) == 1 else "%s_%d" % (name, i + 1)
            wanted.add(stem + ".wav")
            master(Path(OUT) / (stem + ".wav"), unit(band(take, 28, 7000)))
    for file in os.listdir(OUT):
        if file.removesuffix(".import") not in wanted:
            os.remove(os.path.join(OUT, file))
    library(sounds)
    print(len(sounds), "sounds,", len(wanted), "files")


if __name__ == "__main__":
    main()
