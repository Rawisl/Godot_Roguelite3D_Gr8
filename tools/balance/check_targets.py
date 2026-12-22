#!/usr/bin/env python3
"""Checks the balance files of the game against the target sheets of balance/balance.xlsx.

Run from anywhere:  python tools/balance/check_targets.py   (exit 1 and one line per miss when a target is missed)

It reads what the game loads (the .tres files generate.py wrote, game_config.gd, reward_config.tres and the
level cap shop item), not the number sheets, so a hand edit that breaks a target shows up too.
"""

from __future__ import annotations

from contextlib import closing
from pathlib import Path
import re
import sys

import openpyxl

import generate
import model
import skill_model

NUMBER_RE = re.compile(r"-?\d+(?:\.\d+)?")


# --------------------------------------------------------------------------- reading


def _numbers(raw: str) -> list[float]:
    inner = raw[raw.find("(") + 1:raw.rfind(")")] if "(" in raw else raw.strip("[]")
    return [float(value) for value in NUMBER_RE.findall(inner)]


def _fields(path: Path) -> dict[str, str]:
    resource = generate.parse_tres(path)
    if resource is None:
        raise ValueError(f"{path}: cannot read")
    return resource.fields


def read_config(root: Path) -> dict:
    """GameConfig numbers and arrays the targets need."""
    exports = generate.parse_exports(root / "autoload" / "game_config.gd")
    config: dict = {}
    for name in ("xp_commander_pct", "xp_tower_only_pct", "tower_last_hit_gold_pct", "boss_gold_base",
                 "boss_wave_interval", "wave_max_enemy_types", "victory_wave", "cycle_trickle_interval",
                 "cycle_trickle_chance", "boss_escort_count"):
        config[name] = float(exports[name][1])
    for name in ("boss_hp_scale", "boss_dmg_scale", "gold_wave_points", "gold_mult_points"):
        config[name] = _numbers(exports[name][1])
    return config


def read_enemies(root: Path) -> dict[str, dict]:
    enemies = {}
    for path in sorted((root / "data" / "enemies").glob("*.tres")):
        fields = _fields(path)
        values = {key: float(fields.get(key, "0")) for key in (
            "base_hp", "base_damage", "explode_damage", "impact_damage", "spawn_cost", "xp_value", "gold_reward")}
        enemies[path.stem] = values
    return enemies


def read_waves(root: Path) -> list[dict]:
    fields = _fields(root / "data" / "waves" / "wave_script.tres")
    waves = [int(v) for v in _numbers(fields["wave_of_entry"])]
    ids = re.findall(r'&"([^"]+)"', fields["enemy_ids"])
    counts = [int(v) for v in _numbers(fields["counts"])]
    escorts = [bool(v) for v in _numbers(fields["escorts"])]
    hp = _numbers(fields["hp_mult"])
    dmg = _numbers(fields["dmg_mult"])
    structure = _numbers(fields.get("structure_dmg_mult", ""))
    duration = _numbers(fields["spawn_duration"])
    return [{"wave": w, "enemy_id": e, "count": c, "is_escort": s, "hp_mult": hp[w - 1], "dmg_mult": dmg[w - 1],
             "structure_dmg_mult": structure[w - 1] if w <= len(structure) else None,
             "spawn_duration": duration[w - 1] if w <= len(duration) else 0.0}
            for w, e, c, s in zip(waves, ids, counts, escorts)]


def read_stats(root: Path) -> dict:
    fields = _fields(root / "data" / "config" / "commander_stats.tres")
    stats = {}
    for key, raw in fields.items():
        try:
            stats[key] = float(raw)
        except ValueError:
            continue
    return stats


def load(root: Path) -> model.Run:
    with closing(openpyxl.load_workbook(root / "balance" / "balance.xlsx", data_only=True)) as book:
        targets = model.read_targets(book)
    rewards = _fields(root / "data" / "waves" / "wave_rewards.tres")
    boss_dir = root / "data" / "bosses"
    return model.Run(
        targets, read_stats(root), read_enemies(root), read_waves(root),
        _numbers(rewards["xp_mult"]), _numbers(rewards["gold_mult"]),
        model.read_reward_config(root / "data" / "config" / "reward_config.tres"),
        read_config(root), model.boss_xp_values(boss_dir),
        {boss: model.boss_parts(boss, boss_dir) for boss in model.BOSS_ROTATION},
        {boss: model.boss_strongest_hit(boss, boss_dir) for boss in model.BOSS_ROTATION})


