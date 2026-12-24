"""Builds the sounds of the Shadow Dragon into audio/sfx/shadow_dragon/.

Its voice is a thing that stalks: breath, hiss and dry claws, air that is drawn in rather than blown out, glass and metal
that bend, echoes that come back too late. No fire and little of the low weight of the other dragons. Everything is
synthesised here but the howls, which start from the CC0 Monster Cry already in the project (audio/CREDITS.md), stretched
and laid over its own echo. Echoes are baked in: the browser runs no bus effects.

Run from the project root: python tools/audio/make_shadow_dragon_sfx.py
"""
import os
import wave

import numpy as np

from make_bulwark_sfx import CRY, RATE, ROOT, band, decay, mix, noise, sweep, thump, times

OUT = os.path.join(ROOT, "audio", "sfx", "shadow_dragon")


def norm(signal):
    return signal / (np.abs(signal).max() + 1e-9)


def swell(seconds, peak, power=2.0):
    """Up to peak (a share of the whole) and down again."""
    share = np.linspace(0, 1, int(seconds * RATE))
    return np.where(share < peak, (share / peak) ** power, ((1 - share) / (1 - peak + 1e-9)) ** power)


def tone(seconds, start, end, bend=1.0, wobble=0.0, rate=5.0):
    """A sine that slides from start to end Hz and may waver."""
    t = times(seconds)
    share = (t / seconds) ** bend
    freq = start * (end / start) ** share * (1 + wobble * np.sin(2 * np.pi * rate * t))
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE)


def glass(rng, seconds, low, high, count, rate):
    """Partials that belong to no one note, each dying at its own pace: glass, thin metal."""
    t = times(seconds)
    out = np.zeros_like(t)
    for _ in range(count):
        freq = low * (high / low) ** rng.random()
        out += np.sin(2 * np.pi * freq * t + rng.random() * 6.28) * np.exp(-t * rate * rng.uniform(0.6, 1.8))
    return norm(out)


def room(rng, signal, seconds=1.0, wet=0.4, low=250, high=3500, late=0.02):
    """An echo out of filtered noise that dies away, a little after the sound itself."""
    tail = noise(rng, seconds, low, high) * decay(seconds, 5.0 / seconds, 0.004)
    size = len(signal) + len(tail)
    echo = np.fft.irfft(np.fft.rfft(signal, size) * np.fft.rfft(tail, size), size)
    return mix((signal, 1.0, 0.0), (norm(echo), wet, late))


def crackle(rng, seconds, count, low, high, bend=1.0):
    """Small splinters breaking, thicker toward the start with bend above 1."""
    out = np.zeros(int((seconds + 0.2) * RATE))
    for _ in range(count):
        long = rng.uniform(0.02, 0.09)
        bit = glass(rng, long, low, high, 4, 45) * decay(long, 40, 0.001) * rng.uniform(0.2, 1.0)
        at = int(seconds * rng.random() ** bend * RATE)
        out[at:at + len(bit)] += bit
    return norm(out)


def cry(pitch, take=None):
    """The CC0 cry at another pitch: below 1 lower and longer."""
    with wave.open(CRY, "rb") as f:
        data = np.frombuffer(f.readframes(f.getnframes()), dtype=np.int16).astype(float)
        if f.getnchannels() == 2:
            data = data.reshape(-1, 2).mean(axis=1)
        rate = f.getframerate()
    count = int(len(data) / pitch * RATE / rate)
    out = norm(np.interp(np.linspace(0, len(data) - 1, count), np.arange(len(data)), data))
    loud = np.nonzero(np.abs(out) > 0.02)[0]
    out = out[loud[0]:]
    return out[:int(take * RATE)] if take else out


def breath(rng, seconds, low, high, peak):
    air = noise(rng, seconds, low, high) * swell(seconds, peak, 1.4)
    throat = np.tanh(3 * band(rng.standard_normal(len(air)), 28, 90) / 0.12) * swell(seconds, peak, 1.8)
    return norm(air) * 0.8 + norm(band(throat, 60, 420)) * 0.35


