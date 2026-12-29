"""Builds the Inferno bosses' armour break sounds into audio/sfx/boss_break/.

As make_campaign_break_sfx.py does (whose tools these use): every layer is a recording or effect
already in the project (see audio/CREDITS.md). break_charge_<boss> is what is heard up to the burst,
cut there by audio/skill_sfx.gd; break_<boss> is the burst and after it.

Each sound sits on the moment of the picture it belongs to: the times are written in seconds of the
boss's break clip (tools/art/boss_breaks.py) and turned into seconds of the shot by timeline(), which
runs the clip the way boss_break_cutscene.gd does. Change a shot (levels/inferno/bosses/breaks/) or a
clip, and run this again. The dragon's two changes of phase are scenes that keep their own time
(levels/inferno/bosses/breaks/dragon_*.gd), so their times here are seconds of the scene itself.

Run from the project root: python tools/audio/make_inferno_break_sfx.py
Needs numpy and ffmpeg on PATH.
"""
import numpy as np

from make_break_sfx import OUT, band, fade, load, mix, save, speed, stretch
from make_campaign_break_sfx import RATE, burst, charge, hit, master, room, timeline

# Per boss, from its effect's BURST and SHOT: the burst (clip seconds), then build, crawl, snap,
# after and hitstop.
SHOTS = {
    "vac_lua": (2.1, 0.95, 0.45, 1.5, 0.75, 0.14),
    "hoa_son": (2.3, 0.95, 0.45, 1.4, 0.7, 0.2),
    "thiet_quyen": (2.25, 0.95, 0.4, 1.6, 0.75, 0.16),
    "xich_kiem": (2.2, 0.9, 0.45, 1.4, 0.75, 0.14),
    "tan_ky": (2.5, 0.95, 0.45, 1.6, 0.75, 0.2),
}
CRY = "565954__algoto__monster-cry.wav"


def clock(boss):
    at, gone = timeline(boss, SHOTS, 4.6)
    return at, gone, lambda clip: at(clip) - gone


def hum(seconds, pace, high, gain):
    """A low drone that swells over seconds."""
    drone = fade(band(stretch(speed(load("skills/gravity_well_hum.ogg"), pace), seconds), 30, high), seconds * 0.8, 0.06)
    return (drone, gain, 0.0)


def vac_lua():
    at, gone, after = clock("vac_lua")
    # Its hands clap onto the door; the belly draws in air three times; the iron starts to chatter.
    breaths = [(hit("inferno/spore_inhale.wav", 0.62 - 0.05 * i, 60, 1500), 0.55 + 0.15 * i, at(t) - 0.2)
               for i, t in enumerate((0.8, 1.25, 1.92))]
    squeezes = [(hit("inferno/golem_wrench.wav", 0.8 - 0.08 * i, 90, 2000), 0.45 + 0.1 * i, at(t))
                for i, t in enumerate((1.0, 1.45))]
    rattle = [(hit(f"inferno/clank_{i % 3 + 1}.wav", 0.75 + 0.03 * i, 250, 3200), 0.14 + 0.045 * i,
               at(1.45) + (gone - at(1.45)) * (i / 9.0) ** 0.75) for i in range(9)]
    charge("vac_lua", gone + 0.1, 0.16,
           hum(gone, 0.55, 500, 0.45),
           (hit("bulwark/impact_2.wav", 0.8, 70, 1800), 0.8, 0.0),
           (hit("inferno/clank_1.wav", 0.6, 150, 3000), 0.7, at(0.55)),
           *breaths, *squeezes, *rattle)
    burst("vac_lua", 0.6, 0.2,
          (load("fortress_heavy_hit.wav"), 0.7, 0.0),
          (hit("inferno/blast_1.wav", 0.7, 40, 4000), 1.0, 0.0),
          (hit("inferno/flame_throw.wav", 0.8, 100, 4200), 0.75, 0.02),
          (hit("inferno/clank_3.wav", 0.5, 150, 3000), 0.55, 0.05),
          (hit("table_collapse.wav", 1.2, 120, 2800), 0.4, 0.1),
          (hit("inferno/burn_1.wav", 0.8, 200, 3600), 0.35, 0.3),
          # The door swinging to, and the foot brought back.
          (hit("inferno/clank_2.wav", 0.7, 200, 2800), 0.28, after(2.62)),
          (hit("inferno/clank_1.wav", 0.85, 200, 2600), 0.18, after(3.15)),
          (hit("inferno/step_heavy_2.wav", 0.8, 40, 1500), 0.55, after(3.5)))


