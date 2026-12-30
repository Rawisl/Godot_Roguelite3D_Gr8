#!/usr/bin/env python3
"""Works the balance numbers out of the target sheets of balance/balance.xlsx.

The targets are ratios to the commander: sword hits to kill a unit, share of the commander's health
one enemy hit takes, commander level at the end of each wave. This module reads them and turns them
into enemy stats and per-wave multipliers. Unit health and damage are worked out at the commander
level at the start of the wave, when the player meets the units.

Target sheets (generate.py does not read them):
  targets        key, value: average player and group centre numbers
  target_units   wave, enemy_id, count: WaveScript counts set by hand, in place of the budget and the roster
  target_levels  wave, level_end, budget, xp, gold: commander level at the end of each wave, the spawn
                 cost of its units (a boss wave sends its escorts out of them), and the XP and gold
                 the average player earns in it. level_end is the level the XP up to there gives. The
                 three curves (XP, gold, difficulty) go up and down but climb: no wave falls more than
                 swing_max below the one before, and every three waves beat the three before
  target_groups  enemy_id, group (C/B/A), hp_factor, damage_cap_pct, blows, siege, boss_siege: blows is how many of
                 its hits one unit lands on the commander before it dies, siege how many on the Fortress, and
                 boss_siege how many on the Fortress in a boss wave, all measured on bot runs
  target_roster  wave_from, wave_to, enemy_id, first_wave (0 when the unit came in an earlier block)
  target_boss    wave, hp_tune, max_hit_pct, commander_hp, dmg_tune, hit_rate: hp_tune is a factor on the boss health the
                 model works out for that boss wave, set from measured kill times where the average-player
                 model is off (1 when missing); max_hit_pct caps the boss's strongest hit at that share of
                 commander_hp, the commander's max health measured on that wave (no cap when empty; the
                 model's health at the start of the wave when commander_hp is empty); dmg_tune is a factor
                 on the boss damage left after that cap (1 when missing); hit_rate is the damage a second the bot
                 deals to a boss of that wave, in plain hits (that of the nearest wave when empty)

  target_skills  rank, cooldown, dps, radius, width, range: cooldown and damage per second of an
                 active skill held at that rank and the size of its hit area; skill_model.py fits the
                 active rows of the skills sheet to them

Run:        python tools/balance/model.py              (writes the enemies, waves, wave_rewards and skills sheets)
Dry run:    python tools/balance/model.py --dry-run    (prints the report, writes nothing)
Then run generate.py to write the .tres files.
"""

from __future__ import annotations

import argparse
from contextlib import closing
from dataclasses import dataclass, field
from itertools import accumulate
import math
from pathlib import Path
import re
import shutil
import sys
import tempfile

import openpyxl

import generate
import skill_model

ROOT = Path(__file__).resolve().parents[2]
REWARD_CONFIG = ROOT / "data" / "config" / "reward_config.tres"
BOSS_DIR = ROOT / "data" / "bosses"
# Boss of each boss wave, in turn: the first boss wave has the first one.
BOSS_ROTATION = ("bulwark", "skeletal_centipede")
# BossData.xp_value when the boss file does not set it.
# Single-hit damage fields each boss uses; stomp chain and combo slam deal at most stomp_damage.
BOSS_HIT_FIELDS = {
    "bulwark": ("stomp_damage", "normal_attack_damage", "combo_slash_damage", "combo_stab_damage"),
    "skeletal_centipede": ("la_damage", "la3_damage", "combo_hit_damage", "combo_finisher_damage",
                           "roll_damage", "charge_roll_damage"),
}
BOSS_SCRIPTS = (ROOT / "common" / "boss_data.gd", ROOT / "common" / "centipede_boss_data.gd")


# --------------------------------------------------------------------------- targets


@dataclass
class GroupRow:
    group: str
    hp_factor: float
    damage_cap_pct: float
    blows: float
    siege: float
    boss_siege: float


@dataclass
class RosterRow:
    wave_from: int
    wave_to: int
    enemy_id: str
    first_wave: int


@dataclass
class Targets:
    values: dict[str, float] = field(default_factory=dict)
    level_end: list[int] = field(default_factory=list)  # index w - 1 holds wave w
    budget: list[int] = field(default_factory=list)  # spawn cost of the units of each wave, boss left out
    xp: list[int] = field(default_factory=list)  # XP the average player earns in each wave
    gold: list[int] = field(default_factory=list)  # and the gold, with or without a boss
    groups: dict[str, GroupRow] = field(default_factory=dict)
    roster: list[RosterRow] = field(default_factory=list)
    units: dict[int, dict[str, int]] = field(default_factory=dict)  # wave -> its WaveScript counts, where they are set by hand
    boss_tune: dict[int, float] = field(default_factory=dict)  # boss wave -> hp_tune
    boss_dmg_tune: dict[int, float] = field(default_factory=dict)  # boss wave -> dmg_tune
    boss_hit_cap: dict[int, float] = field(default_factory=dict)  # boss wave -> max_hit_pct
    boss_hero_hp: dict[int, int] = field(default_factory=dict)  # boss wave -> measured commander max health
    boss_hit_rate: dict[int, float] = field(default_factory=dict)  # boss wave -> measured plain hits a second on the boss

    def hp_tune(self, wave: int) -> float:
        return self.boss_tune.get(wave, 1.0)

    def hit_rate(self, wave: int) -> float:
        """That of the nearest measured wave when this one has none."""
        if not self.boss_hit_rate:
            raise generate.BalanceError("target_boss: hit_rate is empty on every wave")
        return self.boss_hit_rate[min(self.boss_hit_rate, key=lambda known: (abs(known - wave), known))]

    @property
    def centers(self) -> dict[str, float]:
        return {group: self.values[f"group_center_{group}"] for group in ("C", "B", "A")}


def _rows(book, name: str) -> list[dict]:
    sheet = book[name]
    rows = list(sheet.iter_rows(values_only=True))
    header = [str(cell).strip() for cell in rows[0]]
    return [dict(zip(header, row)) for row in rows[1:] if any(cell is not None for cell in row)]