def howl(rng, seconds, start, top, end):
    """A long voice: a slide up and a fall, rough, with a second a little off beside it."""
    t = times(seconds)
    share = t / seconds
    line = np.interp(share, [0, 0.18, 0.6, 1.0], [start, top, top * 0.94, end]) * (1 + 0.012 * np.sin(2 * np.pi * 5.6 * t))
    out = np.zeros_like(t)
    for off, gain in ((1.0, 1.0), (1.013, 0.7), (0.5, 0.55), (1.502, 0.25)):
        phase = 2 * np.pi * np.cumsum(line * off) / RATE
        out += gain * np.tanh(1.8 * np.sin(phase + 0.7 * np.sin(phase * 0.5)))
    rough = 0.75 + 0.25 * norm(band(rng.standard_normal(len(t)), 18, 60))
    return norm(band(out * rough, 90, 3800)) * swell(seconds, 0.22, 0.9)


def save(name, signal, peak=0.85, loops=False):
    signal = np.asarray(signal, dtype=float).copy()
    if loops:
        # Its end runs into its own beginning.
        over = int(0.35 * RATE)
        head, tail = signal[:over].copy(), signal[-over:].copy()
        rise = np.sqrt(np.linspace(0, 1, over))
        signal = signal[:-over]
        signal[:over] = head * rise + tail * rise[::-1]
    else:
        fade = int(0.012 * RATE)
        signal[:32] *= np.linspace(0, 1, 32)
        signal[-fade:] *= np.linspace(1, 0, fade)
    signal *= peak / (np.abs(signal).max() + 1e-9)
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((signal * 32767).astype(np.int16).tobytes())
    print("%-14s %.2f s" % (name, len(signal) / RATE))


def body(rng):
    inhale, exhale = breath(rng, 1.0, 700, 3600, 0.7), breath(rng, 1.5, 300, 2200, 0.25)
    whole = mix((inhale, 0.6, 0.0), (exhale, 1.0, 1.15))
    save("idle_breath", whole, 0.6)
    # A copy breathes through a wall, with a room round it that is not there.
    dull = band(whole, 120, 700)
    save("false_breath", mix((room(rng, norm(dull), 1.4, 0.9, 150, 900, 0.09), 1.0, 0.0), (np.zeros(int(3.6 * RATE)), 0, 0)), 0.5, True)
    for i, pitch in enumerate((1.0, 1.12, 0.92)):
        claws = mix(*[(glass(rng, 0.05, 1400 * pitch, 5200 * pitch, 5, 60), 0.35, 0.012 * k + rng.uniform(0, 0.006)) for k in range(4)])
        save("footstep_%d" % (i + 1), mix((thump(0.16, 130 * pitch, 70, 40, 26, 1.4), 0.6, 0.0), (claws, 0.6, 0.0), (noise(rng, 0.14, 900, 4200) * decay(0.14, 34), 0.35, 0.008)), 0.55)
    skin = noise(rng, 0.5, 200, 1700) * swell(0.5, 0.3, 1.2) * (0.7 + 0.3 * np.sin(2 * np.pi * 23 * times(0.5)))
    creak = tone(0.4, 320, 720, 0.7, 0.05, 31) * swell(0.4, 0.6) * 0.2
    save("wing_open", mix((norm(skin), 1.0, 0.0), (creak, 1.0, 0.03), (sweep(rng, 0.45, 220, 900, 0.4), 0.8, 0.02), (thump(0.25, 120, 60, 24, 15, 1.5), 0.5, 0.2)))
    save("wing_close", mix((norm(skin[::-1]), 0.8, 0.0), (sweep(rng, 0.35, 800, 240, 0.3), 0.7, 0.0)), 0.55)


