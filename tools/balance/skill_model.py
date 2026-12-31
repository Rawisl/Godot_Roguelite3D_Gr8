#!/usr/bin/env python3
"""Damage per second and hit area of the active skills, by the rank the skill is held at.

A skill has one level in a run, so every value key holds one number per tier. An active skill comes at the low tier of its card pair (RewardConfig.card_tiers) or the one above
(the high tier). A value key of a skill has its high tier number under "<key>_high" when the two tiers
differ (SkillData.get_tier_value); the cooldown is RewardConfig.tier_cooldowns of the rank.

Damage per cast is what one enemy standing in the area takes from one cast, as the skill scripts deal
it. Blade Rain swords go for the enemies round the cursor, so their hits on one enemy are an assumption
(RAIN_HITS_PER_SECOND, RAIN_LAUNCH_SWORDS, RAIN_CRACKS). The cycle is the cooldown plus the time the
skill's effect keeps the cooldown from running (SkillRunner waits for a tracked effect).

Run:  python tools/balance/skill_model.py   (prints damage per second and areas of every skill and rank)
"""

from __future__ import annotations

from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[2]
SKILL_DIR = ROOT / "data" / "skills"
REWARD_CONFIG = ROOT / "data" / "config" / "reward_config.tres"
RANKS = ("C", "B", "A", "S")

# Blade Rain: hits one enemy in the swarm takes from the chasing swords each second (small-sword
# hits; the high tier's fewer, bigger swords deal the same in total), swords that hit it when launched,
# and cracks of the high tier's finish it stands in.
# The swords share the enemies near the cursor out; with a group of four each takes about three
# swords, one hit each a second (hit_interval), at striking speed.
RAIN_HITS_PER_SECOND = 3.0
RAIN_STRIKE_SPEED = 45.0
RAIN_LAUNCH_SWORDS = 3
RAIN_CRACKS = 2
# Chasing swords are counted at speed_ref (factor 1); launched ones fly at SkillAreaFx.rain_launch_speed.
RAIN_LAUNCH_SPEED = 60.0
# Constants of the skill scripts the model needs (BladeRainSkill, BladeTempestSkill, SkyBladeSkill,
# TripleDashSkill, VortexPullSkill, GravityWellSkill).
RAIN_SWORDS, RAIN_HIGH_SWORDS = 12, 5
RAIN_LIFT, RAIN_CHASE, RAIN_HIGH_CHASE, RAIN_FINISH = 1.2, 8.0, 11.0, 2.27
TEMPEST_TURN, TEMPEST_HIGH_TURN, TEMPEST_OVERSHOOT = 0.45, 0.25, 30.0
SKY_BUSY = 0.58 + 0.15 + 0.1
# The high tier's light column hits this long after the first blade lands.
SKY_WAVE_DELAY = 0.8
DASH_BUSY = 2 * 0.25 + 0.6
VORTEX_BUSY = 3.0
WELL_BUSY = 2.7

