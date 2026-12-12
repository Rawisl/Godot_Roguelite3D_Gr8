"""Makes the skill sounds in audio/sfx/skills/ from the Freesound originals (all CC0).

Usage: python tools/audio/make_skill_sfx.py <folder with the downloaded originals>

Each original is found in the folder by a part of its file name. The silence at its start is
removed, then it is fitted to the skill's length: time-stretched with ffmpeg's atempo (the pitch
stays) when that takes at most MAX_STRETCH either way, else cut to the length with a fade out.
Rock Smash is split at its quiet gaps into GROUND_POUND_PIECES pieces (equal parts when it has
too few gaps) and the quietest piece is dropped. Everything is written as mono Ogg Vorbis, loudness-normalised. At run time
audio/skill_sfx.gd fits each clip again by pitch, for the level and tier cast, and varies it a little.
Needs ffmpeg and ffprobe on PATH.
"""

import array
import re
import subprocess
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "audio" / "sfx" / "skills"
MAX_STRETCH = 2.0
FADE = 0.08
LOOP_FADE = 0.02
GROUND_POUND_PIECES = 4
GROUND_POUND_LENGTH = 0.6

# out file, part of the original's name, seconds to fit, and how: "auto" (stretch when it takes at
# most MAX_STRETCH, else cut from the start), "stretch" (always: a riser must keep its peak at the
# end), "loudest" (cut the loudest stretch of that length: a fly-by is quiet at its ends) or "loop"
# (the loudest stretch with only LOOP_FADE at its ends, played looped)
SOUNDS = [
    ("whirlwind.ogg", "swosh", 0.45, "auto"),
    ("sword_wave.ogg", "swoosh", 0.45, "auto"),
    ("firebomb.ogg", "fire_crackle", 4.0, "auto"),
    ("sword.ogg", "sword sound", 0.5, "auto"),
    ("sword_long.ogg", "sword sound", 0.9, "auto"),
    ("vortex_pull.ogg", "fear riser", 3.5, "stretch"),
    ("gravity_well_hum.ogg", "flying saucer", 2.7, "loudest"),
    ("gravity_well_burst.ogg", "thunder", 1.8, "auto"),
    # Rise + chase + launch hold on the low tier, rise + chase on the high tier (until the strikes).
    ("blade_rain.ogg", "stingers", 7.2, "stretch"),
    ("blade_rain_high.ogg", "stingers", 9.2, "stretch"),
]
GROUND_POUND_SOURCE = "rock smash"
AUDIO_EXT = {".wav", ".flac", ".mp3", ".ogg", ".aiff", ".aif"}


def find(folder: Path, part: str) -> Path:
    for path in sorted(folder.rglob("*")):
        name = path.name.lower().replace("_", " ").replace("-", " ")
        if path.suffix.lower() in AUDIO_EXT and part.replace("_", " ") in name:
            return path
    sys.exit(f"No file with '{part}' in its name in {folder}")


def length(path: Path) -> float:
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                          "-of", "csv=p=0", str(path)], capture_output=True, text=True, check=True)
    return float(out.stdout.strip())


def atempo_chain(factor: float) -> str:
    parts = []
    while factor > 2.0:
        parts.append("atempo=2.0")
        factor /= 2.0
    while factor < 0.5:
        parts.append("atempo=0.5")
        factor /= 0.5
    parts.append(f"atempo={factor:.5f}")
    return ",".join(parts)


def encode(src: Path, dst: Path, filters: list[str], start: float = 0.0, span: float | None = None) -> None:
    cmd = ["ffmpeg", "-y", "-v", "error", "-ss", f"{start:.3f}"]
    if span is not None:
        cmd += ["-t", f"{span:.3f}"]
    cmd += ["-i", str(src), "-af", ",".join(filters), "-ac", "1", "-ar", "44100",
            "-c:a", "libvorbis", "-q:a", "5", str(dst)]
    subprocess.run(cmd, check=True)


TRIM_START = "silenceremove=start_periods=1:start_threshold=-45dB"
NORMALISE = "loudnorm=I=-16:TP=-1.5:LRA=11"


def trimmed_length(src: Path) -> float:
    tmp = OUT / "_trim.wav"
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(src), "-af", TRIM_START, str(tmp)], check=True)
    value = length(tmp)
    tmp.unlink()
    return value


def loudest_start(src: Path, span: float) -> float:
    """Second where the loudest span seconds of src begin, in 50 ms steps."""
    rate = 8000
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(src), "-ac", "1", "-ar", str(rate),
                          "-f", "s16le", "-"], capture_output=True, check=True).stdout
    samples = array.array("h", raw)
    step = rate // 20
    blocks = [sum(v * v for v in samples[i:i + step]) for i in range(0, len(samples), step)]
    width = max(1, round(span * 20))
    best, best_sum = 0, -1
    for i in range(max(1, len(blocks) - width + 1)):
        total = sum(blocks[i:i + width])
        if total > best_sum:
            best, best_sum = i, total
    return best / 20.0


# Extra filters for sounds that come out harsh: Firebomb's crackle is all sharp highs, so they are
# rolled off and the pops evened out before the loudness pass.
TAME = {
    "firebomb.ogg": ["lowpass=f=5500", "highshelf=f=3500:g=-4",
                     "acompressor=threshold=-20dB:ratio=3:attack=4:release=90"],
}


def tamed(name: str, filters: list[str]) -> list[str]:
    extra = TAME.get(name, [])
    if not extra:
        return filters
    i = filters.index(NORMALISE) if NORMALISE in filters else len(filters)
    return filters[:i] + extra + filters[i:]