# --------------------------------------------------------------------------- checks


def check_roster(run: model.Run) -> list[str]:
    errors = []
    first_seen: dict[str, int] = {}
    for wave in range(1, len(run.targets.level_end) + 1):
        rows = run.rows_of(wave)
        allowed = {r.enemy_id for r in run.targets.roster if r.wave_from <= wave <= r.wave_to}
        ids = {row["enemy_id"] for row in rows}
        if len(ids) > run.config["wave_max_enemy_types"]:
            errors.append(f"wave {wave}: {len(ids)} unit types, at most {int(run.config['wave_max_enemy_types'])}")
        for enemy_id in sorted(ids - model.BOSS_IDS - allowed):
            errors.append(f"wave {wave}: {enemy_id} is not in the roster of this block")
        for enemy_id in ids:
            first_seen.setdefault(enemy_id, wave)
        bosses = sorted(ids & model.BOSS_IDS)
        expected = model.boss_of_wave(wave, run.config)
        if bosses != ([expected] if expected else []):
            errors.append(f"wave {wave}: boss {bosses}, expected {expected or 'none'}")
        escorts = sum(int(row["count"]) for row in rows if row["enemy_id"] not in model.BOSS_IDS)
        if expected and escorts != run.config["boss_escort_count"]:
            errors.append(f"wave {wave}: {escorts} escorts, expected {int(run.config['boss_escort_count'])}")
    for r in run.targets.roster:
        if r.first_wave and first_seen.get(r.enemy_id) != r.first_wave:
            errors.append(f"{r.enemy_id}: first comes in wave {first_seen.get(r.enemy_id)}, target wave {r.first_wave}")
    return errors


def check_health(run: model.Run) -> list[str]:
    errors = []
    values = run.targets.values
    hit0 = model.sword_damage(0, run.stats)
    means: dict[str, float] = {}
    for group, centre in run.targets.centers.items():
        members = [e for e, row in run.targets.groups.items() if row.group == group]
        for enemy_id in members:
            share = run.enemies[enemy_id]["base_hp"] / (centre * hit0)
            if not values["hp_factor_min"] <= share <= values["hp_factor_max"]:
                errors.append(f"{enemy_id}: base_hp {run.enemies[enemy_id]['base_hp']:.0f} is {share:.2f} of the "
                              f"group {group} centre, target {values['hp_factor_min']}-{values['hp_factor_max']}")
        means[group] = sum(run.enemies[e]["base_hp"] for e in members) / len(members)
    for low, high in (("C", "B"), ("B", "A")):
        ratio = means[high] / means[low]
        if not values["group_ratio_min"] <= ratio <= values["group_ratio_max"]:
            errors.append(f"group {high} health is {ratio:.2f} times group {low}, "
                          f"target {values['group_ratio_min']}-{values['group_ratio_max']}")
    for wave in range(1, len(run.targets.level_end) + 1):
        rows = [row for row in run.rows_of(wave) if row["enemy_id"] in run.targets.groups]
        if not rows:
            continue
        hit = model.sword_damage(model.level_start(run.targets, wave), run.stats)
        mult = rows[0]["hp_mult"]
        for group, centre in run.targets.centers.items():
            target = model.hits_to_kill(centre * hit0, hit0, run.stats)
            hits = model.hits_to_kill(means[group] * mult, hit, run.stats)
            if hits != target:
                errors.append(f"wave {wave}: group {group} takes {hits} hits on average, target {target}")
            for row in rows:
                if run.targets.groups[row["enemy_id"]].group != group:
                    continue
                own = model.hits_to_kill(run.enemies[row["enemy_id"]]["base_hp"] * mult, hit, run.stats)
                if abs(own - target) > 1:
                    errors.append(f"wave {wave}: {row['enemy_id']} takes {own} hits, target {target} +-1")
    return errors


