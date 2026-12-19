"""Synthesis core of the sfx workbench (tools/audio/sfx_workbench.py).

A sound is a function that builds a mono float signal from its parameters and a seeded random
generator, plus a table of those parameters (default, range, label) the workbench shows as sliders.
render() runs a sound and then the shared finishing stage every sound has: extra hiss, filters,
pitch (a resample, so a higher pitch is also shorter, like pitch_scale in the game), fade and
loudness. The same parameters and seed always give the same samples.
Needs numpy, scipy; exporting to .ogg needs ffmpeg on the PATH.

To add a sound: write fn(p, rng) returning a mono array, add an entry to SOUNDS with its
PARAMS table. Nothing else needs to change; the workbench lists it by itself.
"""
import os
import subprocess
import tempfile

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

SR = 44100


def P(default, lo, hi, label):
    return {"default": default, "min": lo, "max": hi, "label": label}


## Parameters every sound has (the finishing stage).
COMMON = {
    "pitch": P(1.0, 0.5, 2.0, "Pitch (also changes length)"),
    "hiss": P(0.0, 0.0, 1.0, "Extra hiss (white noise)"),
    "lowcut": P(0.0, 0.0, 2000.0, "Low cut Hz (0 = off)"),
    "highcut": P(20000.0, 1000.0, 20000.0, "High cut Hz (20000 = off)"),
    "fade_out": P(0.2, 0.0, 1.0, "Fade out s"),
    "width": P(1.0, 0.0, 1.0, "Stereo width"),
    "gain": P(0.85, 0.1, 1.0, "Loudness (peak)"),
    "seed": P(20261218, 0, 99999999, "Random seed"),
}


def band(x, lo, hi):
    hi = min(hi, SR * 0.49)
    return sosfilt(butter(2, [max(lo, 5.0), hi], btype="band", fs=SR, output="sos"), x)


def lowpass(x, hz):
    return sosfilt(butter(2, min(hz, SR * 0.49), btype="low", fs=SR, output="sos"), x)


def highpass(x, hz):
    return sosfilt(butter(2, hz, btype="high", fs=SR, output="sos"), x)


def churn(rng, n, rate_hz, depth):
    """Slow random wobble of the loudness, between 1 - depth and 1."""
    m = lowpass(rng.standard_normal(n), rate_hz)
    m /= np.max(np.abs(m)) + 1e-9
    return 1.0 - depth * (0.5 + 0.5 * m)


def bubble(y, rng, at, dur, f0, sweep, level):
    """A small water bubble: a sine that rises in pitch and dies away quickly."""
    k = int(at * SR)
    m = int(dur * SR)
    if k < 0 or k + m >= len(y) or m <= 0:
        return
    tt = np.arange(m) / SR
    y[k:k + m] += np.sin(2 * np.pi * (f0 * tt + f0 * sweep * tt * tt)) * np.exp(-tt / (dur * 0.45)) * level


# ---------------------------------------------------------------------------------------------
# Torrent: a column of water coming down, landing with a thud and a splash.
FALL = {
    "length": P(1.5, 0.5, 3.0, "Length s"),
    "land": P(0.41, 0.05, 0.8, "Moment of landing s"),
    "roar_lo": P(160.0, 50.0, 1000.0, "Roar low edge Hz"),
    "roar_hi": P(3200.0, 1000.0, 12000.0, "Roar high edge Hz"),
    "bright": P(0.63, 0.0, 1.0, "Bright layer of the roar"),
    "churn_rate": P(14.0, 2.0, 40.0, "Churn speed Hz"),
    "churn_depth": P(0.04, 0.0, 1.0, "Churn depth"),
    "thud": P(1.04, 0.0, 3.0, "Landing thud level"),
    "thud_freq": P(31.5, 25.0, 120.0, "Thud pitch Hz"),
    "splash": P(0.41, 0.0, 2.0, "Splash burst level"),
    "bubbles": P(24.0, 0.0, 40.0, "Bubbles after landing"),
    "bubble_pitch": P(500.0, 200.0, 1500.0, "Bubble pitch Hz"),
    "tail": P(1.44, 0.1, 2.0, "Tail length s"),
}


