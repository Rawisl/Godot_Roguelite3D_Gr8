"""Builds the campaign bosses' armour break sounds into audio/sfx/boss_break/.

As make_break_sfx.py does for the cave's (whose tools these use): every layer is a recording or
effect already in the project (see audio/CREDITS.md), and no two bosses share a base.
break_charge_<boss> is what is heard up to the burst, cut there by audio/skill_sfx.gd; break_<boss>
is the burst and after it.

Each sound sits on the moment of the picture it belongs to: the times are written in seconds of the
boss's break clip (the recipes in entities/enemy/cutscene/) and turned into seconds of the shot by
timeline(), which runs the clip the way boss_break_cutscene.gd does. Change a shot or a recipe, and
run this again.

Run from the project root: python tools/audio/make_campaign_break_sfx.py
Needs numpy and ffmpeg on PATH.
"""

import numpy as np

from make_break_sfx import BURST_LENGTH, OUT, band, fade, load, mix, save, speed, stretch

RATE = 44100
# Per boss, from its recipe and its shot: the burst (clip seconds), then build, crawl, snap, after and
# hitstop.
SHOTS = {
    "gatebreaker": (1.55, 0.85, 0.35, 1.6, 0.7, 0.2),
    "white_bone": (1.55, 0.8, 0.45, 1.3, 0.7, 0.14),
    "iron_wall": (1.6, 0.8, 0.3, 1.5, 0.7, 0.24),
    "stinger": (1.5, 0.8, 0.35, 1.4, 0.65, 0.16),
    "butcher": (1.72, 0.85, 0.45, 1.5, 0.75, 0.14),
    "night_blade": (1.7, 0.75, 0.7, 0.8, 0.6, 0.12),
}
# The director's CRAWL and SNAP.
CRAWL, SNAP = 0.52, 0.14
# Seconds a thrown axe is in the air (BulwarkGear.THROW_TIME).
THROW_TIME = 0.7


def timeline(boss, shots=SHOTS, until=2.5):
    """(clip second -> shot second, the shot second of the burst)."""
    burst_clip, build, crawl, snap, after, hitstop = shots[boss]
    clip, real, pace, burst_at = 0.0, 0.0, build, None
    table = [(0.0, 0.0)]
    while clip < until and real < 9.0:
        real += 1.0 / 60
        clip += pace / 60
        if burst_at is None and clip >= burst_clip:
            burst_at = real
        if burst_at is not None:
            pace = 0.0 if real - burst_at < hitstop else after
        elif burst_clip - clip <= SNAP:
            pace = snap
        else:
            k = min(1.0, max(0.0, (burst_clip - clip - (CRAWL - 0.15)) / 0.15))
            pace = crawl + (build - crawl) * k * k * (3 - 2 * k)
        table.append((clip, real))
    return (lambda at: next((r for c, r in table if c >= at), table[-1][1])), burst_at


def hit(name, pace=1.0, low=30, high=4000):
    """A recording, played at pace and kept to low..high Hz."""
    return band(speed(load(name), pace), low, high)


def room(signal, seconds, wet, seed):
    """The sound in a space: its echoes dying over seconds, darker than it is."""
    size = int(seconds * RATE)
    echoes = np.random.default_rng(seed).standard_normal(size) * np.exp(-6.9 * np.arange(size) / size)
    echoes[:int(0.012 * RATE)] = 0.0
    echoes = band(echoes, 140, 3200)
    echoes /= np.sqrt((echoes ** 2).sum())
    full = len(signal) + size
    tail = np.fft.irfft(np.fft.rfft(signal, full) * np.fft.rfft(echoes, full), full)
    return np.pad(signal, (0, size)) + tail * wet


def master(signal):
    """Nothing under what a speaker plays, nothing sharp at the top."""
    spectrum = np.fft.rfft(signal)
    freq = np.fft.rfftfreq(len(signal), 1.0 / RATE)
    gain = np.clip((freq - 25) / 25, 0, 1) * np.clip((8000 - freq) / 3500, 0, 1)
    return np.fft.irfft(spectrum * gain, len(signal))


