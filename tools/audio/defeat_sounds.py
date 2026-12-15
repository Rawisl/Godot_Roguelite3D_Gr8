"""Synthesizes the sounds of the fortress being lost.

Usage: python tools/audio/defeat_sounds.py audio/sfx/defeat
Writes 44.1 kHz 16-bit mono .wav files, brought toward -12 LUFS with peaks held at -1 dB as the
other effects are (the limiter takes at most 6 dB off). Needs numpy, and ffmpeg on PATH.

Everything is synthesized but the horde's voices: those are layers of the CC0 monster cry in
audio/sfx/ (565954, Algoto), shifted in pitch and time.
"""
import re
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
CRY = ROOT / "audio" / "sfx" / "565954__algoto__monster-cry.wav"
TARGET_LUFS = -12.0
rng = np.random.default_rng(20261215)


def silence(seconds):
    return np.zeros(int(seconds * SR))


def clock(n):
    return np.arange(n) / SR


def add(out, sound, at, gain=1.0):
    start = int(at * SR)
    end = min(len(out), start + len(sound))
    if end > start:
        out[start:end] += sound[: end - start] * gain


def band_noise(seconds, lo, hi):
    n = int(seconds * SR)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    # Soft edges, so the band does not ring.
    shape = 1.0 / (1.0 + (lo / np.maximum(f, 1.0)) ** 4) / (1.0 + (f / hi) ** 4)
    x = np.fft.irfft(spec * shape, n)
    return x / (np.abs(x).max() + 1e-9)


def hit_env(n, attack, decay):
    t = clock(n)
    return np.minimum(t / attack, 1.0) * np.exp(-t / decay)


def modes(seconds, table):
    """Struck body: (frequency, level, decay seconds) each."""
    t = clock(int(seconds * SR))
    out = np.zeros(len(t))
    for freq, level, decay in table:
        out += level * np.exp(-t / decay) * np.sin(2 * np.pi * freq * t + rng.uniform(0, 6.28))
    return out * np.minimum(t / 0.001, 1.0)


def thud(seconds, start_hz, end_hz, decay):
    t = clock(int(seconds * SR))
    freq = end_hz + (start_hz - end_hz) * np.exp(-t / 0.04)
    return np.sin(2 * np.pi * np.cumsum(freq) / SR) * hit_env(len(t), 0.002, decay)


def wood_knock(pitch=1.0, seconds=0.35):
    body = modes(seconds, ((180 * pitch, 1.0, 0.07), (312 * pitch, 0.7, 0.05), (527 * pitch, 0.5, 0.035),
                           (893 * pitch, 0.3, 0.022), (1420 * pitch, 0.18, 0.014)))
    contact = band_noise(seconds, 300, 4500) * hit_env(len(body), 0.0008, 0.012)
    return body * 0.6 + contact * 0.8


def stone_knock(pitch=1.0, seconds=0.25):
    contact = band_noise(seconds, 400 * pitch, 2600 * pitch) * hit_env(int(seconds * SR), 0.001, 0.03)
    return contact + thud(seconds, 160 * pitch, 80 * pitch, 0.05) * 0.8


def room(x, seconds=0.5, mix=0.25):
    """A short stone courtyard: decaying noise convolved with the sound."""
    tail = band_noise(seconds, 150, 3500) * np.exp(-clock(int(seconds * SR)) / (seconds * 0.3))
    n = len(x) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)[: len(x)]
    wet /= np.abs(wet).max() + 1e-9
    return x * (1 - mix) + wet * mix * np.abs(x).max()


def gate_ram():
    out = silence(1.1)
    add(out, thud(0.7, 150, 48, 0.16), 0.0, 1.3)
    add(out, wood_knock(0.7, 0.5), 0.0, 1.0)
    add(out, wood_knock(0.95), 0.012, 0.6)
    # The hinges complain.
    t = clock(int(0.55 * SR))
    creak_hz = 210 + 70 * np.sin(2 * np.pi * 3.1 * t) + 40 * band_noise(0.55, 2, 14)
    creak = np.sign(np.sin(2 * np.pi * np.cumsum(creak_hz) / SR)) * np.sin(np.pi * t / 0.55) ** 2
    add(out, creak * (0.6 + 0.4 * band_noise(0.55, 20, 60)), 0.18, 0.09)
    return room(out, 0.45, 0.2)


