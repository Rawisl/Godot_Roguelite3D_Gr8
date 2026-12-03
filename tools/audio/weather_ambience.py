"""Synthesizes the weather ambience loops and the distant thunder one-shot in audio/ambience/.

Run from the repo root: python tools/audio/weather_ambience.py [out_dir] [tmp_dir] [--only rain,fog]
Needs numpy, scipy and ffmpeg on the PATH. The random seed is fixed, so a run gives the same files.
After a run, open the project once so Godot reimports them; the loops keep loop=true in their
.import files.

Every layer is built on a circular buffer: noise is shaped in the frequency domain over the whole
loop, time-varying filters wrap their frames, every LFO fits a whole number of cycles in the loop
and one-off events wrap round the end, so each loop joins seamlessly.
"""
import os, subprocess, sys
import numpy as np
from scipy.io import wavfile

SR = 44100
import tempfile
ARGS = [a for a in sys.argv[1:] if not a.startswith("--only")]
ONLY = next((a.split("=", 1)[1].split(",") for a in sys.argv[1:] if a.startswith("--only=")), None)
OUT = ARGS[0] if len(ARGS) > 0 else os.path.join("audio", "ambience")
TMP = ARGS[1] if len(ARGS) > 1 else tempfile.mkdtemp(prefix="weather_ambience_")
## Level of the single drops over the rain's downpour. 0: a plain downpour, as chosen for the game.
## The drops are still generated so the random numbers, and so the other sounds, stay the same.
DROP_MIX = 0.0
rng = np.random.default_rng(20261203)


def shaped_noise(n, shape, stereo=True):
    """Periodic noise whose spectrum is shape(freq_hz) (an amplitude curve)."""
    ch = []
    for _ in range(2 if stereo else 1):
        spec = np.fft.rfft(rng.standard_normal(n))
        f = np.fft.rfftfreq(n, 1 / SR)
        spec *= shape(f)
        x = np.fft.irfft(spec, n)
        ch.append(x / (np.std(x) + 1e-12))
    return np.stack(ch, 1) if stereo else ch[0]


def band(lo, hi, tilt=0.0, soft=1.0):
    def s(f):
        f = np.maximum(f, 1.0)
        g = (1 / (1 + (lo / f) ** (4 * soft))) * (1 / (1 + (f / hi) ** (4 * soft)))
        return g * (f / 1000.0) ** tilt
    return s


def lfo(n, cycles, phase=0.0):
    """Periodic 0..1 wave with a whole number of cycles over the loop."""
    t = np.arange(n) / n
    return 0.5 + 0.5 * np.sin(2 * np.pi * cycles * t + phase)


def smooth_random(n, knots, lo=0.0, hi=1.0):
    """Periodic random curve: a few random values joined by a cosine-smoothed loop."""
    v = rng.uniform(lo, hi, knots)
    v = np.append(v, v[0])
    pos = np.arange(n) / n * knots
    i = pos.astype(int)
    frac = pos - i
    w = 0.5 - 0.5 * np.cos(np.pi * frac)
    return v[i] * (1 - w) + v[i + 1] * w