def read_targets(book) -> Targets:
    """Reads the target sheets of an open workbook."""
    targets = Targets()
    targets.values = {str(row["key"]): float(row["value"]) for row in _rows(book, "targets")}
    levels = sorted(_rows(book, "target_levels"), key=lambda row: int(row["wave"]))
    targets.level_end = [int(row["level_end"]) for row in levels]
    targets.budget = [int(row["budget"]) for row in levels]
    targets.xp = [int(row["xp"]) for row in levels]
    targets.gold = [int(row["gold"]) for row in levels]
    targets.groups = {
        str(row["enemy_id"]): GroupRow(str(row["group"]), float(row["hp_factor"]), float(row["damage_cap_pct"]),
                                       float(row["blows"]), float(row["siege"]), float(row["boss_siege"]))
        for row in _rows(book, "target_groups")
    }
    targets.roster = [
        RosterRow(int(row["wave_from"]), int(row["wave_to"]), str(row["enemy_id"]), int(row["first_wave"]))
        for row in _rows(book, "target_roster")
    ]
    if "target_units" in book.sheetnames:
        for row in _rows(book, "target_units"):
            targets.units.setdefault(int(row["wave"]), {})[str(row["enemy_id"])] = int(row["count"])
    if "target_boss" in book.sheetnames:
        rows = _rows(book, "target_boss")
        targets.boss_tune = {int(row["wave"]): float(row["hp_tune"]) for row in rows}
        targets.boss_dmg_tune = {int(row["wave"]): float(row["dmg_tune"]) for row in rows
                                 if row.get("dmg_tune") is not None}
        targets.boss_hit_cap = {int(row["wave"]): float(row["max_hit_pct"]) for row in rows
                                if row.get("max_hit_pct") is not None}
        targets.boss_hero_hp = {int(row["wave"]): int(row["commander_hp"]) for row in rows
                                if row.get("commander_hp") is not None}
        targets.boss_hit_rate = {int(row["wave"]): float(row["hit_rate"]) for row in rows
                                 if row.get("hit_rate") is not None}
    return targets


def read_stats(book) -> dict[str, float]:
    """The key/value rows of the character sheet."""
    return {str(row["key"]): row["value"] for row in _rows(book, "character")}


def level_start(targets: Targets, wave: int) -> int:
    """Commander level when the wave starts: the end level of the wave before, 0 for wave 1."""
    return targets.level_end[wave - 2] if wave >= 2 else 0


# --------------------------------------------------------------------------- commander


def attack_at(level: int, stats: dict) -> float:
    """The commander's Attack at this level, the damage of one plain sword hit (100%)."""
    return float(stats["attack"]) * (1.0 + float(stats["damage_growth_per_level"]) * level)


def hero_hp(level: int, stats: dict) -> int:
    """Commander max health at this level, as CharacterStats.get_level_hp_bonus works it out."""
    base = int(stats["commander_max_hp"])
    target = int(stats["hp_growth_target"])
    if level <= 0 or base <= 0 or target <= 0:
        return base
    target_level = max(1, int(stats["hp_growth_target_level"]))
    raw = base * (target / base) ** (min(level, target_level) / target_level)
    raw += int(stats["hp_growth_after_target"]) * max(0, level - target_level)
    round_to = max(1, int(stats["hp_growth_round_to"]))
    # Godot roundi rounds half away from zero; Python round() would round half to even.
    return int(math.floor(raw / round_to + 0.5)) * round_to


def combo_units(hits: int, stats: dict) -> float:
    """Total damage of the first `hits` hits of the combo, in plain hits (hit 3 of each combo is stronger)."""
    parts = [float(stats[f"attack_pct_hit{n}"]) / 100.0 for n in (1, 2, 3)]
    return sum(parts[index % 3] for index in range(hits))


def hits_to_kill(hp: float, hit_damage: float, stats: dict) -> int:
    """Fewest combo hits whose damage reaches hp."""
    hits = 0
    while combo_units(hits, stats) * hit_damage < hp - 1e-9:
        hits += 1
    return hits


# --------------------------------------------------------------------------- enemies


def enemy_base_hp(enemy_id: str, targets: Targets, stats: dict) -> int:
    """Base health: the group centre in plain hits at level 0, times the unit's place in its group."""
    row = targets.groups[enemy_id]
    value = targets.centers[row.group] * row.hp_factor * attack_at(0, stats)
    return int(math.floor(value + 0.5))


def enemy_damage(cap_pct: float, targets: Targets, stats: dict, group: str | None = None) -> int:
    """Damage of one hit at multiplier 1: a share of the cap, rounded down so it never goes over. The
    share is damage_fill_<group> when the targets sheet has it, damage_fill otherwise."""
    fill = targets.values.get(f"damage_fill_{group}", targets.values["damage_fill"]) if group else targets.values["damage_fill"]
    return int(math.floor(cap_pct * fill * hero_hp(0, stats) + 1e-9))


def hp_mult(targets: Targets, wave: int, stats: dict) -> float:
    """Unit health multiplier of the wave: follows the sword so the hit counts stay the same."""
    return round(attack_at(level_start(targets, wave), stats) / attack_at(0, stats), 4)


def damage_scale(targets: Targets, wave: int) -> float:
    """Softening of unit damage in the waves damage_scale_from..damage_scale_to, and a second one in
    damage_scale2_from..damage_scale2_to that replaces it there; 1 elsewhere and when the targets
    sheet has no such rows."""
    for suffix in ("2", ""):
        low = targets.values.get(f"damage_scale{suffix}_from")
        high = targets.values.get(f"damage_scale{suffix}_to")
        if low is not None and high is not None and low <= wave <= high:
            return targets.values.get(f"damage_scale{suffix}", 1.0)
    return 1.0


def late_damage(targets: Targets, wave: int, target: str) -> float:
    """Factor on unit damage from late_damage_from on, late_damage_commander or late_damage_fortress. Unlike
    damage_scale it may take a wave below the one before it. 1 when the targets sheet has no such rows."""
    start = targets.values.get("late_damage_from")
    return targets.values.get(f"late_damage_{target}", 1.0) if start is not None and wave >= start else 1.0