def check_damage(run: model.Run) -> list[str]:
    errors = []
    for wave in range(1, len(run.targets.level_end) + 1):
        hero = model.hero_hp(model.level_start(run.targets, wave), run.stats)
        for row in run.rows_of(wave):
            group = run.targets.groups.get(row["enemy_id"])
            if group is None:
                continue
            cap = group.damage_cap_pct * hero
            for field in ("base_damage", "explode_damage", "impact_damage"):
                hit = run.enemies[row["enemy_id"]][field] * row["dmg_mult"]
                if hit > cap + 1e-6:
                    errors.append(f"wave {wave}: {row['enemy_id']} {field} hits for {hit:.1f}, "
                                  f"cap {cap:.1f} ({group.damage_cap_pct:.0%} of {hero} health)")
    return errors


def check_structures(run: model.Run) -> list[str]:
    """Unit damage on the Fortress and the towers follows its own curve, not the commander one."""
    errors = []
    for wave in range(1, len(run.targets.level_end) + 1):
        rows = run.rows_of(wave)
        if not rows:
            continue
        got = rows[0]["structure_dmg_mult"]
        want = model.structure_dmg_mult(run.targets, wave)
        if got is None or abs(got - want) > 1e-3:
            errors.append(f"wave {wave}: structure_dmg_mult {got}, target {want}")
    return errors


def check_bosses(run: model.Run) -> list[str]:
    errors = []
    values = run.targets.values
    scales = run.config["boss_hp_scale"]
    interval = int(run.config["boss_wave_interval"])
    for index, wave in enumerate(range(interval, len(run.targets.level_end) + 1, interval)):
        scale = scales[index] if index < len(scales) else 1.0
        seconds = model.boss_kill_seconds(run, wave, scale, 1.0)
        # hp_tune moves the model's kill time on purpose, so the band moves with it.
        tune = model.boss_time_factor(run, wave)
        low, high = values["boss_seconds_min"] * tune, values["boss_seconds_max"] * tune
        if not low <= seconds <= high:
            errors.append(f"wave {wave}: boss {model.boss_of_wave(wave, run.config)} takes the average player "
                          f"{seconds:.1f} s, target {low:.0f}-{high:.0f} s")
    damage = run.config["boss_dmg_scale"]
    for index, wave in enumerate(range(interval, len(run.targets.level_end) + 1, interval)):
        cap = model.boss_hit_cap(run, wave)
        if cap is None:
            continue
        hit = model.boss_hit(run, wave, damage[index] if index < len(damage) else 1.0)
        if hit > cap:
            errors.append(f"wave {wave}: boss {model.boss_of_wave(wave, run.config)} strongest hit {hit}, "
                          f"cap {cap:.1f} ({run.targets.boss_hit_cap[wave]:.0%} of {cap / run.targets.boss_hit_cap[wave]:.0f} health)")
    return errors


def check_levels(run: model.Run, cap: int) -> list[str]:
    errors = []
    average = model.simulate_levels(run, model.average_xp_factor(run.config, run.targets), cap)
    for wave, (got, want) in enumerate(zip(average, run.targets.level_end), start=1):
        if abs(got - want) > 1:
            errors.append(f"wave {wave}: average player ends at level {got}, target {want} +-1")
    return errors


def check_cards(run: model.Run) -> list[str]:
    errors = []
    reward = run.reward
    gates = (("B", 1, 10), ("A", 2, 20), ("S", 3, 40))
    for level, odds in zip(reward["rarity_levels"], reward["rarity_weights"]):
        if level % 5:
            errors.append(f"rarity row level {level}: rows start every 5 levels")
        if abs(sum(odds) - 100) > 1e-6:
            errors.append(f"rarity row level {level}: odds add up to {sum(odds)}, not 100")
        for name, tier, first in gates:
            if level < first and odds[tier] > 0:
                errors.append(f"rarity row level {level}: {name} {odds[tier]:g}% before level {first}")
            if level >= first and odds[tier] <= 0:
                errors.append(f"rarity row level {level}: no {name} from level {first} on")
    if list(reward["reroll_levels"]) != [0, 20, 40, 60]:
        errors.append(f"reroll_levels {reward['reroll_levels']}, target [0, 20, 40, 60]")
    top = run.targets.values["reroll_price_max"]
    previous = 0
    for level, price in zip(reward["reroll_levels"], reward["reroll_prices"]):
        if price > top:
            errors.append(f"reroll price {price} from level {level} is over {top:.0f}")
        if price < previous:
            errors.append(f"reroll price {price} from level {level} is below the row before")
        previous = price
    return errors


