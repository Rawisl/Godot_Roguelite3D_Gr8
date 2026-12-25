"""Builds audio/sfx/dark_point/crystal_catch.wav: a crystal beside a lane of the dark point catching fire. A short
whoomp under a glassy note; LaneGuide plays it higher for each crystal on the way to the barrier.

Synthesised here with the helpers of the other sound scripts, no recordings.
Run from the project root: python tools/audio/make_lane_crystal_sfx.py
"""
import os

import numpy as np

import make_bulwark_sfx as base
from make_bulwark_sfx import decay, mix, noise, ring
from make_combat_sfx import bell
from make_enemy_skill_sfx import whoomp


def crystal_catch(rng):
    return mix(
        (whoomp(rng, 1.7, 0.5), 0.75, 0.0),
        (bell(440.0, 0.9), 0.55, 0.02),
        (ring(0.7, (1320, 2217, 3520), 7), 0.16, 0.02),
        (noise(rng, 0.3, 3500, 9000) * decay(0.3, 14, 0.01), 0.07, 0.0))


if __name__ == "__main__":
    base.OUT = os.path.join(base.ROOT, "audio", "sfx", "dark_point")
    os.makedirs(base.OUT, exist_ok=True)
    base.save("crystal_catch", crystal_catch(np.random.default_rng(600)), 0.8)