def structure_dmg_mult(targets: Targets, wave: int) -> float:
    """Unit damage multiplier on the Fortress and the towers: _structure_curve softened by late_damage. Past
    structure_slow_from it climbs only structure_slow_share as fast; as before without that row."""
    value = _structure_curve(targets, wave) * late_damage(targets, wave, "fortress")
    start = targets.values.get("structure_slow_from")
    if start is not None and wave > start:
        reached = structure_dmg_mult(targets, int(start))
        value = reached + (value - reached) * targets.values.get("structure_slow_share", 1.0)
    return round(value, 4)


def _structure_curve(targets: Targets, wave: int) -> float:
    """The curve on structures: one of its own, so the walls do not
    take the climb that follows the commander's health. damage_scale softens it like the commander's."""
    x = wave - 1
    curve = 1.0 + targets.values["structure_dmg_linear"] * x + targets.values["structure_dmg_quadratic"] * x * x
    value = round(curve * damage_scale(targets, wave), 4)
    # The softening never takes a wave below the one before it.
    return max(value, _structure_curve(targets, wave - 1)) if wave > 1 and damage_scale(targets, wave) != 1.0 else value


def dmg_mult(targets: Targets, wave: int, stats: dict) -> float:
    """Unit damage multiplier of the wave: _dmg_curve softened by late_damage."""
    return round(_dmg_curve(targets, wave, stats) * late_damage(targets, wave, "commander"), 4)


def _dmg_curve(targets: Targets, wave: int, stats: dict) -> float:
    """The curve on the commander: follows the commander's health so the share stays the same,
    softened by damage_scale in its waves."""
    value = round(hero_hp(level_start(targets, wave), stats) / hero_hp(0, stats) * damage_scale(targets, wave), 4)
    # The softening never takes a wave below the one before it.
    return max(value, _dmg_curve(targets, wave - 1, stats)) if wave > 1 and damage_scale(targets, wave) != 1.0 else value


# --------------------------------------------------------------------------- reward cards


_PACKED_RE = r"^{name} = Packed(?:Int32|Float32)Array\(([^)]*)\)"


def _numbers(text: str) -> list[float]:
    values = [float(part) for part in text.split(",") if part.strip()]
    return [int(value) if value.is_integer() else value for value in values]


def read_reward_config(path: Path) -> dict[str, list]:
    """Rarity odds, card prices and reroll prices from reward_config.tres."""
    text = Path(path).read_text(encoding="utf-8")
    result: dict[str, list] = {}
    for name in ("rarity_levels", "card_prices", "skill_card_prices", "reroll_levels", "reroll_prices"):
        match = re.search(_PACKED_RE.format(name=name), text, re.M)
        if match is None:
            raise ValueError(f"{path}: {name} is missing")
        result[name] = _numbers(match.group(1))
    weights = re.search(r"^rarity_weights = .*$", text, re.M)
    if weights is None:
        raise ValueError(f"{path}: rarity_weights is missing")
    result["rarity_weights"] = [_numbers(row) for row in re.findall(r"PackedFloat32Array\(([^)]*)\)", weights.group(0))]
    return result


def _row_at(levels: list, level: int) -> int:
    """Index of the last row whose level is not above `level`, as RewardConfig._row_at."""
    row = -1
    for index, start in enumerate(levels):
        if level >= start:
            row = index
    return max(row, 0)


def card_price_expected(reward: dict, level: int) -> float:
    """Average price of an offered active or passive skill card at this level, from the rarity odds."""
    odds = reward["rarity_weights"][_row_at(reward["rarity_levels"], level)]
    total = sum(odds)
    return sum(weight / total * price for weight, price in zip(odds, reward["skill_card_prices"]))


# --------------------------------------------------------------------------- game numbers


def count_mult(root: Path = ROOT) -> float:
    """ScaleConfig.enemy_count_mult: the value of scale_config.tres, the script's own when it keeps it."""
    text = (root / "data" / "config" / "scale_config.tres").read_text(encoding="utf-8")
    found = re.search(r"^enemy_count_mult = ([\d.]+)", text, re.M)
    return float(found.group(1) if found else generate.parse_exports(ROOT / "common" / "scale_config.gd")["enemy_count_mult"][1])


def fortress_hp(root: Path = ROOT) -> float:
    """FortressStats.max_hp: the value of fortress_stats.tres, the script's own when it keeps it."""
    text = (root / "data" / "config" / "fortress_stats.tres").read_text(encoding="utf-8")
    found = re.search(r"^max_hp = (\d+)", text, re.M)
    return float(found.group(1) if found else generate.parse_exports(ROOT / "common" / "fortress_stats.gd")["max_hp"][1])


def game_numbers() -> dict[str, float]:
    """The GameConfig numbers the model and the checker read."""
    return {
        "xp_commander_pct": generate.config_number("xp_commander_pct", "float"),
        "xp_tower_only_pct": generate.config_number("xp_tower_only_pct", "float"),
        "tower_last_hit_gold_pct": generate.config_number("tower_last_hit_gold_pct", "float"),
        "boss_gold_base": generate.config_number("boss_gold_base", "int"),
        "mid_boss_first_wave": generate.config_number("mid_boss_first_wave", "int"),
        "mid_boss_last_wave": generate.config_number("mid_boss_last_wave", "int"),
        "wave_max_units": generate.config_number("wave_max_units", "int"),
        "enemy_count_mult": count_mult(),
        "fortress_hp": fortress_hp(),
        "wave_max_enemy_types": generate.config_number("wave_max_enemy_types", "int"),
        "boss_escort_count": generate.config_number("boss_escort_count", "int"),
        "boss_group_size": generate.config_number("boss_group_size", "int"),
        "boss_group_interval": generate.config_number("boss_group_interval", "float"),
        "boss_escort_ignore_max": generate.config_number("boss_escort_ignore_max", "int"),
        "boss_gold_share": generate.config_number("boss_gold_share", "float"),
        "victory_wave": generate.config_number("victory_wave", "int"),
        "cycle_trickle_interval": generate.config_number("cycle_trickle_interval", "float"),
        "cycle_trickle_chance": generate.config_number("cycle_trickle_chance", "float", zero_ok=True),
    }