def check_gold(run: model.Run) -> list[str]:
    errors = []
    for name in ("gold_wave_points", "gold_mult_points"):
        if run.config[name]:
            errors.append(f"GameConfig.{name} must stay empty so the per-wave gold_mult rows count")
    previous = 0.0
    previous_boss = False
    for wave in range(1, len(run.targets.level_end) + 1):
        low, high = model.gold_band(run.targets, run.reward, wave)
        # A boss wave pays boss_gold_factor times the target, and the wave after it may pay less.
        boss = model.boss_of_wave(wave, run.config) is not None
        factor = run.targets.values.get("boss_gold_factor", 1.0) if boss else 1.0
        gold = model.wave_gold(run, wave)
        if not low * factor - 1 <= gold <= high * factor + 1:
            errors.append(f"wave {wave}: average player earns {gold:.0f} gold, "
                          f"target {low * factor:.0f}-{high * factor:.0f}")
        if gold < previous - 1 and not previous_boss:
            errors.append(f"wave {wave}: gold {gold:.0f} is below the wave before ({previous:.0f})")
        previous = gold
        previous_boss = boss
    return errors


def check_skills(root: Path) -> list[str]:
    """Active skills: the rank cooldowns, damage per second of every rank and level, and hit areas."""
    with closing(openpyxl.load_workbook(root / "balance" / "balance.xlsx", data_only=True)) as book:
        if "target_skills" not in book.sheetnames:
            return []
        targets = skill_model.read_targets(book)
    tiers, cooldowns = skill_model.read_reward_tiers(root / "data" / "config" / "reward_config.tres")
    errors = []
    if [round(c, 3) for c in cooldowns] != [round(c, 3) for c in targets["cooldown"]]:
        errors.append(f"reward_config tier_cooldowns {cooldowns}, target {targets['cooldown']}")
        return errors
    for skill, values in skill_model.read_skills(root / "data" / "skills").items():
        if "cooldown" in values:
            errors.append(f"skill {skill}: has a cooldown row; the rank sets the cooldown")
        for high in skill_model.tiers_of(skill):
            rank = skill_model.rank_of(skill, tiers, high)
            name = f"skill {skill} {skill_model.RANKS[rank]}"
            for level, growth in zip((1, 2, 3), targets["growth"]):
                want = targets["dps"][rank] * skill_model.TARGET_SHARE.get(skill, 1.0) * growth
                got = skill_model.dps(skill, values, level, high, tiers, cooldowns)
                if abs(got - want) > want * targets["tolerance"]:
                    errors.append(f"{name} level {level}: {got:.1f} damage per second, target {want:.1f}")
            for key, size in skill_model.area(skill, values, 1, high).items():
                want = skill_model.area_target(skill, key, rank, targets)
                if abs(size - want) > 1e-3:
                    errors.append(f"{name}: {key} {size:g}, target {want:g}")
    return errors


def check(root: Path) -> list[str]:
    """Every missed target, one line each; empty when all are met."""
    run = load(root)
    cap = int(float(_fields(root / "data" / "config" / "meta_shop" / "cmd_level_cap.tres")["effect_base"]))
    errors = []
    if cap != int(run.targets.values["level_cap_default"]):
        errors.append(f"level cap {cap}, target {int(run.targets.values['level_cap_default'])}")
    for part in (check_roster(run), check_health(run), check_damage(run), check_structures(run), check_bosses(run),
                 check_levels(run, cap), check_cards(run), check_gold(run), check_skills(root)):
        errors.extend(part)
    return errors


def main(argv: list[str]) -> int:
    if argv:
        print(__doc__)
        return 0 if argv in (["-h"], ["--help"]) else 2
    errors = check(generate.ROOT)
    for line in errors:
        print(line)
    if errors:
        return 1
    print("all balance targets met")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