def hoa_son():
    at, gone, after = clock("hoa_son")
    grumbles = [(hit(f"skills/ground_pound_{i % 3 + 1}.ogg", 0.36 + 0.03 * i, 35, 600), 0.16 + 0.07 * i,
                 at(1.25) + (gone - at(1.25)) * (i / 7.0) ** 0.8) for i in range(7)]
    charge("hoa_son", gone + 0.1, 0.22,
           hum(gone, 0.42, 320, 0.7),
           (hit("bulwark/impact_3.wav", 0.6, 40, 1500), 0.6, 0.0),
           (hit("inferno/step_heavy_1.wav", 0.7, 35, 1200), 0.6, at(0.68)),
           (hit("inferno/step_heavy_3.wav", 0.7, 35, 1200), 0.65, at(0.85)),
           # Both fists into the ground.
           (hit("inferno/slam_1.wav", 0.7, 35, 2200), 1.0, at(1.05)),
           (hit("inferno/fissure.wav", 0.6, 60, 2000), 0.55, at(1.08)),
           (hit("inferno/gather.wav", 0.5, 80, 2000), 0.6, max(0.0, gone - 1.3)),
           *grumbles)
    burst("hoa_son", 1.2, 0.3,
          (load("fortress_heavy_hit.wav"), 1.0, 0.0),
          (hit("inferno/blast_2.wav", 0.48, 30, 3000), 1.0, 0.0),
          (hit("black_dragon/meteor_hit.wav", 0.7, 35, 2600), 0.6, 0.04),
          (hit("inferno/flame_throw.wav", 0.55, 80, 2600), 0.55, 0.05),
          # The rock it threw up, coming down.
          (hit("inferno/golem_land_1.wav", 0.75, 50, 2200), 0.5, 0.75),
          (hit("inferno/golem_land_2.wav", 0.95, 80, 2400), 0.35, 1.0),
          (hit("defeat/wall_crumble.wav", 0.8, 100, 2000), 0.3, 0.7),
          (hit(CRY, 0.52, 60, 1600), 0.8, after(3.4)))


def thiet_quyen():
    at, gone, after = clock("thiet_quyen")

    def clang(when, gain, pace):
        return [(hit("bulwark/shield_break.wav", pace * 0.75, 90, 3200), gain * 0.55, when),
                (hit("combat/sword_hit_armor_1.wav", pace * 0.55, 150, 3600), gain, when),
                (hit("impactPunch_heavy_001.wav", pace * 0.8, 40, 2000), gain * 0.8, when)]

    charge("thiet_quyen", gone + 0.1, 0.2,
           (hit("bulwark/impact_2.wav", 0.8, 70, 1800), 0.7, 0.0),
           (hit("bulwark/charge.wav", 0.55, 60, 1200), 0.45, at(0.3)),
           *clang(at(0.98), 0.75, 1.0), *clang(at(1.45), 0.9, 0.9),
           (hit("inferno/gather.wav", 0.6, 80, 1800), 0.5, at(1.6)),
           (hit("inferno/golem_wrench.wav", 0.6, 80, 1800), 0.5, at(1.85)))
    burst("thiet_quyen", 0.9, 0.28,
          (load("fortress_heavy_hit.wav"), 0.8, 0.0),
          *clang(0.0, 1.0, 0.7),
          (hit("inferno/crack.wav", 0.6, 100, 3600), 0.8, 0.02),
          (hit("table_collapse.wav", 0.75, 80, 2200), 0.6, 0.12),
          (hit("inferno/golem_land_2.wav", 0.8, 60, 2000), 0.35, 0.7),
          # Down onto the two of them.
          (hit("inferno/slam_2.wav", 0.7, 35, 2200), 0.95, after(2.86)),
          (hit("bulwark/impact_3.wav", 0.6, 40, 1200), 0.5, after(2.86)),
          (hit(CRY, 0.62, 80, 1800), 0.75, after(3.3)))