def boss_waves(config: dict) -> list[int]:
    """Waves a boss can come on (BossSchedule): any of the mid-run ones, drawn for each run, and the last."""
    return [*range(int(config["mid_boss_first_wave"]), int(config["mid_boss_last_wave"]) + 1), int(config["victory_wave"])]


def sent_units(counts, config: dict) -> int:
    """Units the game sends for these WaveScript counts, as WaveManager._scripted_units grows them."""
    mult = float(config["enemy_count_mult"])
    return sum(max(int(n), int(math.floor(n * mult + 0.5))) for n in counts)


def average_xp_factor(config: dict, targets: Targets) -> float:
    """XP share of the average player: the commander hits part of the kills, towers the rest."""
    share = targets.values["kill_share_commander"]
    return share * config["xp_commander_pct"] + (1.0 - share) * config["xp_tower_only_pct"]


def average_gold_factor(config: dict, targets: Targets) -> float:
    """Gold share of the average player: a commander last hit pays in full, a tower one pays its part."""
    share = targets.values["kill_share_commander"]
    return share * 1.0 + (1.0 - share) * config["tower_last_hit_gold_pct"]


# --------------------------------------------------------------------------- waves


def enemy_stats(targets: Targets, stats: dict, enemies: dict[str, dict]) -> dict[str, dict]:
    """New health and damage of every unit with a target_groups row. Damage fields a unit does not use
    (an exploding unit with no sword hit, a unit that never explodes or charges) stay as they are."""
    result: dict[str, dict] = {}
    for enemy_id, row in targets.groups.items():
        current = enemies[enemy_id]
        damage = enemy_damage(row.damage_cap_pct, targets, stats, row.group)
        values = {"base_hp": enemy_base_hp(enemy_id, targets, stats)}
        if int(current["base_damage"]) > 0:
            values["base_damage"] = damage
        if current["explode_on_contact"] or current["explode_on_death"]:
            values["explode_damage"] = damage
        if current["is_charger"]:
            values["impact_damage"] = damage
        result[enemy_id] = values
    return result


def _pick_types(targets: Targets, wave: int, config: dict) -> tuple[list[str], list[str]]:
    """New types of the wave and the other types it uses, turning through the block's roster."""
    block = [r for r in targets.roster if r.wave_from <= wave <= r.wave_to]
    available = [r for r in block if r.first_wave == 0 or r.first_wave <= wave]
    new = [r.enemy_id for r in available if r.first_wave == wave]
    others = [r.enemy_id for r in available if r.first_wave != wave]
    slots = int(config["wave_max_enemy_types"]) - len(new)
    take = max(0, min(len(others), slots))
    if take == 0:
        return new, []
    start = (wave - block[0].wave_from) * take
    return new, [others[(start + i) % len(others)] for i in range(take)]