def fit(src: Path, dst: Path, target: float, mode: str) -> None:
    if mode in ("loudest", "loop"):
        start = loudest_start(src, target)
        fade = LOOP_FADE if mode == "loop" else FADE
        encode(src, dst, tamed(dst.name, [f"afade=t=in:d={fade}", f"afade=t=out:st={target - fade:.3f}:d={fade}",
                                          NORMALISE]), start, target)
        print(f"{dst.name}: {length(dst):.2f}s from {start:.2f}s ({mode})")
        return
    have = trimmed_length(src)
    factor = have / target
    if mode == "stretch" or 1.0 / MAX_STRETCH <= factor <= MAX_STRETCH:
        filters = [TRIM_START, atempo_chain(factor), NORMALISE]
        how = f"stretched x{1 / factor:.2f}"
    else:
        filters = [TRIM_START, f"atrim=0:{target:.3f}", f"afade=t=out:st={max(target - FADE, 0):.3f}:d={FADE}",
                   NORMALISE]
        how = "cut"
    encode(src, dst, tamed(dst.name, filters))
    print(f"{dst.name}: {have:.2f}s -> {length(dst):.2f}s ({how})")


def split_points(src: Path, pieces: int) -> list[float]:
    """Starts of the loud parts after quiet gaps, or equal parts when there are too few."""
    out = subprocess.run(["ffmpeg", "-v", "info", "-i", str(src), "-af", "silencedetect=n=-35dB:d=0.08",
                          "-f", "null", "-"], capture_output=True, text=True)
    starts = [0.0] + [float(v) for v in re.findall(r"silence_end: ([\d.]+)", out.stderr)]
    total = length(src)
    starts = [s for s in starts if s < total - 0.15]
    if len(starts) >= pieces:
        return starts[:pieces]
    return [total * i / pieces for i in range(pieces)]


def mean_volume(path: Path) -> float:
    out = subprocess.run(["ffmpeg", "-v", "info", "-i", str(path), "-af", "volumedetect", "-f", "null", "-"],
                         capture_output=True, text=True)
    return float(re.search(r"mean_volume: (-?[\d.]+) dB", out.stderr).group(1))


def ground_pound(folder: Path) -> None:
    """Cuts GROUND_POUND_PIECES pieces, then drops the quietest (measured before normalising)."""
    src = find(folder, GROUND_POUND_SOURCE)
    for old in OUT.glob("ground_pound_*.ogg"):
        old.unlink()
    pieces = []
    for i, start in enumerate(split_points(src, GROUND_POUND_PIECES)):
        raw = OUT / f"_raw_{i}.wav"
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", f"{start:.3f}", "-t", f"{GROUND_POUND_LENGTH:.3f}",
                        "-i", str(src), "-af", TRIM_START, str(raw)], check=True)
        pieces.append((mean_volume(raw), start))
        raw.unlink()
    quietest = min(pieces)
    print(f"ground_pound: dropped the piece from {quietest[1]:.2f}s ({quietest[0]:.1f} dB)")
    kept = [start for volume, start in pieces if (volume, start) != quietest]
    for i, start in enumerate(kept):
        dst = OUT / f"ground_pound_{i + 1}.ogg"
        encode(src, dst, [TRIM_START, f"afade=t=out:st={GROUND_POUND_LENGTH - FADE:.3f}:d={FADE}", NORMALISE],
               start, GROUND_POUND_LENGTH + 0.5)
        # The trimmed start can leave it longer than wanted: cut again to the length.
        tmp = dst.with_suffix(".tmp.ogg")
        dst.rename(tmp)
        encode(tmp, dst, [f"atrim=0:{GROUND_POUND_LENGTH:.3f}"])
        tmp.unlink()
        print(f"{dst.name}: from {start:.2f}s, {length(dst):.2f}s")


# The great sword's landing in Blade Rain: the loudest LAND_PICK seconds of Rock Smash, LAND_PITCH
# times as high (deeper and slower), with a booming tail, LAND_LENGTH long in all. The pick is short so
# it holds one hit and none of the debris after it; the tail is made of many close echoes (under 50 ms
# apart), which blend into one boom, where a few far apart are heard as extra hits.
LAND_PICK = 0.35
LAND_PITCH = 0.7
LAND_LENGTH = 2.2
LAND_ECHO_MS = [19, 31, 47, 61, 79, 97, 113, 137, 163, 191, 223, 257]


def great_sword_land(folder: Path) -> None:
    src = find(folder, GROUND_POUND_SOURCE)
    start = loudest_start(src, LAND_PICK)
    dst = OUT / "blade_rain_land.ogg"
    filters = [
        f"asetrate=44100*{LAND_PITCH}", "aresample=44100",
        "apad=pad_dur=2",
        "aecho=0.8:0.9:" + "|".join(str(d) for d in LAND_ECHO_MS) + ":"
        + "|".join(f"{0.5 * 0.8 ** i:.3f}" for i in range(len(LAND_ECHO_MS))),
        "lowpass=f=6000",
        f"atrim=0:{LAND_LENGTH}",
        f"afade=t=out:st={LAND_LENGTH - 0.8:.3f}:d=0.8",
        "loudnorm=I=-12:TP=-1:LRA=11",
    ]
    encode(src, dst, filters, start, LAND_PICK)
    print(f"{dst.name}: from {start:.2f}s, {length(dst):.2f}s")


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    folder = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    for name, part, target, mode in SOUNDS:
        fit(find(folder, part), OUT / name, target, mode)
    ground_pound(folder)
    great_sword_land(folder)


if __name__ == "__main__":
    main()