def xich_kiem():
    at, gone, after = clock("xich_kiem")
    scrape_from, scrape_to = at(1.66), at(2.08)
    scrape = stretch(load("centipede/sizzle_loop.wav"), scrape_to - scrape_from + 0.1)
    ring = stretch(speed(load("skills/sword_long.ogg"), 0.5), scrape_to - scrape_from + 0.1)
    charge("xich_kiem", gone + 0.1, 0.16,
           hum(gone, 0.6, 400, 0.45),
           (hit("bulwark/impact_1.wav", 0.8, 70, 1800), 0.7, 0.0),
           # Down on a knee, and the blade into the ground.
           (hit("inferno/step_heavy_2.wav", 0.75, 40, 1400), 0.7, at(0.58)),
           (hit("combat/sword_hit_armor_2.wav", 0.6, 120, 2800), 0.6, at(0.6)),
           (hit("bulwark/swing_stab.wav", 0.8, 100, 2400), 0.4, at(0.55)),
           # Up, and the edge brought onto the guard.
           (hit("bulwark/swing_slash.wav", 0.6, 100, 2000), 0.3, at(1.14)),
           (hit("combat/sword_hit_armor_3.wav", 0.8, 200, 3200), 0.35, at(1.66)),
           # The long grind.
           (fade(band(scrape, 700, 5200), 0.05, 0.1), 0.55, scrape_from),
           (fade(band(ring, 500, 3600), 0.2, 0.06), 0.65, scrape_from),
           (hit("inferno/gather.wav", 0.8, 150, 2600), 0.35, scrape_from))
    burst("xich_kiem", 0.7, 0.2,
          (load("fortress_heavy_hit.wav"), 0.85, 0.0),
          (hit("skills/ground_pound_2.ogg", 0.6, 35, 900), 0.6, 0.0),
          (hit("skills/sword.ogg", 0.62, 300, 4200), 0.9, 0.0),
          (hit("inferno/flame_cast.wav", 0.7, 80, 4000), 1.0, 0.0),
          (hit("inferno/blast_1.wav", 0.9, 50, 3000), 0.6, 0.02),
          (hit("bulwark/armor_break.wav", 1.1, 120, 3600), 0.5, 0.04),
          # The whirl of the burning blade.
          (hit("bulwark/swing_slash.wav", 0.66, 80, 2600), 0.75, after(2.84)),
          (hit("inferno/flame_throw.wav", 1.15, 200, 3600), 0.45, after(2.86)),
          (hit("inferno/step_heavy_1.wav", 0.8, 40, 1400), 0.4, after(3.4)))


def tan_ky():
    at, gone, after = clock("tan_ky")
    charge("tan_ky", gone + 0.1, 0.22,
           (hit("bulwark/impact_2.wav", 0.75, 70, 1800), 0.8, 0.0),
           (hit("impactWood_light_001.wav", 0.6, 100, 2400), 0.7, at(0.2)),
           # Caught, and down on the knee.
           (hit("impactWood_light_001.wav", 0.8, 100, 2400), 0.55, at(0.54)),
           (hit("inferno/step_heavy_3.wav", 0.7, 40, 1400), 0.75, at(0.84)),
           (hit(CRY, 0.42, 60, 700), 0.25, at(1.0)),
           # Up the pole, a hand at a time.
           (hit("bulwark/block.wav", 0.8, 100, 1600), 0.28, at(1.55)),
           (hit("bulwark/block.wav", 0.9, 100, 1600), 0.32, at(1.82)),
           (hit("bulwark/charge.wav", 0.58, 60, 1300), 0.6, at(1.82)),
           (hit("bulwark/swing_down.wav", 0.55, 80, 1600), 0.45, at(2.02)))
    burst("tan_ky", 1.1, 0.32,
          (load("fortress_heavy_hit.wav"), 1.0, 0.0),
          (hit("skills/ground_pound_1.ogg", 0.55, 30, 2000), 0.9, 0.0),
          (hit("inferno/slam_1.wav", 0.55, 30, 1800), 0.7, 0.01),
          # The cloth snapping out, and the ash thrown back.
          (hit("bulwark/swing_slash.wav", 0.5, 150, 2200), 0.45, 0.06),
          (hit("inferno/flame_throw.wav", 0.7, 120, 2800), 0.4, 0.1),
          (hit("bulwark/armor_break.wav", 0.9, 100, 3000), 0.4, 0.03),
          (hit(CRY, 0.7, 90, 2200), 0.85, after(3.4)))


