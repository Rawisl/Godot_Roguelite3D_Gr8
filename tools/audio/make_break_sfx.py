"""Builds the cave bosses' armour break sounds into audio/sfx/boss_break/.

Every layer is a recording or effect already in the project (see audio/CREDITS.md), slowed, sped up,
reversed, filtered and stacked. Each boss has its own two sounds and they share no base, so that no
two breaks sound alike: break_charge_<boss> is the crack and the gathering after it, cut at the
burst by audio/skill_sfx.gd; break_<boss> is the burst (web playback runs no bus effects, so all of
it is baked in).

Run from the project root: python tools/audio/make_break_sfx.py
Needs numpy and ffmpeg on PATH.
"""

import subprocess
from pathlib import Path

import numpy as np

RATE = 44100
ROOT = Path(__file__).resolve().parents[2]
SFX = ROOT / "audio" / "sfx"
OUT = SFX / "boss_break"
BURST_LENGTH = 2.8
# How far under its plain loudness a sound's weighted loudness may come.
HEARD_UNDER = 9.0


def load(name, seconds=None):
    """A recording as mono floats at RATE, its leading silence dropped, peak 1."""
    data = subprocess.run(["ffmpeg", "-v", "error", "-i", str(SFX / name), "-ac", "1", "-ar", str(RATE),
                           "-f", "f32le", "-"], capture_output=True, check=True).stdout
    out = np.frombuffer(data, np.float32).astype(float)
    out = out[int(np.argmax(np.abs(out) > 0.03 * np.abs(out).max())):]
    if seconds is not None:
        out = out[:int(seconds * RATE)]
    return out / (np.abs(out).max() + 1e-9)


def speed(signal, factor):
    """Played factor times as fast: lower and longer below 1."""
    at = np.arange(0, len(signal) - 1, factor)
    return np.interp(at, np.arange(len(signal)), signal)


def stretch(signal, seconds):
    """Fitted to seconds with its pitch kept."""
    factor = len(signal) / RATE / seconds
    data = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                           "-af", f"atempo={factor:.5f}", "-f", "f32le", "-"],
                          input=signal.astype(np.float32).tobytes(), capture_output=True, check=True).stdout
    return np.frombuffer(data, np.float32).astype(float)


def band(signal, low, high, soft=0.3):
    """Keeps low..high Hz, with soft edges."""
    spectrum = np.fft.rfft(signal)
    freq = np.fft.rfftfreq(len(signal), 1.0 / RATE)
    rise = np.clip((freq - low * (1 - soft)) / max(1.0, low * soft * 2), 0, 1)
    fall = np.clip((high * (1 + soft) - freq) / max(1.0, high * soft * 2), 0, 1)
    out = np.fft.irfft(spectrum * rise * fall, len(signal))
    return out / (np.abs(out).max() + 1e-9)


def fade(signal, rise=0.004, fall=0.15):
    out = signal.copy()
    a, b = min(int(rise * RATE), len(out)), min(int(fall * RATE), len(out))
    out[:a] *= np.linspace(0, 1, a)
    out[len(out) - b:] *= np.linspace(1, 0, b) ** 1.5
    return out


def mix(*layers):
    """Layers as (signal, gain, delay seconds)."""
    length = max(len(signal) + int(delay * RATE) for signal, _gain, delay in layers)
    out = np.zeros(length)
    for signal, gain, delay in layers:
        at = int(delay * RATE)
        out[at:at + len(signal)] += fade(signal) * gain
    return out


def soften(signal):
    """The master tone: full below 1.2 kHz, then falling gently, so nothing bites where the ear is
    keenest (2 to 5 kHz)."""
    spectrum = np.fft.rfft(signal)
    freq = np.fft.rfftfreq(len(signal), 1.0 / RATE)
    gain = np.interp(np.log10(freq + 1.0), np.log10([1, 1200, 2200, 3500, 7000, 22050]),
                     [0.0, 0.0, -2.0, -5.0, -9.0, -20.0])
    return np.fft.irfft(spectrum * 10 ** (gain / 20), len(signal))


def limit(signal, ceiling):
    """Turns the loud moments down and lets the gain come back slowly; unlike clipping, it adds no
    edge of its own to the sound."""
    need = np.minimum(1.0, ceiling / (np.abs(signal) + 1e-9))
    # Down ahead of a peak by a moment, back up over a tenth of a second.
    ahead = int(0.004 * RATE)
    held = np.array([need[i:i + ahead].min() for i in range(len(need))])
    back = np.exp(-1.0 / (0.1 * RATE))
    gain = np.empty_like(held)
    now = 1.0
    for i, want in enumerate(held):
        now = min(want, 1.0 - (1.0 - now) * back)
        gain[i] = now
    return signal * gain


def loudest(signal):
    """The RMS of the loudest 0.4 s, in dB."""
    size = int(0.4 * RATE)
    power = np.concatenate([[0.0], np.cumsum(signal ** 2)])
    return 10 * np.log10((power[size:] - power[:-size]).max() / size + 1e-12)