def charge(boss, seconds, wet, *layers):
    length = int(seconds * RATE)
    out = room(mix(*layers), 0.5, wet, 2)
    out = np.pad(out, (0, max(0, length - len(out))))[:length]
    save(f"break_charge_{boss}", master(out), -13.0)


def burst(boss, tail, wet, *layers):
    out = room(mix(*layers), tail, wet, 3)[:int(BURST_LENGTH * RATE)]
    save(f"break_{boss}", master(fade(out, 0.002, 0.7)), -12.0)


def gatebreaker():
    at, gone = timeline("gatebreaker")
    boom = load("fortress_heavy_hit.wav")
    pounds = [f"skills/ground_pound_{i}.ogg" for i in (1, 2, 3)]
    # The maul goes up, he grunts under it and the ground mutters.
    charge("gatebreaker", gone + 0.1, 0.18,
           (hit("bulwark/charge.wav", 0.62, 80, 1400), 0.8, 0.05),
           (fade(band(stretch(speed(load("skills/gravity_well_hum.ogg"), 0.6), gone), 30, 300), gone * 0.8, 0.05),
            0.6, 0.0),
           *[(hit(pounds[i % 3], 0.45 + 0.04 * i, 50, 700), 0.2 + 0.07 * i, at(0.6) + (gone - at(0.6)) * i / 6.0)
             for i in range(6)])
    burst("gatebreaker", 0.8, 0.25,
          (boom, 0.9, 0.0), (hit(pounds[0], 0.5, 30, 2000), 1.0, 0.0),
          (hit("table_collapse.wav", 0.75, 80, 2000), 0.7, 0.05),
          (hit("defeat/wall_crumble.wav", 0.9, 90, 2200), 0.45, 0.1),
          (hit("bulwark/charge.wav", 0.75, 100, 1800), 0.6, at(2.25) - gone))


def iron_wall():
    at, gone = timeline("iron_wall")
    boom = load("fortress_heavy_hit.wav")
    # The gate takes the strain: iron groaning, then splitting, crack after crack.
    charge("iron_wall", gone + 0.1, 0.22,
           (hit("bulwark/block.wav", 0.4, 90, 1500), 0.6, 0.05), (hit("bulwark/charge.wav", 0.55, 70, 900), 0.55, 0.2),
           *[(hit("skills/mirror_crack.ogg", 0.5 + 0.09 * i, 250, 2600), 0.3 + 0.09 * i,
              at(0.5) + (gone - at(0.5)) * (i / 6.0) ** 0.8) for i in range(6)])
    burst("iron_wall", 0.9, 0.28,
          (hit("bulwark/shield_break.wav", 1.0, 60, 4500), 0.9, 0.0),
          (hit("bulwark/shield_break.wav", 0.6, 60, 1600), 0.7, 0.02),
          (boom, 0.6, 0.0), (hit("skills/sword.ogg", 0.38, 220, 2200), 0.6, 0.0),
          (hit("combat/sword_hit_armor_1.wav", 0.7, 150, 3000), 0.4, 0.5),
          (hit("combat/sword_hit_armor_2.wav", 0.6, 150, 3000), 0.3, 0.68),
          (hit("combat/sword_hit_armor_3.wav", 0.5, 150, 2600), 0.2, 0.93))


