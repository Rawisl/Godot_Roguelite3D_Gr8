"""Synthesizes the wave deck draw sound: a quick riffle of cards, then a soft rising shimmer.

Usage: python tools/audio/wave_deck_sound.py <out_dir>
Writes wave_deck_draw.wav (44.1 kHz, 16-bit, stereo).
The file in audio/sfx/ is then brought to the level of the other effects (about -12 LUFS, peaks
under -1 dB) with:
  ffmpeg -i wave_deck_draw.wav -af "volume=4.8dB,alimiter=limit=0.87:level=false:attack=1:release=40" out.wav
"""
import os
import sys

import numpy as np
from scipy.io import wavfile

SR = 44100
rng = np.random.default_rng(20261204)


def band_noise(n, lo, hi):
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= (f > lo) & (f < hi)
    x = np.fft.irfft(spec, n)
    return x / (np.abs(x).max() + 1e-9)


def flick(length_s, lo, hi):
    """One card snapping past the thumb: a band of noise with a sharp attack and fast decay."""
    n = int(length_s * SR)
    t = np.arange(n) / SR
    return band_noise(n, lo, hi) * np.minimum(t / 0.002, 1.0) * np.exp(-t / (length_s * 0.25))


def main():
    out = sys.argv[1]
    total = int(1.1 * SR)
    left = np.zeros(total)
    right = np.zeros(total)
    # Riffle: six flicks speeding up a little and panning across.
    at = 0.0
    for i in range(6):
        f = flick(0.07, 1800 + 250 * i, 7500) * (0.55 + 0.08 * i)
        start = int(at * SR)
        pan = 0.25 + 0.1 * i
        left[start:start + len(f)] += f * np.sqrt(1 - pan)
        right[start:start + len(f)] += f * np.sqrt(pan)
        at += 0.055 - 0.004 * i
    # Shimmer: three soft sine partials gliding up, faded in after the riffle.
    t = np.arange(total) / SR
    env = np.clip((t - 0.22) / 0.12, 0, 1) * np.exp(-np.clip(t - 0.34, 0, None) / 0.28)
    glide = 1 + 0.12 * np.clip((t - 0.22) / 0.5, 0, 1)
    shimmer = np.zeros(total)
    for freq, amp in ((880.0, 0.5), (1318.5, 0.35), (1760.0, 0.25)):
        phase = 2 * np.pi * np.cumsum(freq * glide) / SR
        shimmer += amp * np.sin(phase) * (1 + 0.15 * np.sin(2 * np.pi * 7 * t))
    left += shimmer * env * 0.32
    right += shimmer * env * 0.32
    fade = np.clip((total - np.arange(total)) / (0.05 * SR), 0, 1)
    stereo = np.stack([left * fade, right * fade], 1)
    stereo *= 0.7 / np.abs(stereo).max()
    os.makedirs(out, exist_ok=True)
    wavfile.write(os.path.join(out, "wave_deck_draw.wav"), SR, (stereo * 32767).astype(np.int16))


if __name__ == "__main__":
    main()