# Keys that are the size of a skill's hit area: a radius, or the width and range of a flying slash.
# Skills held at one rarity only (SkillData.single_tier): they play the high tier's numbers, written under
# the plain keys, and their rank is the tier of their card (no tier above it).
SINGLE_TIER = {"lightning_strike", "fox_fire", "wind_step", "torrent", "mirror_fox", "spirit_shield", "phantom_echo", "arcane_lance", "celestial_rupture", "spirit_talisman", "nine_tails", "soul_lantern", "blood_pact", "eclipse", "spirit_line", "mirror_array", "ice_lotus", "chain_bolt", "star_shower", "after_image", "moon_beat", "star_chart"}
# Constants of their scripts the model needs (FoxFireSkill, WindStepSkill, MirrorFoxSkill, SpiritShieldSkill).
FOX_ORBS, FOX_BUSY = 4, 0.0
WIND_PULSES, WIND_BUSY = 6, 3.0
MIRROR_PULSES = 7
# Damage weight of the caster's swings in one buff at the base attack speed: about 17 swings (its length over the
# base attack interval of 0.45 s), the 4th and 7th of each 7-swing combo counting twice (PhantomEchoSkill.BIG_MULT).
# The buff's attack_speed adds its share of swings.
ECHO_SWINGS = 22
# Lances of one Arcane Lance cast (ArcaneLanceSkill.LANCES); one enemy standing in the line takes every lance and its burst.
LANCE_COUNT = 8
TORRENT_TICKS = 4
SHIELD_BUSY = 4.0
# Spirit Talisman (SpiritTalismanSkill.TALISMAN_COUNT): a normal play spends all of them in about 4 s of swinging; one enemy takes every blast.
TALISMAN_COUNT, TALISMAN_BUSY = 8, 4.0
# Nine Tails (NineTailsSkill): nine tails make one fireball a second for the 6 s they stand (50 in all, see its fire_time); a normal play keeps one enemy in reach, so it takes them all; the cast asks nothing of the commander and the 6 s keep the cooldown.
NINE_BALLS, NINE_BUSY = 50, 6.0
# Soul Lantern (SoulLanternSkill): a normal play has about four souls on average over the 12 s the lantern floats, each hitting once every 1.3 s or so (the dash and the rest); the cooldown also counts those 12 s.
LANTERN_SOUL_HITS, LANTERN_BUSY = 36, 12.0
# Blood Pact (BloodPactSkill): a normal play bursts with 60% of the HP left after paying, a multiplier of 1.32 on its damage; the burst is at the cast, so nothing keeps the cooldown.
BLOOD_MULT = 1.32
# Spirit Line (SpiritLineSkill.MAX_TICKS): a normal play keeps one enemy on the line for all five ticks; the line stands on the field, so nothing keeps the cooldown.
LINE_TICKS = 5
# Mirror Array (MirrorArraySkill): a normal play keeps an enemy inside the pentagon, so it takes the beam in all four half laps and one blast; the beam and the blasts run inside the cast, so nothing keeps the cooldown.
ARRAY_PASSES = 4
# Ice Lotus (IceLotusSkill): a normal play lets an enemy step on the trap and it takes the burst once; the trap waits on the field, so nothing keeps the cooldown.
# Chain Bolt (its strikes key, ChainBoltSkill.STRIKE_GROWTH): one enemy takes the first strike, and with no other enemy
# in reach the strikes left fall on it again at their full grown value; in a crowd the strikes go to other enemies, so
# one of them never takes more. The cast is over in half a second, so nothing keeps the cooldown.
CHAIN_GROWTH = 1.25
# Star Shower (StarShowerSkill.STAR_COUNT): thirty stars fall at random in a 4 m ring and every enemy in the ring takes damage from each; a normal play has an enemy in the ring for all of them; the stars fall on the field, so nothing keeps the cooldown.
SHOWER_HITS = 30
# After Image (AfterImageSkill): a normal play spends its three charges on three dashes and one enemy stands in the reach of all three images; the images burst within half a second, so nothing keeps the cooldown.
IMAGE_BURSTS = 3
# Moon Beat (MoonBeatSkill): a normal play is on the beat for two of the three beats and misses one, every wave hits the same enemy; the small wave of the miss does MISS_DAMAGE_SHARE of the damage; the effect keeps the cooldown from running for its three beats (BEAT_COUNT * BEAT_TIME).
BEAT_ON, BEAT_MISS, BEAT_MISS_SHARE, BEAT_BUSY = 2, 1, 0.5, 2.4
# Star Chart (StarChartSkill): a normal play has two stars in reach of the press and an enemy in the area; the area bursts 0.6 s after the press and nothing keeps the cooldown.
CHART_STARS = 2
# Eclipse (EclipseSkill): a normal play hits an enemy on both passes, the closing one and the bursting one; the whole cast is over at the press for the cooldown (nothing keeps it).
# Share of its rank's DPS target a skill is asked to reach, for every rank or by rank: a defensive skill hits for less, Mirror Array's second lap
# makes it hit for more, and so do the bonuses of Eclipse's centre and charge.
# Nine Tails, Celestial Rupture and Arcane Lance hit harder than their rank on purpose (x1.3, x1.2 and x1.3), as they
# reach fewer enemies than the other skills of it. Phantom Echo's faster swings (attack_speed 0.5) add half again,
# and its damage is x1.5 on top: 1.5 x 1.5.
# The second block is a pass on single skills, off their rank on purpose: Mirror Fox has three more cuts than its rank asks
# for, and Chain Bolt keeps its full strikes on a lone enemy, which is the case the model counts.
TARGET_SHARE = {"spirit_shield": 0.85, "mirror_array": 1.6, "eclipse": 1.25, "nine_tails": 1.3, "celestial_rupture": 1.2,
                "arcane_lance": 1.3, "phantom_echo": 2.25,
                "gravity_well": 0.6, "blade_rain": {"S": 0.7}, "blade_tempest": {"A": 0.8}, "vortex_pull": 0.9,
                "spirit_talisman": 1.5, "star_shower": 1.2, "blood_pact": 1.4, "mirror_fox": 1.35, "chain_bolt": 1.9}

