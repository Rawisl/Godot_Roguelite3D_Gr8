"""Builds the Bulwark's own sounds into audio/sfx/bulwark/.

Each heavy hit is three layers baked into one file (web playback runs no bus effects): a low thump
whose pitch drops, a short crack, and a rumbling tail. Everything is synthesised here except the
roar, which is the CC0 Monster Cry already in the project (audio/CREDITS.md) pitched down.

Run from the project root: python tools/audio/make_bulwark_sfx.py
"""
import os
import wave

import numpy as np

RATE = 44100
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "audio", "sfx", "bulwark")
CRY = os.path.join(ROOT, "audio", "sfx", "565954__algoto__monster-cry.wav")


def times(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def band(signal, low, high, soft=0.25):
    """Keeps low..high Hz, with soft edges."""
    spectrum = np.fft.rfft(signal)
    freq = np.fft.rfftfreq(len(signal), 1.0 / RATE)
    rise = np.clip((freq - low * (1 - soft)) / max(1.0, low * soft * 2), 0, 1)
    fall = np.clip((high * (1 + soft) - freq) / max(1.0, high * soft * 2), 0, 1)
    return np.fft.irfft(spectrum * rise * fall, len(signal))


def noise(rng, seconds, low, high):
    out = band(rng.standard_normal(int(seconds * RATE)), low, high)
    return out / (np.abs(out).max() + 1e-9)


def decay(seconds, rate, attack=0.002):
    t = times(seconds)
    return np.exp(-t * rate) * np.clip(t / attack, 0, 1)


def thump(seconds, high, low, fall, rate, drive=2.0):
    """A sine that drops from high to low Hz, pushed into soft clipping so small speakers hear it."""
    t = times(seconds)
    freq = low + (high - low) * np.exp(-t * fall)
    body = np.sin(2 * np.pi * np.cumsum(freq) / RATE)
    return np.tanh(body * drive) / np.tanh(drive) * decay(seconds, rate, 0.003)


def ring(seconds, partials, rate):
    """Struck metal: partials that are not multiples of each other, the high ones dying first."""
    t = times(seconds)
    out = np.zeros_like(t)
    for i, freq in enumerate(partials):
        out += np.sin(2 * np.pi * freq * t + i) * np.exp(-t * rate * (1 + 0.35 * i)) / (1 + 0.3 * i)
    return out / np.abs(out).max()


def sweep(rng, seconds, start, end, peak=0.55):
    """A swing through the air: noise whose band slides from start to end Hz."""
    total = int(seconds * RATE)
    size, step = 1024, 256
    out = np.zeros(total + size)
    window = np.hanning(size)
    source = rng.standard_normal(total + size)
    for at in range(0, total, step):
        share = at / total
        centre = start * (end / start) ** share
        out[at:at + size] += band(source[at:at + size] * window, centre * 0.6, centre * 1.6)
    out = out[:total]
    share = np.linspace(0, 1, total)
    env = np.where(share < peak, (share / peak) ** 2, ((1 - share) / (1 - peak)) ** 1.5)
    out *= env
    return out / (np.abs(out).max() + 1e-9)


def mix(*layers):
    """Layers as (signal, gain, delay seconds)."""
    length = max(len(signal) + int(delay * RATE) for signal, _gain, delay in layers)
    out = np.zeros(length)
    for signal, gain, delay in layers:
        at = int(delay * RATE)
        out[at:at + len(signal)] += signal * gain
    return out


def save(name, signal, peak=0.85):
    fade = int(0.01 * RATE)
    signal = signal.copy()
    signal[-fade:] *= np.linspace(1, 0, fade)
    signal *= peak / (np.abs(signal).max() + 1e-9)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((signal * 32767).astype(np.int16).tobytes())


def debris(rng, seconds, count, low, high):
    """Rubble settling: one stretch of dull noise that swells unevenly and dies away. Separate
    small pieces sounded like toy bricks, so count no longer makes any."""
    t = times(seconds)
    rough = band(rng.standard_normal(len(t)), 1, 14)
    rough = 0.55 + 0.45 * rough / (np.abs(rough).max() + 1e-9)
    fade = np.clip(t / 0.05, 0, 1) * np.clip(1 - t / seconds, 0, 1) ** 1.5
    return noise(rng, seconds, low * 0.5, min(high, 2200))[:len(t)] * rough * fade


def impact(rng, pitch):
    return mix(
        (thump(0.7, 150 * pitch, 42 * pitch, 18, 6.5, 2.6), 1.0, 0.0),
        (noise(rng, 0.12, 900, 7000) * decay(0.12, 40), 0.55, 0.0),
        (noise(rng, 0.8, 60, 700) * decay(0.8, 6, 0.01), 0.5, 0.015),
        (debris(rng, 0.7, 14, 600, 4000), 0.3, 0.05),
    )


def swing(rng, seconds, start, end):
    return mix(
        (sweep(rng, seconds, start, end), 1.0, 0.0),
        (sweep(rng, seconds, start * 0.3, end * 0.3), 0.7, 0.02),
    )


def cry(pitch, seconds):
    with wave.open(CRY, "rb") as f:
        assert f.getsampwidth() == 2
        data = np.frombuffer(f.readframes(f.getnframes()), np.int16).astype(float) / 32768
        data = data.reshape(-1, f.getnchannels()).mean(axis=1)
        rate = f.getframerate()
    at = np.arange(0, len(data), rate * pitch / RATE)
    out = np.interp(at, np.arange(len(data)), data)
    start = int(np.argmax(np.abs(out) > 0.05 * np.abs(out).max()))
    out = out[start:start + int(seconds * RATE)]
    fade = int(0.2 * RATE)
    out[-fade:] *= np.linspace(1, 0, fade)
    return out / np.abs(out).max()


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(7)
    for i, pitch in enumerate([1.0, 0.9, 1.1]):
        save("impact_%d" % (i + 1), impact(rng, pitch), 0.95)
    save("swing_slash", swing(rng, 0.42, 350, 2400), 0.75)
    save("swing_stab", swing(rng, 0.3, 700, 3200), 0.7)
    save("swing_down", swing(rng, 0.34, 2200, 260), 0.7)
    clang = [311, 742, 1187, 1733, 2620, 3940]
    save("block", mix(
        (ring(0.6, clang, 9), 0.8, 0.0),
        (thump(0.2, 190, 80, 40, 22), 0.7, 0.0),
        (noise(rng, 0.05, 2000, 9000) * decay(0.05, 90), 0.7, 0.0)), 0.8)
    save("bash", mix(
        (thump(0.5, 170, 50, 22, 9, 3.0), 1.0, 0.0),
        (ring(0.5, [f * 0.62 for f in clang], 11), 0.55, 0.0),
        (noise(rng, 0.1, 500, 5000) * decay(0.1, 45), 0.6, 0.0)), 0.95)
    save("shield_break", mix(
        (ring(0.9, [f * 0.8 for f in clang], 6), 0.7, 0.0),
        (ring(0.7, [f * 1.37 for f in clang], 9), 0.4, 0.05),
        (noise(rng, 0.25, 800, 9000) * decay(0.25, 18), 0.9, 0.0),
        (thump(0.6, 140, 40, 16, 7), 0.8, 0.0),
        (debris(rng, 1.1, 30, 900, 6000), 0.55, 0.08)), 0.95)
    save("axe_throw", mix(
        (swing(rng, 0.65, 300, 1500), 0.8, 0.0),
        (ring(0.7, [f * 0.7 for f in clang], 8), 0.7, 0.68),
        (thump(0.4, 120, 45, 20, 11), 0.8, 0.68),
        (debris(rng, 0.5, 8, 700, 4000), 0.3, 0.72)), 0.85)
    save("charge", mix(
        (cry(0.62, 1.3), 0.9, 0.0),
        (noise(rng, 1.3, 40, 180) * np.sin(np.linspace(0, np.pi, int(1.3 * RATE))), 0.6, 0.0)), 0.9)
    save("armor_break", mix(
        (impact(rng, 0.8), 1.0, 0.0),
        (ring(0.8, [f * 0.55 for f in clang], 6), 0.5, 0.02),
        (debris(rng, 1.2, 34, 500, 5000), 0.6, 0.06)), 0.95)
    save("death", mix(
        (cry(0.5, 2.2), 0.8, 0.0),
        (impact(rng, 0.7), 0.9, 0.55),
        (debris(rng, 1.4, 36, 300, 3000), 0.55, 0.6)), 0.9)
    total = sum(os.path.getsize(os.path.join(OUT, n)) for n in os.listdir(OUT) if n.endswith(".wav"))
    print(len([n for n in os.listdir(OUT) if n.endswith(".wav")]), "files", total // 1024, "KiB")


if __name__ == "__main__":
    main()