def white_bone():
    at, gone = timeline("white_bone")
    boom = load("fortress_heavy_hit.wav")

    def bone(i, pace, gain, when):
        return (hit(f"combat/sword_hit_bone_{i % 3 + 1}.wav", pace, 150, 3600), gain, when)

    down = at(0.62)
    # The second the bones start home: the effect's BACK share of the way to the burst.
    home = at(0.72 * 1.55)
    fall = [(0.0, 0.8, 1.0), (0.05, 1.05, 0.7), (0.1, 0.65, 0.85), (0.18, 0.9, 0.5), (0.27, 0.75, 0.4),
            (0.4, 1.1, 0.25)]
    rattles = [(0.22, 1.2, 0.3), (0.41, 0.95, 0.4), (0.66, 1.35, 0.35), (0.79, 1.1, 0.45)]
    clicks = [(0.55, 0.8, 0.35), (0.7, 0.92, 0.45), (0.82, 1.04, 0.55), (0.91, 1.2, 0.65), (0.98, 1.36, 0.8)]
    drawn = load("skills/vortex_pull.ogg")[::-1][-int((gone - home) * RATE):]
    charge("white_bone", gone + 0.1, 0.16,
           # Two cracks as it gives, and the heap coming down.
           bone(0, 0.45, 1.0, 0.0), bone(1, 0.55, 0.8, at(0.3)),
           (hit("table_collapse.wav", 1.1, 90, 2600), 0.75, down - 0.04), (boom, 0.45, down),
           *[bone(i, pace, gain, down + t) for i, (t, pace, gain) in enumerate(fall)],
           # Lying there.
           *[bone(i, pace, gain, down + t) for i, (t, pace, gain) in enumerate(rattles) if down + t < home],
           # Called back: something drawing in, and each piece clacking home, closer together.
           (fade(band(drawn, 120, 1600), (gone - home) * 0.9, 0.04), 0.75, home),
           *[bone(i, pace, gain, home + (gone - home) * u) for i, (u, pace, gain) in enumerate(clicks)])
    burst("white_bone", 0.9, 0.24,
          (hit("centipede/roar.wav", 0.72, 90, 2600), 1.0, 0.06), (boom, 0.7, 0.0),
          (hit("table_collapse.wav", 1.35, 150, 3000), 0.8, 0.0), bone(2, 0.5, 0.8, 0.0),
          *[bone(i, pace, gain, when) for i, (when, pace, gain) in
            enumerate([(0.55, 0.9, 0.4), (0.68, 1.15, 0.3), (0.9, 0.8, 0.28), (1.2, 1.0, 0.18)])])


def stinger():
    at, gone = timeline("stinger")
    punch = load("impactPunch_heavy_001.wav")
    drip = "skills/torrent_drip.ogg"
    strike = at(0.84 * 1.5)
    braced = at(0.42)
    spray_from, spray_to = at(1.82) - gone, at(2.3) - gone
    jet = stretch(load("centipede/spit.wav"), spray_to - spray_from + 0.15)
    wash = load("53413__bernzsed__spray.mp3")[RATE:RATE + len(jet)]
    charge("stinger", gone + 0.1, 0.14,
           # Its two blades dug into the earth.
           (hit("bulwark/impact_2.wav", 0.95, 60, 2000), 0.9, braced - 0.04),
           (hit("bulwark/impact_1.wav", 0.85, 60, 2000), 0.8, braced + 0.07),
           # The tail hauled back: a low draw of air, venom dripping off it.
           (fade(band(speed(load("skills/sword_wave.ogg"), 0.32)[::-1], 150, 1500), 0.7, 0.05), 0.55, braced + 0.15),
           (hit(drip, 0.75, 200, 2400), 0.45, braced + 0.3), (hit(drip, 0.95, 200, 2400), 0.4, braced + 0.62),
           (hit(drip, 0.65, 200, 2400), 0.5, braced + 0.9),
           # And it comes down.
           (hit("skills/whirlwind.ogg", 1.2, 150, 2600), 0.9, strike))
    burst("stinger", 0.6, 0.18,
          (punch, 0.9, 0.0), (hit("centipede/splash.wav", 0.55, 60, 2400), 1.0, 0.0),
          (load("fortress_heavy_hit.wav"), 0.45, 0.0), (hit("centipede/splash.wav", 0.9, 120, 3000), 0.55, 0.16),
          # Reared, and spraying.
          (hit("565954__algoto__monster-cry.wav", 1.25, 200, 2800), 0.55, spray_from - 0.05),
          (fade(band(jet, 200, 3200), 0.05, 0.25), 0.85, spray_from),
          (fade(band(wash, 500, 3600), 0.08, 0.3), 0.3, spray_from),
          (fade(band(load("centipede/sizzle_loop.wav"), 250, 2600), 0.2, 0.6), 0.3, spray_to - 0.1))