# Skills that keep the hit area they were made with when their card moves to another tier: only their damage follows the
# rank, so the area is neither fitted nor checked against the rank target.
KEEP_AREA = {"fox_fire", "wind_step", "torrent", "mirror_fox", "spirit_talisman", "nine_tails", "soul_lantern", "blood_pact", "eclipse", "spirit_line", "mirror_array", "ice_lotus", "chain_bolt", "star_shower", "after_image", "moon_beat", "star_chart"}

# Metres a skill's hit area is off its rank's size on purpose (firebomb and sky_blade a smaller circle, sword_wave a
# wider and longer slash), by area key; the fit and the checks use the rank's size plus this.
AREA_SHIFT = {"firebomb": {"radius": -0.6}, "sky_blade": {"radius": -0.5}, "sword_wave": {"width": 0.6, "range": 5 / 12}}
# Factor on that size, by area key and, where the ranks differ, by rank.
AREA_SCALE = {"whirlwind": {"radius": 1.3}, "sword_wave": {"width": 1.35, "range": 1.2}, "vortex_pull": {"radius": 1.2},
              "sky_blade": {"radius": 0.9}, "triple_dash": {"radius": {"B": 1.2}}}

RADIUS_KEYS = {"lightning_strike": "radius", "fox_fire": "range", "wind_step": "radius", "torrent": "radius", "celestial_rupture": "radius",
               "mirror_fox": "radius", "spirit_shield": "burst_radius",
               "whirlwind": "radius", "ground_pound": "radius", "sky_blade": "radius", "firebomb": "radius",
               "blade_tempest": "radius", "triple_dash": "reach", "vortex_pull": "radius",
               "gravity_well": "radius", "blade_rain": "radius"}
LINE_KEYS = {"sword_wave": ("width", "range"), "blade_tempest": ("width", "range")}


def tiers_of(skill: str) -> tuple[bool, ...]:
    """The tiers a skill is held at: only the high one for a single tier skill."""
    return (True,) if skill in SINGLE_TIER else (False, True)


def read_skills(skill_dir: Path = SKILL_DIR) -> dict[str, dict[str, list[float]]]:
    """values of every active skill file: key -> its number, in a list of one (the only level)."""
    skills = {}
    for path in sorted(Path(skill_dir).glob("*.tres")):
        text = path.read_text(encoding="utf-8")
        # Active is the SkillData default kind, so an active skill file has no kind line.
        if re.search(r"^kind = ", text, re.M) or "\nvalues = " not in text:
            continue
        block = text.split("\nvalues = ", 1)[1].split("})", 1)[0]
        values = {}
        for key, raw in re.findall(r'&"(\w+)": PackedFloat32Array\(([^)]*)\)', block):
            values[key] = [float(v) for v in raw.split(",") if v.strip()]
        skills[path.stem] = values
    return skills


def read_reward_tiers(path: Path = REWARD_CONFIG) -> tuple[dict[str, int], list[float]]:
    """card_tiers and tier_cooldowns of reward_config.tres."""
    text = path.read_text(encoding="utf-8")
    tiers = {key: int(tier) for key, tier in re.findall(r'&"(\w+)": (\d+)', text.split("card_tiers", 1)[1])}
    found = re.search(r"^tier_cooldowns = PackedFloat32Array\(([^)]*)\)", text, re.M)
    cooldowns = [float(v) for v in found.group(1).split(",")] if found else []
    return tiers, cooldowns


def value(values: dict, key: str, level: int, high: bool) -> float:
    """SkillData.get_tier_value: the "_high" row on the high tier when there is one."""
    row = values.get(f"{key}_high") if high else None
    row = row if row is not None else values[key]
    return row[min(level, len(row)) - 1]