def voice(rng):
    high = howl(rng, 1.15, 210, 520, 260)
    save("roar_short", room(rng, mix((high, 0.7, 0.0), (cry(0.95, 1.1) * swell(1.1, 0.15, 0.8), 0.8, 0.0), (sweep(rng, 0.9, 2600, 900, 0.2), 0.3, 0.0)), 1.1, 0.45), 0.9)
    long = howl(rng, 2.6, 130, 430, 150)
    low = cry(0.55, 2.4)
    late = howl(rng, 2.2, 150, 330, 120)
    save("roar_eclipse", room(rng, mix((long, 0.9, 0.0), (low * swell(len(low) / RATE, 0.2, 0.7), 0.8, 0.0), (late, 0.35, 0.42), (late, 0.2, 0.83), (thump(1.6, 80, 34, 5, 2.4, 1.8), 0.7, 0.05)), 1.9, 0.6), 0.92)


def shadow(rng):
    drawn = noise(rng, 1.3, 500, 5200) * np.linspace(0, 1, int(1.3 * RATE)) ** 2.4
    hum = tone(1.3, 62, 118, 1.6, 0.02, 9) * np.linspace(0, 1, int(1.3 * RATE)) ** 1.5
    hiss = tone(1.3, 900, 2700, 1.8, 0.03, 13) * np.linspace(0, 1, int(1.3 * RATE)) ** 3
    save("charge", mix((drawn, 0.7, 0.0), (np.tanh(hum * 2), 0.6, 0.0), (hiss, 0.12, 0.0)), 0.7)
    save("dissolve", room(rng, mix((crackle(rng, 0.8, 60, 1600, 6500, 1.0), 0.7, 0.0), (sweep(rng, 0.9, 1800, 240, 0.55), 0.7, 0.0), (tone(0.9, 420, 90, 0.8, 0.04, 17) * swell(0.9, 0.3), 0.25, 0.0)), 0.8, 0.35))
    sunk = room(rng, mix((sweep(rng, 0.55, 900, 160, 0.3), 1.0, 0.0), (thump(0.5, 160, 44, 9, 7, 1.6), 0.8, 0.05)), 0.7, 0.4)
    save("dive", mix((sunk[:int(0.8 * RATE)][::-1] * np.linspace(0.2, 1, int(0.8 * RATE)), 0.8, 0.0), (thump(0.5, 120, 38, 10, 6, 1.6), 0.8, 0.6)))
    roll = norm(band(rng.standard_normal(int(1.0 * RATE)), 30, 130)) * (0.7 + 0.3 * np.sin(2 * np.pi * 11 * times(1.0))) * swell(1.0, 0.45, 1.0)
    save("underground", mix((np.tanh(roll * 2.5), 0.9, 0.0), (noise(rng, 1.0, 300, 1400) * swell(1.0, 0.5, 1.5), 0.25, 0.0), (crackle(rng, 0.8, 16, 500, 2200), 0.25, 0.05)), 0.75)
    save("emerge", room(rng, mix((thump(0.8, 170, 40, 14, 5, 2.2), 1.0, 0.0), (crackle(rng, 0.35, 40, 500, 3600, 1.8), 0.6, 0.0), (noise(rng, 0.5, 500, 6000) * decay(0.5, 13), 0.55, 0.0), (sweep(rng, 0.6, 260, 2400, 0.35), 0.5, 0.0)), 0.9, 0.35), 0.9)
    save("dash", mix((sweep(rng, 0.5, 260, 1500, 0.3), 1.0, 0.0), (thump(0.6, 190, 46, 10, 7, 1.8), 0.8, 0.03), (tone(0.6, 1500, 240, 0.6, 0.02, 19) * swell(0.6, 0.15), 0.18, 0.02), (sweep(rng, 0.7, 1500, 300, 0.25), 0.45, 0.16)))