def gate_break():
    out = silence(2.4)
    add(out, thud(1.1, 170, 36, 0.3), 0.0, 1.6)
    add(out, band_noise(0.5, 120, 2500) * hit_env(int(0.5 * SR), 0.002, 0.12), 0.0, 1.0)
    # Splintering: many sharp snaps, thick at first.
    for _ in range(70):
        at = rng.exponential(0.2)
        length = rng.uniform(0.012, 0.06)
        lo = rng.uniform(700, 2500)
        snap = band_noise(length, lo, lo * 3) * hit_env(int(length * SR), 0.0004, length * 0.3)
        add(out, snap, at, rng.uniform(0.15, 0.75) * np.exp(-at / 0.6))
    # Planks and fittings coming to rest.
    for at, pitch, gain in ((0.16, 0.8, 0.9), (0.33, 1.2, 0.55), (0.52, 0.65, 0.95), (0.71, 1.05, 0.5),
                            (0.86, 0.9, 0.55), (1.12, 1.35, 0.3), (1.38, 0.75, 0.25)):
        add(out, wood_knock(pitch), at, gain)
    add(out, thud(0.8, 90, 40, 0.2), 0.55, 1.0)
    add(out, band_noise(2.3, 40, 280) * hit_env(int(2.3 * SR), 0.05, 0.6), 0.05, 0.55)
    return room(out, 0.7, 0.22)


def wall_crumble():
    out = silence(2.6)
    n = int(2.6 * SR)
    t = clock(n)
    rumble = band_noise(2.6, 30, 220) * np.minimum(t / 0.08, 1.0) * np.exp(-np.maximum(t - 0.5, 0) / 0.6)
    add(out, rumble, 0.0, 0.9)
    add(out, thud(0.8, 110, 38, 0.22), 0.0, 1.1)
    for _ in range(46):
        at = rng.gamma(2.0, 0.28)
        add(out, stone_knock(rng.uniform(0.6, 1.9)), at, rng.uniform(0.12, 0.6) * np.exp(-at / 1.3))
    add(out, band_noise(2.4, 900, 5000) * hit_env(int(2.4 * SR), 0.2, 0.7), 0.05, 0.12)
    return room(out, 0.6, 0.2)


def horn_note(freq, seconds):
    n = int(seconds * SR)
    t = clock(n)
    bend = 1.0 - 0.06 * np.exp(-t / 0.12) + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t - 0.3, 0, 1)
    phase = 2 * np.pi * np.cumsum(freq * bend) / SR
    env = np.minimum(t / 0.14, 1.0) * np.clip((seconds - t) / 0.25, 0, 1)
    out = np.zeros(n)
    for harmonic in range(1, 16):
        # Upper harmonics open with the breath and sit under a brassy formant near 700 Hz.
        f = freq * harmonic
        formant = 0.35 + np.exp(-((f - 700.0) / 500.0) ** 2)
        out += np.sin(phase * harmonic) * formant / harmonic ** 0.8 * np.minimum(t / (0.05 + 0.02 * harmonic), 1.0)
    breath = band_noise(seconds, 500, 2200) * 0.12
    return np.tanh((out / 2.2 + breath) * 1.4) * env


def war_horn():
    out = silence(3.6)
    for detune, gain in ((1.0, 1.0), (1.007, 0.6), (0.5, 0.45)):
        add(out, horn_note(146.8 * detune, 1.1), 0.0, gain)
        add(out, horn_note(196.0 * detune, 1.8), 1.2, gain)
    return room(out, 1.0, 0.35)


def read_cry():
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(CRY), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def resample(x, speed):
    return np.interp(np.arange(0, len(x) - 1, speed), np.arange(len(x)), x)