def fall(p, rng):
    n = int(SR * p["length"])
    t = np.arange(n) / SR
    land = p["land"]
    roar = band(rng.standard_normal(n), p["roar_lo"], p["roar_hi"]) * 0.9
    roar += band(rng.standard_normal(n), p["roar_hi"] * 0.45, p["roar_hi"] * 2.6) * p["bright"]
    roar *= churn(rng, n, p["churn_rate"], p["churn_depth"])
    after = np.clip(t - land, 0, None)
    rise = np.clip(t / land, 0, 1) ** 1.6
    env = np.where(t < land, 0.15 + 0.6 * rise, 0.75 * np.exp(-after / p["tail"]) + 0.1 * np.exp(-after / (p["tail"] * 2)))
    y = roar * env
    thud = np.sin(2 * np.pi * (p["thud_freq"] + 60 * np.exp(-after / 0.06)) * after) * np.exp(-after / 0.16) * (t >= land)
    y += thud * p["thud"]
    y += band(rng.standard_normal(n), 2500, 11000) * np.exp(-after / 0.18) * (t >= land) * p["splash"]
    for _ in range(int(p["bubbles"])):
        at = land + 0.03 + rng.random() * 0.8
        bubble(y, rng, at, 0.03 + rng.random() * 0.04, p["bubble_pitch"] * (1 + 1.4 * rng.random()), 5.0,
               0.22 * np.exp(-(at - land) / 0.6))
    return y * np.clip(t / 0.01, 0, 1)


# Torrent pool hit: a few small bubbles.
DRIP = {
    "length": P(0.3, 0.1, 1.0, "Length s"),
    "bubbles": P(3.0, 1.0, 12.0, "Bubbles"),
    "spacing": P(0.07, 0.02, 0.2, "Spacing s"),
    "bubble_pitch": P(600.0, 200.0, 1800.0, "Bubble pitch Hz"),
    "sweep": P(6.0, 0.0, 15.0, "Pitch rise"),
    "ring": P(0.4, 0.1, 1.0, "Ring (how long a bubble sounds)"),
    "wet": P(0.12, 0.0, 1.0, "Wet hiss under the bubbles"),
}


def drip(p, rng):
    n = int(SR * p["length"])
    y = np.zeros(n)
    for i in range(int(p["bubbles"])):
        dur = (0.05 + rng.random() * 0.03) * (p["ring"] / 0.4)
        bubble(y, rng, i * p["spacing"], dur, p["bubble_pitch"] * (0.9 + 0.5 * rng.random()), p["sweep"], 1.0)
    y += band(rng.standard_normal(n), 2000, 8000) * np.exp(-np.arange(n) / SR / 0.05) * p["wet"]
    return y


SOUNDS = {
    # The values of the exported torrent_fall.ogg, found by fitting the sound to the file; "common"
    # changes the defaults of the finishing stage for this sound only.
    "torrent_fall": {"label": "Torrent: column lands", "synth": fall, "params": FALL,
                     "common": {"hiss": 0.02, "lowcut": 290.0, "highcut": 5700.0, "fade_out": 0.48, "gain": 0.8}},
    "torrent_drip": {"label": "Torrent: pool hit", "synth": drip, "params": DRIP},
}


def defaults(sound):
    spec = {**SOUNDS[sound]["params"], **COMMON}
    out = {k: v["default"] for k, v in spec.items()}
    out.update(SOUNDS[sound].get("common", {}))
    return out


def render(sound, overrides=None):
    """Stereo float array (n, 2) of sound with the default parameters changed by overrides."""
    p = defaults(sound)
    p.update({k: v for k, v in (overrides or {}).items() if k in p})
    rng = np.random.default_rng(int(p["seed"]))
    y = SOUNDS[sound]["synth"](p, rng)
    n = len(y)
    if p["hiss"] > 0:
        y = y + rng.standard_normal(n) * p["hiss"] * 0.3 * np.max(np.abs(y))
    if p["lowcut"] > 0:
        y = highpass(y, p["lowcut"])
    if p["highcut"] < 19999:
        y = lowpass(y, p["highcut"])
    if abs(p["pitch"] - 1.0) > 1e-3:
        x = np.arange(0, n - 1, p["pitch"])
        y = np.interp(x, np.arange(n), y)
        n = len(y)
    fade = int(min(p["fade_out"] * SR, n))
    if fade > 0:
        y[n - fade:] *= np.linspace(1, 0, fade)
    left = y
    right = np.roll(y, 37) * p["width"] + y * (1 - p["width"])
    out = np.stack([left, right], 1)
    return out / (np.max(np.abs(out)) + 1e-9) * p["gain"]


def to_wav_bytes(y):
    import io
    buf = io.BytesIO()
    wavfile.write(buf, SR, (np.clip(y, -1, 1) * 32767).astype(np.int16))
    return buf.getvalue()


def export_ogg(y, path, quality=4):
    """Writes y as Ogg Vorbis at path (needs ffmpeg on the PATH). Returns the size in bytes."""
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="sfx_export_") as tmp:
        wav = os.path.join(tmp, "x.wav")
        wavfile.write(wav, SR, (np.clip(y, -1, 1) * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis",
                        "-q:a", str(quality), path], check=True)
    return os.path.getsize(path)