def as_heard(signal):
    """Weighted as the ear is (the A curve), for comparing how loud two sounds seem."""
    spectrum = np.fft.rfft(signal)
    f2 = np.fft.rfftfreq(len(signal), 1.0 / RATE) ** 2
    curve = (12194.0 ** 2 * f2 ** 2) / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2))
                                         * (f2 + 12194.0 ** 2))
    return np.fft.irfft(spectrum * curve * 10 ** (2.0 / 20), len(signal))


def save(name, signal, level):
    """level is the loudest 0.4 s in dB. A sound with little bass is held lower still, so that no
    boss's seems louder than another's."""
    signal = soften(signal)
    # How far the weighted loudness sits above its share of level, taken off.
    level -= max(0.0, loudest(as_heard(signal)) - loudest(signal) + HEARD_UNDER)
    signal *= 10 ** ((level - loudest(signal)) / 20)
    # Sparse, peaky ones lose level to the limiter, so they are brought up again.
    for _ in range(3):
        held = limit(signal, 0.7)
        signal = signal * 10 ** (max(0.0, level - loudest(held)) / 20)
    signal = fade(limit(signal, 0.7), 0.002, 0.25)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", str(OUT / f"{name}.ogg")],
                   input=signal.astype(np.float32).tobytes(), check=True)
    print(f"{name}: {len(signal) / RATE:.2f} s, loudest {loudest(signal):.1f} dB rms, peak {np.abs(signal).max():.2f}")


def scatter(sources, count, start, end, speeds, gains, low, high, seed):
    """count hits of sources strewn from start to end seconds, loud first and quieter after."""
    rng = np.random.default_rng(seed)
    out = []
    for i in range(count):
        u = i / max(1, count - 1)
        at = start + (end - start) * min(1.0, max(0.0, u + rng.uniform(-0.5, 0.5) / count))
        hit = band(speed(sources[i % len(sources)], rng.uniform(*speeds)), low, high)
        out.append((hit, (gains[0] + (gains[1] - gains[0]) * u) * rng.uniform(0.7, 1.0), at))
    return out