def cast_damage(skill: str, values: dict, level: int, high: bool) -> float:
    """Damage one enemy in the area takes from one cast, before the skill damage multiplier."""
    v = lambda key: value(values, key, level, high)
    match skill:
        case "lightning_strike":
            return v("damage")
        case "torrent":
            # The fall, then the pool's ticks.
            return v("damage") + TORRENT_TICKS * v("pool_damage")
        case "fox_fire":
            # One enemy takes every orb.
            return FOX_ORBS * v("damage")
        case "wind_step":
            return WIND_PULSES * v("damage")
        case "spirit_talisman":
            return TALISMAN_COUNT * v("damage")
        case "blood_pact":
            return BLOOD_MULT * v("damage")
        case "soul_lantern":
            return LANTERN_SOUL_HITS * v("soul_damage")
        case "spirit_line":
            return LINE_TICKS * v("damage")
        case "ice_lotus":
            return v("damage")
        case "chain_bolt":
            return v("damage") * sum(CHAIN_GROWTH ** n for n in range(round(v("strikes"))))
        case "after_image":
            return IMAGE_BURSTS * v("damage")
        case "moon_beat":
            return (BEAT_ON + BEAT_MISS * BEAT_MISS_SHARE) * v("damage")
        case "star_shower":
            return SHOWER_HITS * v("damage")
        case "mirror_array":
            return ARRAY_PASSES * v("damage") + v("shatter_damage")
        case "eclipse":
            # A crowd stands half way in on average and fills half the charge.
            return (v("close_damage") * (1 + v("centre_bonus") * 0.5)
                    + v("burst_damage") * (1 + v("charge_bonus") * 0.5))
        case "star_chart":
            return v("damage") + CHART_STARS * v("star_damage")
        case "nine_tails":
            return NINE_BALLS * v("damage")
        case "mirror_fox":
            return MIRROR_PULSES * v("pulse_damage") + v("explode_damage")
        case "celestial_rupture":
            # One strike on every enemy in the circle.
            return v("damage")
        case "arcane_lance":
            # One enemy in the line is hit once by each lance as it goes through, and by the burst at its end.
            return LANCE_COUNT * (v("damage") + v("burst_damage"))
        case "phantom_echo":
            # The phantom repeats every swing of the buff and hits the enemy in front of it with each.
            return ECHO_SWINGS * (1 + (v("attack_speed") if "attack_speed" in values else 0.0)) * v("damage")
        case "spirit_shield":
            # What the shield sends back from every blow it blocks.
            return v("hits") * v("reflect") + v("burst_damage")
        case "whirlwind":
            return v("damage") + (v("wave_damage") if high else 0.0)
        case "sword_wave":
            return v("damage") * (2 if high else 1)
        case "firebomb":
            # The high tier's burn (burn_damage) is a bonus on top of the rank's damage per second.
            return v("dps") * round(v("duration"))
        case "ground_pound":
            # The high tier's shockwave is a second hit after the slam.
            return v("damage") + (v("wave_damage") if high else 0.0)
        case "vortex_pull" | "gravity_well":
            return v("damage")
        case "sky_blade":
            # The high tier's light column is a third hit.
            return 2 * v("damage") + (v("wave_damage") if high else 0.0)
        case "blade_tempest":
            return (2 if high else 1) * (v("whirl_damage") + v("wave_damage"))
        case "triple_dash":
            # The high tier's shockwave is a hit of its own after the turn.
            return 2 * v("slash_damage") + v("ring_damage") + (v("wave_damage") if high else 0.0)
        case "blade_rain":
            fast = lambda speed: (min(max(speed / v("speed_ref"), v("speed_mult_min")), v("speed_mult_max"))
                                  if "speed_ref" in values else 1.0)
            chase = RAIN_HITS_PER_SECOND * fast(RAIN_STRIKE_SPEED) * v("damage")
            if not high:
                return RAIN_CHASE * chase + RAIN_LAUNCH_SWORDS * fast(RAIN_LAUNCH_SPEED) * v("launch_damage")
            share = RAIN_SWORDS / RAIN_HIGH_SWORDS
            return RAIN_HIGH_CHASE * chase + RAIN_CRACKS * share * v("crack_damage") + v("big_damage")
    raise ValueError(f"no damage model for skill {skill}")