# ---------------------------------------------------------------- Viêm Long
# Times in seconds of its two scenes (levels/inferno/bosses/breaks/dragon_rise.gd and dragon_fall.gd). A
# sound started while the battle stands would be held with it, so all of a scene is in these two tracks.

def scene(name, seconds, level, wet, tail, *layers):
    out = room(mix(*layers), tail, wet, 4)[:int(seconds * RATE)]
    save(name, master(fade(out, 0.002, 0.5)), level)


def dragon(name, pace=1.0, low=30, high=4000):
    return hit(f"black_dragon/{name}.wav", pace, low, high)


def viem_long_rise():
    burst_at, roar_at, leap_at = 5.75, 0.75, 4.9
    wing_roar = 6.7 - burst_at
    drone = fade(band(stretch(speed(load("skills/gravity_well_hum.ogg"), 0.45), leap_at - roar_at), 30, 260), 3.0, 0.2)
    scene("break_charge_viem_long_rise", burst_at + 0.1, -9.0, 0.2, 0.6,
          # The crust breaking off it.
          (hit("table_collapse.wav", 0.8, 90, 3000), 0.75, 0.0), (hit("inferno/crack.wav", 0.55, 100, 3600), 0.8, 0.02),
          (hit("bulwark/armor_break.wav", 0.6, 60, 2400), 0.6, 0.04),
          # The great roar, the ground splitting under it.
          (hit(CRY, 0.5, 70, 2200), 1.0, roar_at + 1.1), (dragon("dark_roar_hit", 0.8, 40, 3000), 0.7, roar_at + 1.2),
          (dragon("rage", 0.85, 80, 3000), 0.5, roar_at + 2.2), (drone, 0.6, roar_at),
          *[(hit(f"skills/ground_pound_{i % 3 + 1}.ogg", 0.4 + 0.02 * i, 35, 700), 0.2 + 0.02 * i,
             roar_at + 1.35 + 0.22 * i) for i in range(8)],
          # The spring, and the fire gathering on it as it climbs.
          (load("fortress_heavy_hit.wav"), 0.75, leap_at), (dragon("takeoff", 0.9, 50, 3600), 0.8, leap_at - 0.05),
          (hit("inferno/gather.wav", 0.6, 100, 2600), 0.7, leap_at - 0.2),
          (hit("inferno/flame_throw.wav", 0.55, 80, 2400), 0.6, leap_at + 0.15))
    scene("break_viem_long_rise", 9.8 - burst_at, -8.0, 0.26, 0.9,
          (load("fortress_heavy_hit.wav"), 0.85, 0.0), (hit("inferno/blast_2.wav", 0.55, 35, 3200), 1.0, 0.0),
          (dragon("meteor_hit", 0.75, 40, 3000), 0.6, 0.02), (hit("inferno/flame_cast.wav", 0.6, 80, 3600), 0.7, 0.0),
          (dragon("flap_1", 0.85, 60, 2600), 0.6, 0.25), (dragon("flap_2", 0.85, 60, 2600), 0.55, 0.9),
          (hit(CRY, 0.68, 100, 3200), 1.0, wing_roar), (dragon("dark_roar_hit", 1.0, 60, 3200), 0.55, wing_roar + 0.05),
          (dragon("flap_1", 0.8, 60, 2600), 0.6, 1.9), (dragon("jet", 0.8, 80, 3000), 0.55, 8.4 - burst_at),
          (dragon("flap_2", 0.75, 60, 2200), 0.45, 9.1 - burst_at))