def void(rng):
    snap = noise(rng, 0.1, 1500, 9000) * decay(0.1, 50)
    save("slash", mix((sweep(rng, 0.26, 700, 4800, 0.6), 1.0, 0.0), (sweep(rng, 0.24, 900, 5600, 0.6), 0.7, 0.045), (sweep(rng, 0.24, 600, 4200, 0.6), 0.7, 0.09), (snap, 0.4, 0.17)))
    bent = glass(rng, 0.8, 700, 4200, 14, 6) * (0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(np.linspace(30, 7, int(0.8 * RATE))) / RATE))
    save("rift", room(rng, mix((bent, 0.8, 0.0), (crackle(rng, 0.4, 22, 1800, 7000), 0.5, 0.0), (tone(0.8, 240, 110, 1.0, 0.06, 7) * swell(0.8, 0.2), 0.35, 0.0)), 0.9, 0.4), 0.7)
    save("rift_burst", room(rng, mix((thump(0.7, 210, 42, 16, 6, 2.6), 1.0, 0.0), (snap, 0.7, 0.0), (glass(rng, 0.6, 900, 6000, 16, 9), 0.5, 0.0), (crackle(rng, 0.45, 30, 1500, 7000, 1.6), 0.5, 0.02)), 0.8, 0.35), 0.92)
    save("tie", mix((tone(0.42, 180, 760, 1.4, 0.03, 27) * swell(0.42, 0.85), 0.5, 0.0), (glass(rng, 0.42, 900, 2600, 6, 3) * swell(0.42, 0.8), 0.5, 0.0)), 0.6)
    save("snap", room(rng, mix((sweep(rng, 0.14, 3200, 500, 0.7), 0.8, 0.0), (snap, 0.8, 0.1), (thump(0.3, 240, 70, 26, 16, 1.6), 0.8, 0.1)), 0.6, 0.45), 0.85)


def held(rng):
    save("hand", mix((sweep(rng, 0.24, 240, 1700, 0.55), 0.8, 0.0), (crackle(rng, 0.16, 14, 500, 2600), 0.5, 0.0), (thump(0.28, 150, 60, 22, 14, 1.6), 0.7, 0.02)), 0.75)
    grind = np.tanh(3 * norm(band(rng.standard_normal(int(0.5 * RATE)), 60, 260))) * swell(0.5, 0.15, 1.2)
    save("grab", mix((thump(0.55, 150, 38, 16, 7, 2.4), 1.0, 0.0), (grind, 0.45, 0.02), (glass(rng, 0.5, 260, 900, 6, 7), 0.3, 0.01)))
    lock = glass(rng, 0.9, 240, 1500, 9, 5)
    save("bind", room(rng, mix((lock, 0.8, 0.08), (noise(rng, 0.07, 1200, 6000) * decay(0.07, 60), 0.5, 0.08), (thump(0.5, 120, 48, 14, 8, 1.8), 0.7, 0.08), (sweep(rng, 0.2, 500, 2000, 0.8), 0.4, 0.0)), 0.9, 0.4), 0.85)
    jaw = noise(rng, 0.05, 900, 5000) * decay(0.05, 80)
    save("bite", mix((sweep(rng, 0.2, 400, 2600, 0.7), 0.9, 0.0), (jaw, 1.0, 0.13), (thump(0.3, 180, 60, 24, 14, 2.0), 0.8, 0.13), (crackle(rng, 0.4, 26, 500, 2600, 1.3), 0.45, 0.16)))
    # Pours for as long as the breath does: its end runs into its beginning.
    t = times(3.4)
    pour = noise(rng, 3.4, 160, 1500) * (0.85 + 0.15 * norm(band(rng.standard_normal(len(t)), 1, 4)))
    whisper = noise(rng, 3.4, 1800, 5200) * (0.5 + 0.5 * norm(band(rng.standard_normal(len(t)), 3, 9)))
    save("mist_loop", mix((pour, 1.0, 0.0), (whisper, 0.3, 0.0), (np.tanh(2 * tone(3.4, 62, 62, 1.0, 0.03, 6)), 0.35, 0.0)), 0.8, True)