def butcher():
    at, gone = timeline("butcher")
    boom = load("fortress_heavy_hit.wav")
    throw = at(0.74)
    lands = throw + THROW_TIME
    creak = "combat/sword_hit_armor_2.wav"
    charge("butcher", gone + 0.1, 0.2,
           # He heaves it back.
           (hit("bulwark/charge.wav", 0.82, 80, 1600), 0.7, 0.05),
           # Lets go; it goes round in the air, and bites into the earth.
           (hit("skills/whirlwind.ogg", 0.8, 100, 2400), 1.0, throw - 0.08),
           (hit("bulwark/swing_down.wav", 0.75, 100, 2000), 0.55, throw + 0.2),
           (hit("bulwark/swing_slash.wav", 0.68, 100, 2000), 0.45, throw + 0.44),
           (hit("bulwark/impact_1.wav", 0.7, 50, 2400), 1.0, lands), (boom, 0.55, lands),
           (hit("combat/sword_hit_armor_1.wav", 0.5, 150, 3000), 0.6, lands + 0.01),
           # Both fists on the straps, and the iron giving a little at each heave.
           (hit("combat/commander_hit_1.wav", 0.7, 60, 1800), 0.6, at(1.34)),
           *[(hit(creak, 0.28 + 0.06 * i, 120, 2000), 0.35 + 0.13 * i, at(1.4) + (gone - at(1.4)) * i / 3.2)
             for i in range(3)],
           (hit("bulwark/charge.wav", 0.56, 60, 1100), 0.75, at(1.38)))
    burst("butcher", 0.8, 0.24,
          (hit("bulwark/armor_break.wav", 0.85, 60, 4000), 1.0, 0.0), (boom, 0.7, 0.0),
          (hit("bulwark/shield_break.wav", 0.6, 100, 2200), 0.45, 0.02),
          (hit("565954__algoto__monster-cry.wav", 0.6, 80, 1800), 0.85, at(1.9) - gone),
          (hit("combat/sword_hit_armor_3.wav", 0.65, 150, 2800), 0.35, 0.62),
          (hit("combat/sword_hit_armor_1.wav", 0.55, 150, 2600), 0.22, 0.84),
          # His weight dropping into the stance.
          (hit("bulwark/impact_3.wav", 0.6, 40, 1200), 0.7, at(2.3) - gone))


def night_blade():
    at, gone = timeline("night_blade")
    boom = load("fortress_heavy_hit.wav")
    beat = "skills/moon_beat.ogg"
    whoosh = "skills/whirlwind.ogg"
    slashes = [load(f"centipede/slash_heavy_{i}.wav") for i in (1, 2)]
    # It goes round: half a turn every so often from where it opens its blades.
    spin = [at(t) for t in (1.3, 1.46, 1.62)]
    charge("night_blade", gone + 0.1, 0.3,
           # Night closing.
           (fade(band(stretch(speed(load("skills/gravity_well_hum.ogg"), 0.7), gone), 35, 600), gone * 0.6, 0.05),
            0.7, 0.0),
           # A blade drawn back along the floor, and a heart.
           (hit("skills/sword_long.ogg", 0.42, 300, 2200), 0.5, at(0.2)),
           (hit(beat, 0.8, 35, 500), 0.7, at(0.62)), (hit(beat, 0.8, 35, 500), 0.85, at(0.9)),
           (hit(beat, 0.85, 35, 500), 1.0, at(1.12)),
           *[(hit(whoosh, 0.75 + 0.12 * i, 120, 2400), 0.55 + 0.2 * i, t) for i, t in enumerate(spin)])
    second = 0.18
    burst("night_blade", 1.2, 0.3,
          (slashes[0], 1.0, 0.0), (hit("skills/sword_long.ogg", 0.7, 300, 3200), 0.55, 0.0), (boom, 0.55, 0.0),
          (slashes[1], 1.0, second), (hit("skills/sword_long.ogg", 0.9, 300, 3400), 0.45, second),
          (hit("skills/eclipse_burst.ogg", 0.65, 40, 1500), 0.6, second + 0.04),
          (hit(whoosh, 0.9, 120, 2200), 0.5, at(1.84) - gone), (hit(whoosh, 0.75, 120, 2000), 0.35, at(1.98) - gone),
          # Stopped dead: one clean ring of steel.
          (hit("skills/sword.ogg", 0.55, 350, 3600), 0.8, at(2.08) - gone),
          (hit("bulwark/impact_3.wav", 0.7, 40, 900), 0.45, at(2.08) - gone))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for build in (gatebreaker, white_bone, iron_wall, stinger, butcher, night_blade):
        build()


if __name__ == "__main__":
    main()