def viem_long_fall():
    burst_at, down_at, rise_at, roar_at = 6.7, 1.6, 7.5, 10.3
    volleys = (3.9, 4.75, 5.5)

    def after(t):
        return t - burst_at

    def bolt(when, gain):
        lands = when + 0.42
        return [(hit("enemy/archer_loose.wav", 0.5, 60, 3000), gain, when),
                (hit("bulwark/impact_2.wav", 0.85, 80, 2400), gain * 0.5, when),
                (hit("enemy/scythe_fly.wav", 1.3, 300, 3000), gain * 0.35, when + 0.08),
                (hit("impactPunch_heavy_001.wav", 0.75, 40, 2200), gain, lands),
                (hit("combat/sword_hit_armor_2.wav", 0.5, 150, 3200), gain * 0.7, lands),
                (hit(CRY, 0.85 + 0.05 * gain, 200, 2400), gain * 0.3, lands + 0.03)]

    scrape = stretch(load("defeat/wall_crumble.wav"), 1.0)
    hiss = load("53413__bernzsed__spray.mp3")[RATE:RATE * 3]
    scene("break_charge_viem_long_fall", burst_at + 0.1, -9.0, 0.18, 0.6,
          # Struck, and crying as it drops.
          (load("fortress_heavy_hit.wav"), 0.7, 0.0), (dragon("death_cry", 1.0, 80, 3200), 0.9, 0.08),
          (dragon("dive", 0.75, 80, 3000), 0.7, 0.35),
          # The ground, and the furrow.
          (load("fortress_heavy_hit.wav"), 1.0, down_at), (dragon("landing_hit", 0.7, 30, 3000), 1.0, down_at),
          (hit("table_collapse.wav", 0.6, 60, 2200), 0.7, down_at + 0.04),
          (hit("skills/ground_pound_1.ogg", 0.5, 30, 1800), 0.7, down_at),
          (fade(band(scrape, 70, 2000), 0.05, 0.4), 0.8, down_at + 0.1),
          (dragon("idle_breath", 0.8, 60, 2000), 0.55, 2.6), (dragon("idle_breath", 0.7, 60, 1800), 0.5, 3.35),
          *bolt(volleys[0], 0.75), *bolt(volleys[1], 0.85), *bolt(volleys[2], 1.0),
          (dragon("death_fall", 0.9, 60, 2400), 0.4, volleys[0] + 0.5),
          # The fire going out of it.
          (fade(band(hiss, 700, 5200), 0.15, 0.2), 0.45, 6.25))
    scene("break_viem_long_fall", 12.6 - burst_at, -8.5, 0.22, 0.9,
          (fade(band(hiss, 500, 4200), 0.01, 1.2), 0.7, 0.0),
          (hit("centipede/sizzle_loop.wav", 0.8, 300, 3600)[:RATE * 2], 0.35, 0.05),
          (hit("inferno/crack.wav", 0.5, 100, 2600), 0.6, 0.15),
          # Up: claws, the arm giving, its weight, the shake.
          (hit("inferno/golem_wrench.wav", 0.55, 60, 1600), 0.5, after(rise_at + 0.2)),
          (hit("inferno/step_heavy_1.wav", 0.6, 35, 1400), 0.8, after(rise_at + 0.95)),
          (dragon("idle_breath", 0.65, 50, 1800), 0.6, after(rise_at + 1.0)),
          (hit("inferno/step_heavy_3.wav", 0.6, 35, 1400), 0.8, after(rise_at + 2.1)),
          (hit("table_collapse.wav", 1.3, 200, 2600), 0.25, after(rise_at + 2.3)),
          (hit(CRY, 0.46, 60, 2000), 1.0, after(roar_at + 1.05)),
          (dragon("dark_roar_hit", 0.7, 40, 2600), 0.7, after(roar_at + 1.1)),
          (load("fortress_heavy_hit.wav"), 0.5, after(roar_at + 1.15)))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for build in (vac_lua, hoa_son, thiet_quyen, xich_kiem, tan_ky, viem_long_rise, viem_long_fall):
        build()


if __name__ == "__main__":
    main()
