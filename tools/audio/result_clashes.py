"""Render the result screen's two metal impacts with the Python standard library.

Usage: python tools/audio/result_clashes.py audio/sfx
"""
import math
import random
import struct
import sys
import wave
from pathlib import Path

RATE = 44100
# Inharmonic modes: frequency, level and decay time in seconds. Close pairs beat
# against one another while the short, low modes give the hit its weight.
MODES = (
    (143, .76, .021), (219, .48, .034), (368, .55, .032), (552, .29, .057),
    (937, .27, .094), (1201, .18, .069), (1577, .24, .137), (1586, .14, .108),
    (2341, .24, .071), (2916, .19, .145), (2924, .14, .120), (3542, .16, .061),
    (4347, .10, .089), (4981, .12, .049), (6233, .065, .039), (7227, .08, .018),
)


def clash(right):
    rng = random.Random(131 if right else 130)
    pitch = 1.184 if right else 1.0
    modes = [(math.tau * hz * (pitch if hz > 600 else 1), gain, decay, rng.random() * math.tau)
             for hz, gain, decay in MODES]
    dry = []
    low = high = 0.0
    length = .82 if right else .74
    for i in range(int(RATE * length)):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        low += .12 * (noise - low)
        high += .72 * (noise - high)
        contact = (high - low) * (2.3 * math.exp(-t / .008) + .42 * math.exp(-t / .047))
        ring = sum(level * math.exp(-t / decay) * math.sin(freq * t + phase)
                   for freq, level, decay, phase in modes)
        envelope = min(1, t / .0006, (length - t) / .05)
        dry.append(envelope * math.tanh((ring + contact) * (1.28 if right else 1.1)))

    # Offset early reflections in the two channels, with a slight directional
    # bias on the direct sound. The dry transient stays in phase in mono.
    stereo = []
    for i, sample in enumerate(dry):
        for channel in (0, 1):
            delay = (865, 1745, 2837) if channel else (1013, 2146, 3341)
            room = sum(dry[i - d] * g for d, g in zip(delay, (.14, .084, .05)) if i >= d)
            stereo.append(sample * (1 if channel == right else .81) + room)
    scale = .84 * 32767 / max(map(abs, stereo))
    return struct.pack(f"<{len(stereo)}h", *(round(s * scale) for s in stereo))


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for side in ("left", "right"):
        with wave.open(str(folder / f"result_clash_{side}.wav"), "wb") as out:
            out.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
            out.writeframes(clash(side == "right"))