def rising(layers, length, floor=0.35):
    """A gathering: the layers over length seconds, swelling."""
    out = mix(*layers)[:int(length * RATE)]
    out *= np.linspace(floor, 1.0, len(out)) ** 1.3
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    thunder = load("skills/gravity_well_burst.ogg")
    hum = load("skills/gravity_well_hum.ogg")
    riser = load("skills/vortex_pull.ogg")
    rocks = [load(f"skills/ground_pound_{i}.ogg") for i in (1, 2, 3)]
    blade = load("skills/sword.ogg")
    greatblade = load("skills/sword_long.ogg")
    whoosh = load("skills/whirlwind.ogg")
    fire = load("skills/firebomb.ogg", 1.8)
    boom = load("fortress_heavy_hit.wav")
    glass = load("reward_cards.wav")
    moan = load("necromancer/phantom.wav")
    summon = load("necromancer/summon.wav")
    death = load("necromancer/death.wav")
    vortex = load("necromancer/vortex.wav")
    cry = load("565954__algoto__monster-cry.wav")
    length = 2.6

    def charge(name, *layers):
        save(f"break_charge_{name}", rising(layers, length), -13.0)

    def burst(name, *layers):
        out = mix(*layers)[:int(BURST_LENGTH * RATE)]
        save(f"break_{name}", fade(out, 0.002, 0.8), -12.0)

    # Bang Thach, stone and nothing else: the ground grinds; then a rockslide.
    grind = []
    at, step = 0.1, 0.4
    for i in range(10):
        grind.append((band(speed(rocks[i % 3], 0.42), 30, 500), 0.25 + 0.06 * i, at))
        at += step
        step = max(0.14, step * 0.83)
    charge("golem", (band(rocks[0], 80, 4000), 1.1, 0.0), *grind)
    burst("golem", (band(speed(rocks[0], 0.55), 40, 3000), 1.0, 0.0), (boom, 0.3, 0.0),
          (band(speed(rocks[1], 0.9), 200, 2600), 0.8, 0.09), (band(speed(rocks[2], 0.25), 20, 250), 0.25, 0.15),
          *scatter(rocks, 16, 0.22, 1.7, (0.8, 1.6), (0.75, 0.25), 250, 2600, 1))

    # Tinh Thach, glass: a crystal chimes as each cluster sprouts, higher each time; then they all
    # shatter and the shards rain.
    sprouts = [(band(speed(glass, 0.55 + 0.11 * i), 300, 3500), 0.35 + 0.05 * i, 0.08 + 0.19 * i) for i in range(8)]
    charge("crystal", (band(speed(rocks[0], 1.7), 500, 4500), 0.8, 0.0),
           (band(stretch(speed(hum, 1.8), length), 150, 1200), 0.35, 0.0), *sprouts)
    burst("crystal", (band(speed(rocks[0], 1.3), 250, 2600), 0.6, 0.0),
          (band(glass, 400, 2600), 0.8, 0.0), (band(speed(glass, 0.6), 250, 3000), 0.7, 0.03),
          (band(speed(blade, 1.2), 500, 2200), 0.3, 0.0),
          *scatter([glass], 22, 0.06, 1.6, (0.8, 1.7), (0.4, 0.07), 500, 2500, 2))

    # Chu Vuc, the void: a humming pull; then everything falls in backwards before it blows.
    charge("abyss", (boom, 0.8, 0.0), (band(stretch(riser, length), 40, 2200), 0.7, 0.0),
           (band(stretch(speed(hum, 0.7), length), 25, 600), 0.8, 0.0),
           (band(speed(death, 0.6)[::-1], 80, 1400), 0.45, 0.5))
    swallow = band(thunder, 60, 2500)[:int(0.5 * RATE)][::-1][-int(0.14 * RATE):]
    swallow = swallow * np.linspace(0.0, 1.0, len(swallow)) ** 2
    burst("abyss", (swallow, 0.9, 0.0), (band(speed(thunder, 0.38), 20, 900), 1.0, 0.14), (boom, 0.9, 0.14),
          (band(speed(vortex, 0.6), 80, 2200), 0.6, 0.16), (band(speed(death, 0.5), 50, 1200), 0.55, 0.4),
          (band(speed(hum, 0.45), 20, 200), 0.5, 0.3))

    # Cai Nguc, iron: chains clank taut one after another and creak; then they snap, links ring
    # down and it roars free. A chain shaken is links striking: each the first instants of a sword's
    # ring, pitched its own way.
    link = blade[:int(0.12 * RATE)]
    chain = mix(*[(speed(link, 0.55 + 0.13 * (i * 5 % 7)), 0.9 - 0.05 * i, 0.045 * i + 0.012 * (i % 3))
                  for i in range(12)])
    chain /= np.abs(chain).max() + 1e-9
    catches = [(band(speed(chain, 0.8 + 0.08 * (i % 3)), 150, 3000)[:int(0.3 * RATE)], 0.5 + 0.05 * i,
                0.06 + 0.2 * i) for i in range(6)]
    charge("jailer", (band(speed(greatblade, 0.4), 100, 1800), 0.7, 0.0),
           (band(stretch(speed(chain, 0.45), length), 80, 1600), 0.6, 0.0), *catches)
    burst("jailer", (band(speed(chain, 0.7), 150, 3500), 1.0, 0.0), (band(speed(chain, 1.0), 200, 3500), 0.6, 0.07),
          (band(speed(chain, 0.55), 100, 2500), 0.6, 0.18), (band(speed(greatblade, 0.35), 100, 1800), 0.6, 0.0),
          (band(speed(cry, 0.55), 100, 1400), 0.55, 0.42),
          *scatter([blade[:int(0.12 * RATE)]], 14, 0.3, 1.5, (0.45, 0.8), (0.35, 0.08), 200, 3000, 3))

    # Khien Mo, the clap of two shields: the wall spinning faster and faster; then two great
    # clashes, as its arms strike, and the pieces cutting the air.
    spins = []
    at, step = 0.1, 0.44
    for i in range(13):
        spins.append((band(speed(whoosh, 0.8 + 0.06 * i), 100, 2200), 0.25 + 0.05 * i, at))
        at += step
        step = max(0.1, step * 0.85)
    charge("shield", (band(speed(greatblade, 0.55), 150, 2200), 0.8, 0.0), *spins)

    def clash(pitch, gain, at):
        return [(band(speed(greatblade, 0.5 * pitch), 150, 1900), 0.9 * gain, at),
                (band(speed(blade, 0.42 * pitch), 200, 1700), 0.6 * gain, at),
                (band(speed(rocks[0], 0.9), 80, 1800), 0.5 * gain, at), (boom, 0.2 * gain, at)]

    burst("shield", *clash(1.0, 0.75, 0.0), *clash(1.25, 1.0, 0.34),
          *scatter([whoosh], 8, 0.4, 1.1, (0.9, 1.5), (0.4, 0.15), 150, 1800, 4))

    # Chu Te, the rite: the souls moaning round a fire that grows; then the column of fire roaring up
    # and the souls crying out as they scatter.
    charge("priest", (band(speed(summon, 0.8), 80, 2000), 0.6, 0.0),
           (band(stretch(fire, length), 200, 2500), 0.5, 0.0), (band(speed(moan, 0.55), 100, 1600), 0.45, 0.4),
           (band(speed(moan, 0.72), 120, 1800), 0.55, 1.05), (band(speed(moan, 0.95), 150, 2000), 0.65, 1.65))
    burst("priest", (band(speed(fire, 0.55), 120, 900), 0.7, 0.0), (band(fire, 150, 3000), 0.8, 0.0),
          (band(speed(whoosh, 0.4), 80, 2000), 0.7, 0.0),
          (band(summon, 100, 2500), 0.6, 0.05), (band(speed(moan, 0.8), 150, 2000), 0.55, 0.32),
          (band(speed(moan, 1.2), 200, 2500), 0.4, 0.68), (band(speed(death, 1.15), 100, 1800), 0.35, 0.5))


if __name__ == "__main__":
    main()