def eclipse(rng):
    shut = mix(*[(glass(rng, 0.7, 180 * 1.25 ** k, 900 * 1.25 ** k, 5, 7), 0.4, 0.1 * k) for k in range(5)])
    shimmer = glass(rng, 2.2, 3200, 8200, 18, 1.6) * swell(2.2, 0.12, 1.0)
    save("eclipse_start", room(rng, mix((shut, 0.6, 0.0), (thump(2.0, 95, 28, 4, 2.0, 2.2), 1.0, 0.55), (shimmer, 0.16, 0.55), (sweep(rng, 0.55, 2400, 200, 0.9), 0.5, 0.0)), 1.8, 0.45), 0.92)
    t = times(4.35)
    deep = tone(4.35, 41, 41, 1.0, 0.01, 0.46) + 0.6 * tone(4.35, 55, 55, 1.0, 0.012, 0.69)
    far = band(rng.standard_normal(len(t)), 220, 620) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.25 * t)) ** 2
    save("eclipse_loop", mix((np.tanh(deep), 0.7, 0.0), (norm(far), 0.16, 0.0)), 0.5, True)
    open_ = sweep(rng, 1.0, 260, 3000, 0.6)
    save("eclipse_end", room(rng, mix((open_, 0.8, 0.0), (glass(rng, 1.4, 700, 3600, 10, 3) * swell(1.4, 0.3, 1.0), 0.45, 0.25), (crackle(rng, 0.7, 24, 1800, 6000), 0.3, 0.2)), 1.2, 0.4), 0.7)


def death(rng):
    # The howl breaks: it starts as high as any and falls through itself, its echoes a little too late each time.
    first, last = howl(rng, 1.0, 260, 640, 330), howl(rng, 2.0, 330, 300, 62)
    low = cry(0.62, 2.2)
    save("death_cry", room(rng, mix((first, 0.8, 0.0), (last, 0.9, 0.75), (low * swell(len(low) / RATE, 0.25, 0.8), 0.8, 0.35), (last, 0.3, 1.2), (last, 0.16, 1.62)), 1.6, 0.55), 0.95)
    save("death_fall", mix((thump(1.1, 120, 32, 11, 3.6, 2.4), 1.0, 0.0), (thump(0.5, 160, 55, 18, 9, 1.8), 0.6, 0.17), (noise(rng, 0.9, 180, 1500) * decay(0.9, 5, 0.01), 0.5, 0.0), (crackle(rng, 0.5, 26, 700, 3200, 1.4), 0.3, 0.03)), 0.92)
    long = 2.0
    drawn = sweep(rng, long, 260, 3400, 0.85)
    save("death_unmake", room(rng, mix((crackle(rng, long * 0.92, 130, 1300, 6500, 0.8), 0.6, 0.0), (drawn, 0.7, 0.0), (noise(rng, long, 1700, 5000) * (0.5 + 0.5 * norm(band(rng.standard_normal(int(long * RATE)), 3, 8))) * swell(long, 0.7, 1.2), 0.35, 0.0), (np.tanh(2 * tone(long, 50, 96, 1.4, 0.02, 8)) * swell(long, 0.8, 1.3), 0.45, 0.0)), 0.9, 0.3), 0.85)
    shut = sweep(rng, 0.4, 3600, 260, 0.9)
    save("death_end", room(rng, mix((shut, 0.8, 0.0), (thump(1.8, 130, 27, 7, 2.4, 2.4), 1.0, 0.38), (glass(rng, 1.4, 1200, 6500, 14, 3.4), 0.3, 0.38), (noise(rng, 0.1, 1500, 9000) * decay(0.1, 50), 0.5, 0.38)), 1.7, 0.5), 0.95)


if __name__ == "__main__":
    dice = np.random.default_rng(60)
    for part in (body, voice, shadow, void, held, eclipse, death):
        part(dice)