def stft_filter(x, center_hz, width_hz, frame=2048, hop=512):
    """Time-varying band-pass on a circular mono buffer; center and width are per-sample arrays."""
    n = len(x)
    win = np.hanning(frame)
    out = np.zeros(n)
    norm = np.zeros(n)
    f = np.fft.rfftfreq(frame, 1 / SR)
    for start in range(0, n, hop):
        idx = (np.arange(frame) + start) % n
        seg = x[idx] * win
        c = center_hz[(start + frame // 2) % n]
        w = width_hz[(start + frame // 2) % n]
        g = np.exp(-0.5 * ((f - c) / w) ** 2)
        y = np.fft.irfft(np.fft.rfft(seg) * g, frame) * win
        np.add.at(out, idx, y)
        np.add.at(norm, idx, win * win)
    return out / np.maximum(norm, 1e-6)


def add_wrapped(buf, sig, at):
    n = len(buf)
    idx = (np.arange(len(sig)) + at) % n
    np.add.at(buf, idx, sig)


def reverb(x, seconds=2.5, mix=0.3):
    """Circular convolution with a decaying noise tail, per channel."""
    n = x.shape[0]
    tl = int(seconds * SR)
    t = np.arange(tl) / SR
    out = np.empty_like(x)
    for c in range(x.shape[1]):
        ir = rng.standard_normal(tl) * np.exp(-6.9 * t / seconds)
        ir /= np.sqrt(np.sum(ir ** 2))
        irp = np.zeros(n)
        irp[:tl] = ir
        wet = np.fft.irfft(np.fft.rfft(x[:, c]) * np.fft.rfft(irp), n)
        out[:, c] = x[:, c] * (1 - mix) + wet * mix
    return out


def finish(x, name, rms_db, loop=True):
    """Normalizes to a target RMS (dBFS), keeps peaks under -1 dB and writes an Ogg Vorbis."""
    if ONLY is not None and name.split("_loop")[0] not in ONLY and name not in ONLY:
        return
    x = x - x.mean(0)
    rms = np.sqrt(np.mean(x ** 2))
    x = x * (10 ** (rms_db / 20) / rms)
    peak = np.max(np.abs(x))
    if peak > 0.89:
        x = x * (0.89 / peak)
    wav = os.path.join(TMP, name + ".wav")
    wavfile.write(wav, SR, (x * 32767).astype(np.int16))
    ogg = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
    print("%-22s %5.1f s  rms %5.1f dB  peak %5.1f dB  %4d KB" % (
        name, len(x) / SR, 20 * np.log10(np.sqrt(np.mean(x ** 2))), 20 * np.log10(np.max(np.abs(x))),
        os.path.getsize(ogg) // 1024))


# ---------------------------------------------------------------- rain: steady downpour with drops
def rain():
    n = SR * 24
    bed = shaped_noise(n, band(350, 9000, tilt=-0.35))
    bed *= (0.85 + 0.15 * lfo(n, 3)[:, None])
    hiss = shaped_noise(n, band(4000, 14000, tilt=-0.2)) * 0.35
    rumble = shaped_noise(n, band(40, 220, tilt=-0.8)) * 0.35
    drops = np.zeros((n, 2))
    f = np.fft.rfftfreq(256, 1 / SR)
    for _ in range(int(24 * 260)):
        length = rng.integers(60, 260)
        t = np.arange(length) / SR
        click = rng.standard_normal(length) * np.exp(-t / rng.uniform(0.001, 0.004))
        amp = rng.uniform(0.05, 0.35) ** 2
        pan = rng.uniform(0, 1)
        at = rng.integers(0, n)
        add_wrapped(drops[:, 0], click * amp * np.sqrt(1 - pan), at)
        add_wrapped(drops[:, 1], click * amp * np.sqrt(pan), at)
    for _ in range(int(24 * 14)):
        length = int(0.03 * SR)
        t = np.arange(length) / SR
        ping = np.sin(2 * np.pi * rng.uniform(900, 2600) * t) * np.exp(-t / 0.006)
        amp = rng.uniform(0.15, 0.5)
        pan = rng.uniform(0, 1)
        at = rng.integers(0, n)
        add_wrapped(drops[:, 0], ping * amp * np.sqrt(1 - pan), at)
        add_wrapped(drops[:, 1], ping * amp * np.sqrt(pan), at)
    drops /= np.std(drops) + 1e-9
    x = bed + hiss + rumble + drops * DROP_MIX
    finish(x, "rain_loop", -20)


# ---------------------------------------------------------------- fog: low soft wind, near silence
def fog():
    n = SR * 30
    out = np.zeros((n, 2))
    for c in range(2):
        base = shaped_noise(n, band(60, 2500, tilt=-0.9), stereo=False)
        center = 180 + 260 * smooth_random(n, 6)
        width = 60 + 50 * smooth_random(n, 5)
        whistle = stft_filter(base, center, width)
        whistle /= np.std(whistle) + 1e-9
        air = shaped_noise(n, band(80, 900, tilt=-1.0), stereo=False)
        swell = 0.45 + 0.55 * smooth_random(n, 5, 0.2, 1.0)
        out[:, c] = (whistle * 0.6 + air * 0.5) * swell
    finish(out, "fog_loop", -27)


# ---------------------------------------------------------------- sandstorm: howling gusts and grit
def sandstorm():
    n = SR * 24
    gust = 0.35 + 0.65 * smooth_random(n, 12, 0.0, 1.0) ** 1.5
    out = np.zeros((n, 2))
    for c in range(2):
        base = shaped_noise(n, band(120, 5000, tilt=-0.6), stereo=False)
        body = shaped_noise(n, band(90, 1800, tilt=-0.7), stereo=False)
        howl = np.zeros(n)
        for k, (lo, hi) in enumerate([(320, 620), (520, 900), (750, 1300)]):
            center = lo + (hi - lo) * (0.6 * gust + 0.4 * smooth_random(n, 9))
            h = stft_filter(base, center, np.full(n, 35.0 + 10 * k))
            howl += h / (np.std(h) + 1e-9) * (0.7 / (k + 1))
        grit = shaped_noise(n, band(2500, 12000, tilt=0.1), stereo=False)
        grains = (rng.random(n) < 0.02) * rng.standard_normal(n) * 6.0
        grains = np.convolve(np.concatenate([grains[-64:], grains]), np.exp(-np.arange(64) / 6.0), "valid")[:n]
        sand = (grit * 0.5 + grains * 0.4) * (gust ** 2)
        out[:, c] = (body * 0.7 + howl * 0.55) * gust + sand * 0.6
    finish(out, "sandstorm_loop", -18)


# ---------------------------------------------------------------- blood moon: dark drone, slow bell
def bell(length_s, fundamental):
    t = np.arange(int(length_s * SR)) / SR
    partials = [(0.5, 1.0, 8.0), (1.0, 0.8, 6.0), (1.19, 0.55, 4.0), (1.5, 0.45, 3.5),
                (2.0, 0.5, 3.0), (2.52, 0.3, 2.2), (2.66, 0.25, 2.0), (3.01, 0.2, 1.6), (4.07, 0.12, 1.0)]
    x = np.zeros_like(t)
    for ratio, amp, decay in partials:
        f = fundamental * ratio
        beat = 1 + 0.08 * np.sin(2 * np.pi * rng.uniform(0.3, 1.2) * t)
        x += amp * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / decay) * beat
    strike = rng.standard_normal(len(t)) * np.exp(-t / 0.012) * 0.3
    # The low partials still ring at the end: fade the last 4 s out instead of cutting them off.
    tail = np.clip((length_s - t) / 4.0, 0.0, 1.0)
    return (x + strike) * np.minimum(t / 0.004, 1.0) * (0.5 - 0.5 * np.cos(np.pi * tail))


def blood_moon():
    n = SR * 32
    t = np.arange(n) / n
    drone = np.zeros((n, 2))
    for c, detune in enumerate((0.0, 0.25)):
        for f, a in ((55.0, 1.0), (82.5, 0.5), (110.0, 0.25)):
            cycles = round((f + detune) * 32)
            drone[:, c] += a * np.sin(2 * np.pi * cycles * t)
    drone *= (0.75 + 0.25 * lfo(n, 4))[:, None]
    wind = shaped_noise(n, band(70, 700, tilt=-1.0)) * 0.25 * (0.5 + 0.5 * smooth_random(n, 4))[:, None]
    tolls = np.zeros((n, 2))
    for at, f, pan in ((int(2 * SR), 130.0, 0.4), (int(18 * SR), 123.5, 0.6)):
        b = bell(15.0, f)
        add_wrapped(tolls[:, 0], b * np.sqrt(1 - pan), at)
        add_wrapped(tolls[:, 1], b * np.sqrt(pan), at)
    tolls /= np.max(np.abs(tolls)) + 1e-9
    x = drone / np.std(drone) * 0.5 + wind + tolls * 2.2
    x = reverb(x, 3.5, 0.35)
    finish(x, "blood_moon_loop", -22)


# ---------------------------------------------------------------- distant thunder one-shot
def thunder():
    n = int(SR * 7)
    t = np.arange(n) / SR
    low = shaped_noise(n, band(25, 260, tilt=-1.2))
    env = np.zeros(n)
    for start, peak, decay in ((0.05, 1.0, 1.6), (0.9, 0.7, 1.2), (1.8, 0.55, 1.5), (3.1, 0.35, 1.8)):
        s = np.clip(t - start, 0, None)
        env += peak * (1 - np.exp(-s / 0.15)) * np.exp(-s / decay) * (t >= start)
    crack = shaped_noise(n, band(700, 3500, tilt=-0.5)) * (np.exp(-t / 0.08) * (t < 0.6))[:, None] * 0.25
    x = low * env[:, None] + crack
    x *= np.minimum(1.0, (n - np.arange(n)) / (0.5 * SR))[:, None]
    finish(x, "thunder_distant", -20, loop=False)


os.makedirs(OUT, exist_ok=True)
os.makedirs(TMP, exist_ok=True)
# Every sound is always generated, in this order, so each one keeps its random numbers; --only
# picks which ones are written.
for make in (rain, fog, sandstorm, blood_moon, thunder):
    make()
