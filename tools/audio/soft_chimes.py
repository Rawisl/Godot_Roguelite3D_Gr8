"""Synthesizes the two chimes heard over and over in a run: a level up, and the skill cards on the table (each
purchase and refresh). Soft mallet notes between 390 and 880 Hz: the effects they replace sat at 2.3-3.5 kHz and at
7.3 kHz, where the ear is quick to hurt.

Usage: python tools/audio/soft_chimes.py <out_dir>
Writes level_up.wav and skill_cards.wav (44.1 kHz, 16-bit, mono). Needs nothing but Python.
"""
import math
import os
import struct
import sys
import wave

SR = 44100
# Partials of a wooden bar with a soft mallet: ratio to the note, loudness, how much faster it dies away.
PARTIALS = ((1.0, 1.0, 1.0), (2.0, 0.22, 1.7), (3.93, 0.07, 4.0))
# Start in seconds, note in Hz, loudness, seconds to fall to a third.
SOUNDS = {
    "level_up": (0.95, ((0.0, 440.00, 0.75, 0.16), (0.09, 587.33, 0.85, 0.18), (0.20, 880.00, 0.80, 0.24), (0.20, 440.00, 0.45, 0.26))),
    "skill_cards": (0.45, ((0.0, 392.00, 0.80, 0.09), (0.055, 523.25, 0.70, 0.12))),
}
ATTACK = 0.006
PEAK = 0.6


def note(out, start, freq, loud, fall):
    first = int(start * SR)
    for i in range(first, len(out)):
        t = (i - first) / SR
        rise = 0.5 - 0.5 * math.cos(math.pi * min(t / ATTACK, 1.0))
        for ratio, level, speed in PARTIALS:
            out[i] += rise * loud * level * math.exp(-t * speed / fall) * math.sin(2 * math.pi * freq * ratio * t)


def main():
    folder = sys.argv[1]
    os.makedirs(folder, exist_ok=True)
    for name, (length, notes) in SOUNDS.items():
        out = [0.0] * int(length * SR)
        for one in notes:
            note(out, *one)
        end = 0.06 * SR
        out = [v * min((len(out) - i) / end, 1.0) for i, v in enumerate(out)]
        top = max(map(abs, out))
        with wave.open(os.path.join(folder, name + ".wav"), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(SR)
            file.writeframes(b"".join(struct.pack("<h", int(v / top * PEAK * 32767)) for v in out))


if __name__ == "__main__":
    main()