def _counts(targets: Targets, wave: int, new: list[str], others: list[str], cost: dict[str, int],
            config: dict) -> dict[str, int]:
    """Unit counts that spend the wave's budget: a few of each new type, the rest shared evenly. A wave the
    game would send more than wave_max_units of trades its cheap units for fewer strong ones."""
    budget = targets.budget[wave - 1]
    if not others:
        share = budget / len(new)
        counts = {e: max(1, int(share // cost[e])) for e in new}
        chosen = new
    else:
        counts = {e: int(targets.values["new_type_count"]) for e in new}
        left = budget - sum(cost[e] * n for e, n in counts.items())
        share = left / len(others)
        for e in others:
            counts[e] = max(1, int(share // cost[e]))
        chosen = others
    left = budget - sum(cost[e] * n for e, n in counts.items())
    by_cost = sorted(chosen, key=lambda e: (cost[e], chosen.index(e)))
    while left >= cost[by_cost[0]]:
        for e in by_cost:
            if cost[e] <= left:
                counts[e] += 1
                left -= cost[e]
    return fit_units(counts, budget, cost, config)


def fit_units(counts: dict[str, int], budget: int, cost: dict[str, int], config: dict,
              limits: dict[str, int] | None = None) -> dict[str, int]:
    """Cuts a wave to wave_max_units, cheap units first, then spends what that freed on the wave's stronger types,
    the one with the least spent on it first. Two of every type stay, so the wave keeps its mix; limits holds the
    types that may not grow past a count."""
    limits = limits or {}
    counts = dict(counts)
    most = int(config["wave_max_units"])
    while sent_units(counts.values(), config) > most:
        spare = [e for e, n in counts.items() if n > 2] or [e for e, n in counts.items() if n > 1]
        counts[min(spare, key=lambda e: (cost[e], -counts[e]))] -= 1
    while True:
        left = budget - sum(cost[e] * n for e, n in counts.items())
        best = None
        for low in (e for e, n in counts.items() if n > 2):
            for high in (e for e in counts if cost[low] < cost[e] <= cost[low] + left
                         and counts[e] < limits.get(e, budget)):
                trial = {**counts, low: counts[low] - 1, high: counts[high] + 1}
                key = (cost[low], trial[high] * cost[high])
                if sent_units(trial.values(), config) <= most and (best is None or key < best[0]):
                    best = (key, trial)
        if best is None:
            return counts
        counts = best[1]


def build_wave_rows(targets: Targets, stats: dict, base_waves: list[dict], enemies: dict[str, dict],
                    config: dict) -> list[dict]:
    """Rows of the waves sheet, the units of a wave without a boss: a boss wave picks its escorts
    out of them (escorts) and pays about the same (WaveManager). Spawn duration and speed come from the current sheet.
    A wave with target_units rows takes those counts as they are, the others spend their budget."""
    timing = {}
    for row in base_waves:
        timing.setdefault(int(row["wave"]), (row["spawn_duration"], row["speed_mult"]))
    cost = {e: int(d["spawn_cost"]) for e, d in enemies.items()}
    rows: list[dict] = []
    for wave in range(1, len(targets.level_end) + 1):
        if wave in targets.units:
            counts = targets.units[wave]
        else:
            new, others = _pick_types(targets, wave, config)
            made = _counts(targets, wave, new, others, cost, config)
            counts = {enemy_id: made.get(enemy_id, 0) for enemy_id in new + others}
        duration, speed = timing[wave]
        common = {"spawn_duration": duration, "hp_mult": hp_mult(targets, wave, stats),
                  "dmg_mult": dmg_mult(targets, wave, stats), "speed_mult": speed,
                  "structure_dmg_mult": structure_dmg_mult(targets, wave), "gold_share": 1, "xp_share": 1}
        for enemy_id, count in counts.items():
            if count > 0:
                rows.append({"wave": wave, "enemy_id": enemy_id, "count": count, "is_escort": False, **common})
    return rows


# --------------------------------------------------------------------------- XP and gold


def xp_to_level(level: int, stats: dict) -> int:
    return int(stats["xp_base"]) + int(stats["xp_step"]) * (max(1, level) - 1)


def xp_total(level: int, stats: dict) -> int:
    """XP from level 0 to `level`."""
    return sum(xp_to_level(n, stats) for n in range(1, level + 1))


def level_of(xp: float, stats: dict, cap: int) -> int:
    level = 0
    while level < cap and xp + 1e-6 >= xp_total(level + 1, stats):
        level += 1
    return level


def xp_targets(targets: Targets) -> list[float]:
    """XP the average player should hold at the end of each wave."""
    return [float(total) for total in accumulate(targets.xp)]


def stream_factor(rows: list[dict], config: dict) -> float:
    """Units of a normal wave counting the cycle's background stream: while its flag runs the game
    adds one unit of the flag's own mix every cycle_trickle_interval seconds, but only on a
    cycle_trickle_chance share of the flags, so the average flag gets that share of the stream. The
    flag is taken to run for its spawn duration."""
    if not rows:
        return 1.0
    count = sum(int(row["count"]) for row in rows)
    duration = float(rows[0].get("spawn_duration") or 0.0)
    interval = float(config.get("cycle_trickle_interval") or 0.0)
    chance = min(max(float(config.get("cycle_trickle_chance", 1.0)), 0.0), 1.0)
    if count <= 0 or interval <= 0.0 or chance <= 0.0:
        return 1.0
    return 1.0 + chance * duration / interval / count


def _base_xp(rows: list[dict], enemies: dict, config: dict) -> float:
    return sum(int(enemies[row["enemy_id"]]["xp_value"]) * row["count"] * float(row.get("xp_share") or 1)
               for row in rows) * stream_factor(rows, config)


def _base_gold(rows: list[dict], enemies: dict, config: dict, targets: Targets) -> float:
    total = sum(int(enemies[row["enemy_id"]]["gold_reward"]) * row["count"] * float(row.get("gold_share") or 1) for row in rows)
    return total * average_gold_factor(config, targets) * stream_factor(rows, config)


def _ceil4(value: float) -> float:
    """Rounded up to 4 decimals, so a rounded multiplier never pays less than the target."""
    return math.ceil(value * 10000 - 1e-6) / 10000


def gold_band(targets: Targets, wave: int) -> tuple[float, float]:
    """The gold of the wave, give or take gold_tolerance of it."""
    gold, tolerance = targets.gold[wave - 1], targets.values["gold_tolerance"]
    return gold * (1.0 - tolerance), gold * (1.0 + tolerance)


# --------------------------------------------------------------------------- run


@dataclass
class Run:
    """Everything one model run reads or writes."""
    targets: Targets
    stats: dict
    enemies: dict[str, dict]
    wave_rows: list[dict]
    xp_mult: list[float]
    gold_mult: list[float]
    reward: dict
    config: dict
    bosses: dict[str, tuple[int, int]] = field(default_factory=dict)  # boss id -> armor_hp, core_hp
    boss_hits: dict[str, int] = field(default_factory=dict)  # boss id -> strongest hit before scaling

    def rows_of(self, wave: int) -> list[dict]:
        return [row for row in self.wave_rows if row["wave"] == wave]


def wave_xp(run: Run, wave: int, factor: float) -> float:
    return _base_xp(run.rows_of(wave), run.enemies, run.config) * run.xp_mult[wave - 1] * factor


def wave_gold(run: Run, wave: int) -> float:
    return _base_gold(run.rows_of(wave), run.enemies, run.config, run.targets) * run.gold_mult[wave - 1]


def simulate_levels(run: Run, factor: float, cap: int) -> list[int]:
    """Commander level at the end of each wave for a player who earns `factor` of every kill's XP."""
    levels, xp = [], 0.0
    for wave in range(1, len(run.targets.level_end) + 1):
        xp += wave_xp(run, wave, factor)
        levels.append(level_of(xp, run.stats, cap))
    return levels


def _sheet_dicts(sheet) -> list[dict]:
    rows = list(sheet.iter_rows(values_only=True))
    header = [str(cell).strip() for cell in rows[0]]
    return [dict(zip(header, row)) for row in rows[1:] if any(cell is not None for cell in row)]


def load_run(book_path: Path) -> Run:
    """Reads a workbook the model already wrote."""
    with closing(openpyxl.load_workbook(book_path, data_only=True)) as book:
        targets = read_targets(book)
        stats = read_stats(book)
        enemies = {str(row["enemy_id"]): row for row in _sheet_dicts(book["enemies"])}
        wave_rows = _sheet_dicts(book["waves"])
        rewards = sorted(_sheet_dicts(book["wave_rewards"]), key=lambda row: int(row["wave"]))
    return Run(targets, stats, enemies, wave_rows,
               [float(row["xp_mult"]) for row in rewards], [float(row["gold_mult"]) for row in rewards],
               read_reward_config(REWARD_CONFIG), game_numbers(),
               {boss: boss_parts(boss) for boss in BOSS_ROTATION},
               {boss: boss_strongest_hit(boss) for boss in BOSS_ROTATION})


def _write_column(sheet, key_column: str, values: dict, columns: list[str]) -> None:
    header = [cell.value for cell in sheet[1]]
    key_index = header.index(key_column) + 1
    for row in range(2, sheet.max_row + 1):
        key = sheet.cell(row, key_index).value
        if key not in values:
            continue
        for column in columns:
            if column in values[key]:
                sheet.cell(row, header.index(column) + 1, values[key][column])


def _write_rows(sheet, rows: list[dict]) -> None:
    header = [cell.value for cell in sheet[1]]
    if sheet.max_row > 1:
        sheet.delete_rows(2, sheet.max_row - 1)
    for row in rows:
        sheet.append([row[column] for column in header])


def apply_model(book_path: Path) -> list[str]:
    """Writes the enemies, waves, wave_rewards and skills sheets of the workbook and returns the report."""
    config = game_numbers()
    reward = read_reward_config(REWARD_CONFIG)
    book = openpyxl.load_workbook(book_path)
    try:
        targets = read_targets(book)
        stats = read_stats(book)
        enemies = {str(row["enemy_id"]): row for row in _sheet_dicts(book["enemies"])}
        new_stats = enemy_stats(targets, stats, enemies)
        for enemy_id, values in new_stats.items():
            enemies[enemy_id].update(values)
        rows = build_wave_rows(targets, stats, _sheet_dicts(book["waves"]), enemies, config)
        paid = {int(row["wave"]): row for row in _sheet_dicts(book["wave_rewards"])}
        factor = average_xp_factor(config, targets)
        xp_mult, gold_mult, report = [], [], []
        for wave in range(1, len(targets.level_end) + 1):
            wave_rows = [row for row in rows if row["wave"] == wave]
            xp, gold = targets.xp[wave - 1], targets.gold[wave - 1]
            xp_needed = xp / (_base_xp(wave_rows, enemies, config) * factor)
            gold_needed = gold / _base_gold(wave_rows, enemies, config, targets)
            if wave in targets.units:
                # Every map reads the wave_rewards rows, so they stay: the wave's own units pay less or more instead.
                xp_mult.append(float(paid[wave]["xp_mult"]))
                gold_mult.append(float(paid[wave]["gold_mult"]))
                share = {"xp_share": _ceil4(xp_needed / xp_mult[-1]), "gold_share": _ceil4(gold_needed / gold_mult[-1])}
                for row in wave_rows:
                    row.update(share)
            else:
                xp_mult.append(_ceil4(xp_needed))
                gold_mult.append(_ceil4(gold_needed))
            units = ", ".join(f"{row['enemy_id']} x{row['count']}" for row in wave_rows)
            report.append(f"wave {wave:2}: level {level_start(targets, wave)}->{targets.level_end[wave - 1]}, "
                          f"xp {xp} (mult {xp_mult[-1]}), gold {gold} (mult {gold_mult[-1]}, "
                          f"{gold / card_price_expected(reward, level_start(targets, wave)):.1f} skill cards), {units}")
        _write_column(book["enemies"], "enemy_id", new_stats, ["base_hp", "base_damage", "explode_damage", "impact_damage"])
        _write_rows(book["waves"], rows)
        rewards = {w: {"xp_mult": xp_mult[w - 1], "gold_mult": gold_mult[w - 1]} for w in range(1, len(xp_mult) + 1)}
        _write_column(book["wave_rewards"], "wave", rewards, ["xp_mult", "gold_mult"])
        if "target_skills" in book.sheetnames:
            report += skill_model.apply(book, skill_model.read_reward_tiers(REWARD_CONFIG)[0])
        book.save(book_path)
    finally:
        book.close()
    return report


# --------------------------------------------------------------------------- difficulty


def difficulty_points(targets: Targets, seconds: float, health: float, fortress: float) -> float:
    """The index both the model and the bot report use: points for the seconds a wave lasts, for the health bars it
    takes off the commander and for the share of the Fortress its units take. 100 is about an average wave."""
    values = targets.values
    return (values["difficulty_second"] * seconds + values["difficulty_health"] * health
            + values["difficulty_fortress"] * fortress)


@dataclass
class Load:
    """What units ask of the player: plain sword hits, commander health bars, Fortress health bars."""
    hits: float = 0.0
    health: float = 0.0
    fortress: float = 0.0
    sent: float = 0.0


def escorts(run: Run, wave: int) -> dict[str, float]:
    """Units of each type the wave sends with a boss, as WaveManager._escorts_of picks them: without the types with the
    fewest units past the type limit, at most boss_escort_ignore_max of a type that walks past the commander, and the
    others in the wave's mix up to boss_escort_count or what the wave sends without a boss."""
    config = run.config
    counts = {row["enemy_id"]: sent_units([row["count"]], config) for row in run.rows_of(wave)}
    room = min(config["boss_escort_count"], config["wave_max_units"], sum(counts.values()))
    kept = sorted(counts, key=counts.get, reverse=True)[:max(1, int(config["wave_max_enemy_types"]) - 1)]
    passing = {enemy: min(counts[enemy], config["boss_escort_ignore_max"]) for enemy in kept if run.enemies[enemy]["ignores_hero"]}
    facing = {enemy: counts[enemy] for enemy in kept if enemy not in passing}
    if not facing:
        return {enemy: counts[enemy] * room / sum(counts[e] for e in kept) for enemy in kept}
    share = max(0.0, room - sum(passing.values())) / sum(facing.values())
    return {**passing, **{enemy: count * share for enemy, count in facing.items()}}


def wave_load(run: Run, wave: int, boss: bool = False) -> Load:
    """The load of the units a wave sends: the hits that put them down, a second life counted, and the blows they
    land before that (target_groups). With a boss, of its escorts."""
    level, load = level_start(run.targets, wave), Load()
    beside = escorts(run, wave) if boss else {}
    for row in run.rows_of(wave):
        data, group = run.enemies[row["enemy_id"]], run.targets.groups[row["enemy_id"]]
        count = beside.get(row["enemy_id"], 0) if boss else sent_units([row["count"]], run.config)
        damage = max(float(data["base_damage"]), float(data["explode_damage"]))
        lives = 1.0 + float(data["revive_count"]) * float(data["revive_hp_pct"])
        load.sent += count
        load.hits += count * float(data["base_hp"]) * float(row["hp_mult"]) / attack_at(level, run.stats) * lives
        load.health += count * damage * float(row["dmg_mult"]) / hero_hp(level, run.stats) * group.blows
        load.fortress += (count * damage * float(data["structure_damage_mult"]) * float(row["structure_dmg_mult"])
                          / run.config["fortress_hp"] * (group.boss_siege if boss else group.siege))
    return load


def difficulty(run: Run, wave: int) -> float:
    """Difficulty of a wave without a boss. wave_seconds and wave_seconds_hit were fitted on bot runs: the walk in
    and the seconds each plain hit adds."""
    values, load = run.targets.values, wave_load(run, wave)
    return difficulty_points(run.targets, values["wave_seconds"] + values["wave_seconds_hit"] * load.hits,
                             load.health, load.fortress)


def boss_difficulty(run: Run, wave: int, hp_scale: float, dmg_scale: float) -> float:
    """Difficulty of the same wave drawn as a boss wave: it lasts as long as its boss does, at the hits a second the
    target_boss sheet measured there, and the escorts that come out in that time land their blows too."""
    values, config, load = run.targets.values, run.config, wave_load(run, wave, True)
    level = level_start(run.targets, wave)
    seconds = boss_health(run, wave, hp_scale) / attack_at(level, run.stats) / run.targets.hit_rate(wave)
    blow = boss_hit(run, wave, dmg_scale) / hero_hp(level, run.stats)
    # One group with the boss and one every interval after it: half a group more than seconds / interval on average.
    groups = 0.5 + seconds / config["boss_group_interval"]
    met = min(load.sent, groups * config["boss_group_size"]) / load.sent if load.sent else 0.0
    return difficulty_points(run.targets, seconds, values["boss_blows_second"] * seconds * blow + met * load.health,
                             values["boss_siege"] + met * load.fortress)


def curve_misses(name: str, values: list[float], swing: float, by_hand=()) -> list[str]:
    """Where a per-wave curve breaks its shape: a wave more than `swing` below the one before, or three waves that
    do not beat the three before them. The waves in by_hand are filled the way they are on purpose: they are not held to it."""
    misses = []
    for wave in range(2, len(values) + 1):
        before, now = values[wave - 2], values[wave - 1]
        if wave not in by_hand and now < before * (1.0 - swing) - 1e-6:
            misses.append(f"wave {wave}: {name} {now:.0f} is {1.0 - now / before:.0%} below the wave before ({before:.0f}), "
                          f"at most {swing:.0%}")
    # Whole blocks only: a run that stopped in the middle of one has nothing to compare there.
    blocks = [sum(values[start:start + 3]) for start in range(0, len(values) - 2, 3)]
    for index in range(1, len(blocks)):
        if not any(wave in by_hand for wave in range(index * 3 + 1, index * 3 + 4)) and blocks[index] <= blocks[index - 1]:
            misses.append(f"waves {index * 3 + 1}-{index * 3 + 3}: {name} {blocks[index]:.0f} does not beat the three "
                          f"waves before ({blocks[index - 1]:.0f})")
    return misses


def difficulty_line(run: Run, hp_scales: list[float] | None = None, dmg_scales: list[float] | None = None) -> list[float]:
    """Difficulty of every wave of a run with no boss before the last one; the scales the model works out when none are given."""
    last = len(run.targets.level_end)
    hp_scales, dmg_scales = hp_scales or boss_hp_scale(run), dmg_scales or boss_dmg_scale(run)
    return [difficulty(run, wave) for wave in range(1, last)] + [
        boss_difficulty(run, last, hp_scales[last - 1], dmg_scales[last - 1])]


def difficulty_misses(run: Run, hp_scales: list[float], dmg_scales: list[float]) -> list[str]:
    """curve_misses of that line, then with a boss on each wave that may draw one. A boss wave is only held to
    boss_swing_max, and the wave after it to boss_drop_max below it: which boss comes moves its difficulty more than the model can tell, so the bot decides there
    (wave_bot_export.py)."""
    plain = difficulty_line(run, hp_scales, dmg_scales)
    misses = curve_misses("difficulty", plain, run.targets.values["swing_max"], run.targets.units)
    swing = run.targets.values["boss_swing_max"]
    drop = run.targets.values.get("boss_drop_max", swing)
    for wave in boss_waves(run.config)[:-1]:
        boss = boss_difficulty(run, wave, hp_scales[wave - 1], dmg_scales[wave - 1])
        if wave not in run.targets.units and boss < plain[wave - 2] * (1.0 - swing):
            misses.append(f"wave {wave}: with a boss the difficulty {boss:.0f} is more than {swing:.0%} below the wave "
                          f"before ({plain[wave - 2]:.0f})")
        if wave + 1 not in run.targets.units and plain[wave] < boss * (1.0 - drop):
            misses.append(f"wave {wave}: with a boss the difficulty {boss:.0f} leaves the next wave ({plain[wave]:.0f}) "
                          f"more than {drop:.0%} below it")
    return misses


# --------------------------------------------------------------------------- bosses


def combo_cycle_seconds(stats: dict) -> float:
    """Game seconds of one three-hit combo, as commander.gd times it: hit 1 cut by combo_hit1_time_cut,
    hits 2 and 3 at attack_interval, then the lock after hit 3 before the next swing."""
    interval = float(stats["attack_interval"])
    return (interval - float(stats["combo_hit1_time_cut"])) + 2 * interval + float(stats["combo_hit3_attack_lock"])


def avg_boss_dps(level: int, targets: Targets, stats: dict) -> float:
    """Sword damage per second of the average player on a boss: plain combos, landing hit_uptime of the time."""
    return attack_at(level, stats) * combo_units(3, stats) / combo_cycle_seconds(stats) * targets.values["hit_uptime"]


def boss_parts(boss_id: str, boss_dir: Path = BOSS_DIR) -> tuple[int, int]:
    """armor_hp and core_hp of a boss file, BossData defaults when the file keeps them."""
    for path in sorted(Path(boss_dir).glob("*.tres")):
        text = path.read_text(encoding="utf-8")
        if re.search(r'^id = &"' + re.escape(boss_id) + '"', text, re.M) is None:
            continue
        armor = re.search(r"^armor_hp = (\d+)", text, re.M)
        core = re.search(r"^core_hp = (\d+)", text, re.M)
        return int(armor.group(1)) if armor else 1200, int(core.group(1)) if core else 900
    raise ValueError(f"{BOSS_DIR}: no boss with id {boss_id}")


def boss_strongest_hit(boss_id: str, boss_dir: Path = BOSS_DIR) -> int:
    """Largest single-hit damage of a boss before wave scaling, script defaults where the file keeps them."""
    defaults: dict[str, str] = {}
    for script in BOSS_SCRIPTS:
        defaults.update({name: value[1] for name, value in generate.parse_exports(script).items()})
    for path in sorted(Path(boss_dir).glob("*.tres")):
        text = path.read_text(encoding="utf-8")
        if re.search(r'^id = &"' + re.escape(boss_id) + '"', text, re.M) is None:
            continue
        hits = []
        for name in BOSS_HIT_FIELDS[boss_id]:
            found = re.search(r"^" + name + r" = (\d+)", text, re.M)
            hits.append(int(found.group(1)) if found else int(defaults[name]))
        return max(hits)
    raise ValueError(f"{BOSS_DIR}: no boss with id {boss_id}")


def _wave_value(run: Run, wave: int, column: str) -> float:
    return float(run.rows_of(wave)[0][column])


def boss_hit_cap(run: Run, wave: int) -> float | None:
    """Most damage the wave's boss may deal in one hit, None when target_boss sets no cap."""
    pct = run.targets.boss_hit_cap.get(wave)
    if pct is None:
        return None
    hero = run.targets.boss_hero_hp.get(wave) or hero_hp(level_start(run.targets, wave), run.stats)
    return pct * hero


def boss_hit(run: Run, wave: int, scale: float, boss: str | None = None) -> int:
    """Strongest hit of a boss on that wave, rounded as BossEnemy._scale_attack_damage does (no enrage). Without a
    name, the hardest hitting one: any of them may come."""
    raw = (run.boss_hits[boss] if boss else max(run.boss_hits.values())) * _wave_value(run, wave, "dmg_mult") * scale
    return max(1, int(math.floor(raw + 0.5)))


def boss_dmg_scale(run: Run) -> list[float]:
    """GameConfig.boss_dmg_scale: one factor per wave that brings the strongest hit of any boss down to max_hit_pct of
    the commander's health (1 where there is no cap or the hit is already under it), times the wave's dmg_tune."""
    result = []
    for wave in range(1, len(run.targets.level_end) + 1):
        cap = boss_hit_cap(run, wave)
        raw = max(run.boss_hits.values()) * _wave_value(run, wave, "dmg_mult")
        # The game rounds the hit, so aim at the whole number under the cap.
        scale = 1.0 if cap is None or raw <= math.floor(cap) else math.floor(math.floor(cap) / raw * 10000) / 10000
        tune = run.targets.boss_dmg_tune.get(wave, 1.0)
        result.append(math.floor(scale * tune * 10000 + 1e-6) / 10000)
    return result


def boss_health(run: Run, wave: int, scale: float, boss: str = BOSS_ROTATION[0]) -> int:
    """Armour plus core of a boss on that wave, rounded per part as BossData.get_scaled_hp does."""
    armor, core = run.bosses[boss]
    mult = _wave_value(run, wave, "hp_mult") * scale
    return max(1, int(math.floor(armor * mult + 0.5))) + max(1, int(math.floor(core * mult + 0.5)))


def boss_kill_seconds(run: Run, wave: int, scale: float, skill: float, boss: str = BOSS_ROTATION[0]) -> float:
    """Seconds a player with `skill` times the average sword output needs to put a boss of that wave down."""
    return boss_health(run, wave, scale, boss) / (avg_boss_dps(level_start(run.targets, wave), run.targets, run.stats) * skill)


def boss_hp_scale(run: Run) -> list[float]:
    """GameConfig.boss_hp_scale: one factor per wave so the average player needs boss_avg_seconds times the wave's
    hp_tune for the first boss of the rotation. The others fall that much sooner or later by their own size, on
    every wave alike, so one factor serves whichever boss comes. One more closes the list: past its end the game keeps
    the last factor, so that one is the endless bosses'."""
    armor, core = run.bosses[BOSS_ROTATION[0]]
    result = []
    for wave in range(1, len(run.targets.level_end) + 1):
        goal = avg_boss_dps(level_start(run.targets, wave), run.targets, run.stats) * run.targets.values["boss_avg_seconds"]
        result.append(round(goal * run.targets.hp_tune(wave) / ((armor + core) * _wave_value(run, wave, "hp_mult")), 4))
    return result + [run.targets.values["boss_hp_scale_endless"]]


def boss_report(run: Run) -> list[str]:
    """Lines for the hand-edited numbers: boss_hp_scale and boss_dmg_scale for GameConfig, the kill times and the
    strongest hit on each wave a boss can come on."""
    scales = boss_hp_scale(run)
    damage = boss_dmg_scale(run)
    lines = []
    for wave in range(1, len(run.targets.level_end) + 1):
        boss = (f", with a boss {boss_difficulty(run, wave, scales[wave - 1], damage[wave - 1]):.0f}"
                if wave in boss_waves(run.config) else "")
        lines.append(f"wave {wave:2}: difficulty {difficulty(run, wave):.0f}{boss}")
    lines += difficulty_misses(run, scales, damage)
    lines += [f"GameConfig.boss_hp_scale = {scales}", f"GameConfig.boss_dmg_scale = {damage}"]
    for wave in boss_waves(run.config):
        times = [boss_kill_seconds(run, wave, scales[wave - 1], skill) for skill in (1.25, 1.0, 0.63)]
        cap = boss_hit_cap(run, wave)
        lines.append(f"wave {wave:2}: health {boss_health(run, wave, scales[wave - 1])}, "
                     f"strong/average/weak {times[0]:.1f}/{times[1]:.1f}/{times[2]:.1f} s, "
                     f"strongest hit {boss_hit(run, wave, damage[wave - 1])}"
                     + (f" (cap {cap:.1f})" if cap is not None else ""))
    return lines


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="print the report and write nothing")
    args = parser.parse_args(argv)
    if args.dry_run:
        with tempfile.TemporaryDirectory() as folder:
            copy = Path(folder) / "balance.xlsx"
            shutil.copy(generate.XLSX, copy)
            report = apply_model(copy) + boss_report(load_run(copy))
    else:
        report = apply_model(generate.XLSX) + boss_report(load_run(generate.XLSX))
    print("\n".join(report))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