def busy_seconds(skill: str, high: bool) -> float:
    """Seconds after the cast the effect keeps the cooldown from running."""
    match skill:
        case "fox_fire":
            return FOX_BUSY
        case "wind_step":
            return WIND_BUSY
        case "spirit_shield":
            return SHIELD_BUSY
        case "spirit_talisman":
            return TALISMAN_BUSY
        case "soul_lantern":
            return LANTERN_BUSY
        case "nine_tails":
            return NINE_BUSY
        case "moon_beat":
            return BEAT_BUSY
        case "blade_tempest":
            return ((2 if high else 1) + TEMPEST_OVERSHOOT / 360.0) * (TEMPEST_HIGH_TURN if high else TEMPEST_TURN)
        case "sky_blade":
            return SKY_BUSY if not high else SKY_BUSY - 0.1 + SKY_WAVE_DELAY
        case "triple_dash":
            return DASH_BUSY
        case "vortex_pull":
            return VORTEX_BUSY
        case "gravity_well":
            return WELL_BUSY
        case "blade_rain":
            return RAIN_LIFT + (RAIN_HIGH_CHASE + RAIN_FINISH if high else RAIN_CHASE)
    return 0.0


def rank_of(skill: str, tiers: dict[str, int], high: bool) -> int:
    return tiers.get(skill, 0) + (1 if high and skill not in SINGLE_TIER else 0)


def dps(skill: str, values: dict, level: int, high: bool, tiers: dict[str, int], cooldowns: list[float]) -> float:
    cycle = cooldowns[rank_of(skill, tiers, high)] + busy_seconds(skill, high)
    return cast_damage(skill, values, level, high) / cycle


def _at_rank(number: float | dict[str, float], rank: int) -> float:
    """A factor given for every rank, or by rank with 1 for the ranks left out."""
    return number.get(RANKS[rank], 1.0) if isinstance(number, dict) else number


def target_share(skill: str, rank: int) -> float:
    """Share of the rank's damage per second the skill is asked to reach (TARGET_SHARE)."""
    return _at_rank(TARGET_SHARE.get(skill, 1.0), rank)


def area_target(skill: str, key: str, rank: int, targets: dict) -> float:
    """The size an area key of the skill should have at that rank: the rank's size plus the skill's AREA_SHIFT, times
    its AREA_SCALE."""
    size = targets[key][rank] + AREA_SHIFT.get(skill, {}).get(key, 0.0)
    return round(size * _at_rank(AREA_SCALE.get(skill, {}).get(key, 1.0), rank), 3)


def area(skill: str, values: dict, level: int, high: bool) -> dict[str, float]:
    """The size keys of a skill on a tier: radius, or width and range."""
    sizes = {}
    if skill in KEEP_AREA:
        return sizes
    if skill in RADIUS_KEYS:
        sizes["radius"] = value(values, RADIUS_KEYS[skill], level, high)
    if skill in LINE_KEYS:
        width, reach = LINE_KEYS[skill]
        sizes["width"] = value(values, width, level, high)
        sizes["range"] = value(values, reach, level, high)
    return sizes


# Damage keys of each skill on each tier (low, high). A key the low tier also has gets a "_high" row
# for the high tier; a key only the high tier uses keeps its plain name.
DAMAGE_KEYS = {
    "lightning_strike": (("damage",), ("damage",)),
    "fox_fire": (("damage",), ("damage",)),
    "wind_step": (("damage",), ("damage",)),
    "torrent": (("damage", "pool_damage"), ("damage", "pool_damage")),
    "mirror_fox": (("pulse_damage", "explode_damage"), ("pulse_damage", "explode_damage")),
    "spirit_shield": (("reflect", "burst_damage"), ("reflect", "burst_damage")),
    "phantom_echo": (("damage",), ("damage",)),
    "spirit_talisman": (("damage",), ("damage",)),
    "nine_tails": (("damage",), ("damage",)),
    "soul_lantern": (("soul_damage",), ("soul_damage",)),
    "blood_pact": (("damage",), ("damage",)),
    "spirit_line": (("damage",), ("damage",)),
    "mirror_array": (("damage", "shatter_damage"), ("damage", "shatter_damage")),
    "ice_lotus": (("damage",), ("damage",)),
    "chain_bolt": (("damage",), ("damage",)),
    "star_shower": (("damage",), ("damage",)),
    "after_image": (("damage",), ("damage",)),
    "moon_beat": (("damage",), ("damage",)),
    "eclipse": (("close_damage", "burst_damage"), ("close_damage", "burst_damage")),
    "star_chart": (("damage", "star_damage"), ("damage", "star_damage")),
    "arcane_lance": (("damage", "burst_damage"), ("damage", "burst_damage")),
    "celestial_rupture": (("damage",), ("damage",)),
    "whirlwind": (("damage",), ("damage", "wave_damage")),
    "sword_wave": (("damage",), ("damage",)),
    "firebomb": (("dps",), ("dps",)),
    "ground_pound": (("damage",), ("damage", "wave_damage")),
    "sky_blade": (("damage",), ("damage", "wave_damage")),
    "blade_tempest": (("whirl_damage", "wave_damage"), ("whirl_damage", "wave_damage")),
    "triple_dash": (("slash_damage", "ring_damage"), ("slash_damage", "ring_damage", "wave_damage")),
    "vortex_pull": (("damage",), ("damage",)),
    "gravity_well": (("damage",), ("damage",)),
    "blade_rain": (("damage", "launch_damage"), ("damage", "crack_damage", "big_damage")),
}
# Damage keys the high tier reads from the low tier's row (its first hit is the low tier's); the
# tier's other keys make up the rest of its damage per second.
SHARED_KEYS = {"ground_pound": ("damage",)}
# Triple Dash's slashes open this many degrees on its low and high tier.
DASH_CONE = (90.0, 135.0)