def horde_roar():
    cry = read_cry()
    cry /= np.abs(cry).max() + 1e-9
    out = silence(3.8)
    for _ in range(34):
        voice = resample(cry, rng.uniform(0.62, 1.45))
        voice *= np.minimum(clock(len(voice)) / 0.06, 1.0)
        add(out, voice, rng.uniform(0.0, 2.0), rng.uniform(0.2, 0.75))
    # The mass of them under the single voices.
    t = clock(len(out))
    swell = np.clip(t / 0.5, 0, 1) * np.clip((3.8 - t) / 1.4, 0, 1)
    crowd = band_noise(3.8, 250, 1100) * (1.0 + 0.5 * band_noise(3.8, 2, 9))
    add(out, crowd * swell, 0.0, 1.6)
    return room(out * np.clip((3.8 - t) / 0.9, 0, 1), 0.8, 0.3)


def horde_march():
    seconds = 4.5
    out = silence(seconds)
    for _ in range(240):
        at = rng.uniform(0.0, seconds - 0.2)
        near = np.sin(np.pi * at / seconds) ** 0.7
        step = thud(0.12, rng.uniform(120, 180), rng.uniform(55, 80), 0.028)
        step += band_noise(0.12, 500, 3000) * hit_env(len(step), 0.001, 0.014) * 0.45
        add(out, step, at, rng.uniform(0.3, 1.0) * near)
    # Bone and iron knocking together as they run.
    for _ in range(60):
        at = rng.uniform(0.0, seconds - 0.3)
        add(out, modes(0.12, ((rng.uniform(1400, 3200), 1.0, 0.02), (rng.uniform(3300, 5200), 0.5, 0.012))),
            at, rng.uniform(0.05, 0.16) * np.sin(np.pi * at / seconds))
    return room(out, 0.4, 0.15)


def war_drum(pitch=1.0):
    n = int(1.6 * SR)
    skin = thud(1.6, 110 * pitch, 52 * pitch, 0.42)
    slap = band_noise(1.6, 100, 900) * hit_env(n, 0.002, 0.07)
    return skin + slap * 0.55


def defeat_drums():
    seconds = 8.0
    out = silence(seconds)
    for at, pitch, gain in ((0.0, 1.0, 1.0), (1.5, 1.0, 0.85), (2.25, 1.25, 0.45), (3.0, 1.0, 0.9),
                            (4.5, 0.9, 0.85), (5.25, 1.15, 0.4), (6.0, 0.8, 1.0)):
        add(out, war_drum(pitch), at, gain)
    # A low minor drone under them: D, A and F.
    t = clock(len(out))
    drone = np.zeros(len(out))
    for freq, level in ((73.4, 1.0), (110.0, 0.55), (87.3, 0.5), (146.8, 0.25)):
        for detune in (0.997, 1.003):
            for harmonic in (1, 2, 3, 4):
                drone += level / harmonic ** 1.6 * np.sin(2 * np.pi * freq * detune * harmonic * t)
    drone *= np.clip(t / 2.0, 0, 1) * np.clip((seconds - t) / 2.0, 0, 1)
    add(out, drone / np.abs(drone).max(), 0.0, 0.4)
    add(out, horn_note(110.0, 2.6), 4.4, 0.35)
    return room(out, 1.2, 0.3)


def loudness(path):
    log = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-af", "ebur128", "-f", "null", "-"],
                         capture_output=True, text=True, check=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", log)[-1])


def write(path, x):
    with wave.open(str(path), "wb") as out:
        out.setparams((1, 2, SR, 0, "NONE", "not compressed"))
        out.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def master(path, x):
    fade = np.clip((len(x) - np.arange(len(x))) / (0.04 * SR), 0, 1)
    x = x * fade
    x *= 0.89 / np.abs(x).max()
    write(path, x)
    gain = min(TARGET_LUFS - loudness(path), 6.0)
    levelled = path.with_suffix(".tmp.wav")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(path), "-af",
                    f"volume={gain:.2f}dB,alimiter=limit=0.89:level=false:attack=1:release=40",
                    "-ar", str(SR), "-ac", "1", "-c:a", "pcm_s16le", str(levelled)], check=True)
    levelled.replace(path)


def main():
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for name, make in (("gate_ram", gate_ram), ("gate_break", gate_break), ("wall_crumble", wall_crumble),
                       ("war_horn", war_horn), ("horde_roar", horde_roar),
                       ("horde_march", horde_march), ("defeat_drums", defeat_drums)):
        path = folder / f"{name}.wav"
        master(path, make())
        print(f"{name}: {loudness(path):.1f} LUFS")


if __name__ == "__main__":
    main()
