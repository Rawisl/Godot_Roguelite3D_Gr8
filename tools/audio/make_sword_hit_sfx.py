"""Builds what the fire sword sounds like as it touches an enemy, and an enemy struck down by the commander, into
audio/sfx/combat/: fire_hit_1..3 (a gust of flame that flares up and crackles) and hero_kill_1..3 (a deep blow, a crack
and the breath after it). The twin blades' hits come from make_sword_sfx.gd.
They play on top of the hit every sword has (sword_hit_bone, sword_hit_armor).

Synthesised here with the helpers of make_bulwark_sfx.py: no recordings and no licence needed.
Run from the project root: python tools/audio/make_sword_hit_sfx.py
"""
import numpy as np

import make_bulwark_sfx as base
from make_bulwark_sfx import RATE, decay, mix, noise, ring, sweep, thump, times
from make_combat_sfx import OUT


def crackle(rng, seconds, count):
    """Embers popping: short dull ticks, thinning out."""
    out = np.zeros(int(seconds * RATE))
    for at in np.sort(rng.random(count) ** 1.6) * (seconds - 0.03):
        tick = noise(rng, 0.018, 900, 5200) * decay(0.018, 260) * rng.uniform(0.35, 1.0)
        start = int(at * RATE)
        out[start:start + len(tick)] += tick[:len(out) - start]
    return out


def flare(rng, pitch):
    """Flame bursting off the wound: a soft thud of air, the gust over it, and what crackles after."""
    t = times(0.42)
    gust = noise(rng, 0.42, 120 * pitch, 2100 * pitch)[:len(t)]
    flutter = 0.75 + 0.25 * np.sin(2 * np.pi * 27 * pitch * t + rng.random() * 6)
    return mix(
        (thump(0.18, 140 * pitch, 52, 26, 20, 2.0), 0.7, 0.0),
        (gust * flutter * decay(0.42, 9, 0.012), 1.0, 0.0),
        (sweep(rng, 0.3, 700 * pitch, 2600 * pitch, 0.25), 0.35, 0.0),
        (crackle(rng, 0.38, 13), 0.55, 0.05),
    )


def clink(rng, pitch):
    """Thin steel, gone at once."""
    return mix(
        (ring(0.2, [1480 * pitch, 2890 * pitch, 4370 * pitch], 34), 0.7, 0.0),
        (noise(rng, 0.03, 2600, 9500) * decay(0.03, 170), 0.9, 0.0),
        (sweep(rng, 0.12, 1500 * pitch, 4200 * pitch, 0.3), 0.35, 0.004),
    )


def fell(rng, pitch):
    """The blow that ends it: lower and longer than a hit, one hard crack, and air rushing after the body."""
    return mix(
        (thump(0.42, 118 * pitch, 34, 17, 9.5, 3.2), 1.0, 0.0),
        (noise(rng, 0.05, 900, 6200) * decay(0.05, 85), 0.85, 0.0),
        (ring(0.22, [340 * pitch, 610 * pitch, 1130 * pitch], 21), 0.3, 0.004),
        (sweep(rng, 0.34, 900 * pitch, 180 * pitch, 0.2), 0.42, 0.03),
    )


def main():
    base.OUT = OUT
    rng = np.random.default_rng(87)
    for i, pitch in enumerate([1.0, 1.12, 0.9]):
        base.save("fire_hit_%d" % (i + 1), flare(rng, pitch), 0.72)
        clink(rng, pitch)  # Not saved. It draws from rng, and fire_hit_2 and 3 were made with what it leaves.
    # A generator of its own, so the sounds above stay as they were.
    rng = np.random.default_rng(88)
    for i, pitch in enumerate([1.0, 1.09, 0.92]):
        base.save("hero_kill_%d" % (i + 1), fell(rng, pitch), 0.9)


if __name__ == "__main__":
    main()