def _round_damage(number: float) -> float:
    """Whole numbers; damage of a hundred or more in steps of 5."""
    return float(round(number / 5) * 5) if number >= 100 else float(round(number))


def _row_key(skill: str, key: str, high: bool) -> str:
    low_keys = DAMAGE_KEYS[skill][0]
    if key in SHARED_KEYS.get(skill, ()):
        return key
    if skill in SINGLE_TIER:
        return key
    return f"{key}_high" if high and (key in low_keys or key in AREA_ROW_KEYS) else key


AREA_ROW_KEYS = ("radius", "reach", "width", "range", "cone")


def fit(values: dict[str, list[float]], skill: str, tiers: dict[str, int], targets: dict) -> dict[str, list[float]]:
    """New damage and area rows of one skill (key -> its number, in a list of one) for the rank targets.

    targets: "cooldown", "dps", "radius", "width", "range" -> one number per rank. Each tier's damage keys keep their ratio to each other (read from
    the current rows of that tier) and are scaled so one cast meets the rank's damage per second; a
    tier whose rows already meet it within the tolerance keeps them, so a second run changes nothing."""
    rows: dict[str, list[float]] = {}
    cooldowns = targets["cooldown"]
    shared = SHARED_KEYS.get(skill, ())
    # A shared key has no "_high" row: the high tier reads the low tier's.
    values = {key: levels for key, levels in values.items() if key not in {f"{name}_high" for name in shared}}
    for high in tiers_of(skill):
        rank = rank_of(skill, tiers, high)
        keys = DAMAGE_KEYS[skill][1 if high else 0]
        scaled = [key for key in keys if not (high and key in shared)]
        if _meets(skill, {**values, **rows}, high, tiers, targets):
            for key in scaled:
                rows[_row_key(skill, key, high)] = list(values[_row_key(skill, key, high)])
            scaled = []
        current = {key: value(values, key, 1, high) if _row_key(skill, key, high) in values
                   else value(values, key, 1, False) for key in scaled}
        trial = {**values, **rows}
        cycle = cooldowns[rank] + busy_seconds(skill, high)
        # Shared keys are fixed; the scaled keys keep their ratio and make up the rest.
        for key in scaled:
            trial[_row_key(skill, key, high)] = [current[key]]
        full = cast_damage(skill, trial, 1, high)
        for key in scaled:
            trial[_row_key(skill, key, high)] = [0.0]
        fixed = cast_damage(skill, trial, 1, high)
        factor = (targets["dps"][rank] * target_share(skill, rank) * cycle - fixed) / (full - fixed) if full > fixed else 0.0
        for key in scaled:
            rows[_row_key(skill, key, high)] = [_round_damage(current[key] * factor)]
        if skill in RADIUS_KEYS and skill not in KEEP_AREA:
            rows[_row_key(skill, RADIUS_KEYS[skill], high)] = [area_target(skill, "radius", rank, targets)]
        if skill in LINE_KEYS:
            width, reach = LINE_KEYS[skill]
            rows[_row_key(skill, width, high)] = [area_target(skill, "width", rank, targets)]
            rows[_row_key(skill, reach, high)] = [area_target(skill, "range", rank, targets)]
        if skill == "triple_dash":
            rows[_row_key(skill, "cone", high)] = [DASH_CONE[1 if high else 0]]
    return rows


def _meets(skill: str, values: dict, high: bool, tiers: dict[str, int], targets: dict) -> bool:
    """True when every damage row of the tier is there and meets the rank's damage per second."""
    keys = DAMAGE_KEYS[skill][1 if high else 0]
    if any(_row_key(skill, key, high) not in values for key in keys):
        return False
    rank = rank_of(skill, tiers, high)
    want = targets["dps"][rank] * target_share(skill, rank)
    return abs(dps(skill, values, 1, high, tiers, targets["cooldown"]) - want) <= want * targets["tolerance"]


def read_targets(book) -> dict:
    """target_skills sheet (one row per rank) and the tolerance key of the targets sheet."""
    sheet = book["target_skills"]
    table = list(sheet.iter_rows(values_only=True))
    header = [str(cell) for cell in table[0]]
    by_rank = {str(row[0]): dict(zip(header, row)) for row in table[1:] if row[0] is not None}
    result = {name: [float(by_rank[rank][name]) if by_rank[rank].get(name) is not None else 0.0 for rank in RANKS]
              for name in ("cooldown", "dps", "radius", "width", "range")}
    keys = {str(row[0]): float(row[1]) for row in book["targets"].iter_rows(min_row=2, values_only=True) if row[0]}
    result["tolerance"] = keys["skill_dps_tolerance"]
    return result


def apply(book, tiers: dict[str, int]) -> list[str]:
    """Rewrites the active skill rows of the skills sheet for the rank targets: damage and area rows of
    both tiers, no cooldown rows (the rank sets it). Other rows stay as they are. An active row of
    another level, or a key given twice, stops the run: one of the two numbers would be lost."""
    targets = read_targets(book)
    sheet = book["skills"]
    header = [str(cell.value) for cell in sheet[1]]
    rows = [dict(zip(header, row)) for row in sheet.iter_rows(min_row=2, values_only=True) if row[0] is not None]
    grouped: dict[str, dict[str, list[float]]] = {}
    for row in rows:
        if row["kind"] == "ACTIVE":
            skill, key = str(row["skill_id"]), str(row["key"])
            if row["level"] != 1:
                raise ValueError(f"skills sheet: {skill}.{key} has a row of level {row['level']}, an active skill has level 1 only")
            keys = grouped.setdefault(skill, {})
            if key in keys:
                raise ValueError(f"skills sheet: {skill}.{key} is given twice")
            keys[key] = [float(row["value"])]
    report = []
    new_rows = [row for row in rows if row["kind"] != "ACTIVE"]
    active_rows = []
    for skill, values in grouped.items():
        fitted = fit(values, skill, tiers, targets)
        stale = {"cooldown"} | {f"{name}_high" for name in SHARED_KEYS.get(skill, ())}
        merged = {key: levels for key, levels in values.items() if key not in stale}
        merged.update(fitted)
        for key in sorted(merged):
            active_rows.append({"skill_id": skill, "kind": "ACTIVE", "level": 1, "key": key,
                                "modifier": "NONE", "value": merged[key][0]})
        for high in tiers_of(skill):
            rank = RANKS[rank_of(skill, tiers, high)]
            report.append(f"{skill:14} {rank}: {dps(skill, merged, 1, high, tiers, targets['cooldown']):.1f} dps")
    if sheet.max_row > 1:
        sheet.delete_rows(2, sheet.max_row - 1)
    for row in active_rows + new_rows:
        sheet.append([row[column] for column in header])
    return report


def report(skill_dir: Path = SKILL_DIR, reward: Path = REWARD_CONFIG) -> list[str]:
    tiers, cooldowns = read_reward_tiers(reward)
    lines = []
    for skill, values in read_skills(skill_dir).items():
        for high in tiers_of(skill):
            rank = RANKS[rank_of(skill, tiers, high)]
            per_second = dps(skill, values, 1, high, tiers, cooldowns)
            sizes = ", ".join(f"{key} {size:g}" for key, size in area(skill, values, 1, high).items())
            lines.append(f"{skill:14} {rank}: dps {per_second:.1f}, {sizes}")
    return lines


if __name__ == "__main__":
    print("\n".join(report()))
    sys.exit(0)
