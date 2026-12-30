from contextlib import closing
from pathlib import Path
import copy
import math
import shutil
import tempfile
import unittest
from unittest.mock import patch

import openpyxl

import generate
import model

# Fixed commander numbers so the curve tests do not move with the workbook.
STATS = {
    "commander_max_hp": 100,
    "attack": 20,
    "damage_growth_per_level": 0.03,
    "attack_pct_hit1": 100,
    "attack_pct_hit2": 100,
    "attack_pct_hit3": 150,
    "hp_growth_target_level": 30,
    "hp_growth_target": 500,
    "hp_growth_after_target": 15,
    "hp_growth_round_to": 5,
    "attack_interval": 0.45,
    "combo_hit1_time_cut": 0.05,
    "combo_hit3_attack_lock": 0.4,
}

XP_STATS = {"xp_base": 4, "xp_step": 1}
LEVEL_END = [6, 10, 13, 16, 19, 21, 23, 26, 28, 30, 32, 34, 36, 38, 40, 42, 44, 45]


class ModelCurveTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with closing(openpyxl.load_workbook(generate.XLSX, data_only=True)) as book:
            cls.targets = model.read_targets(book)

    def test_combo_units(self):
        self.assertEqual(model.combo_units(3, STATS), 3.5)
        self.assertEqual(model.combo_units(5, STATS), 5.5)
        self.assertEqual(model.combo_units(7, STATS), 8.0)

    def test_group_centers_give_3_5_7_hits(self):
        hit = model.attack_at(0, STATS)
        self.assertEqual(model.hits_to_kill(3.0 * hit, hit, STATS), 3)
        self.assertEqual(model.hits_to_kill(5.0 * hit, hit, STATS), 5)
        self.assertEqual(model.hits_to_kill(7.5 * hit, hit, STATS), 7)

    def test_hero_hp_curve(self):
        self.assertEqual(model.hero_hp(0, STATS), 100)
        self.assertEqual(model.hero_hp(15, STATS), 225)
        self.assertEqual(model.hero_hp(30, STATS), 500)
        self.assertEqual(model.hero_hp(45, STATS), 725)

    def test_level_path_in_workbook(self):
        self.assertEqual(self.targets.level_end, LEVEL_END)

    def test_xp_column_gives_the_level_path(self):
        self.assertEqual([model.level_of(total, XP_STATS, 50) for total in model.xp_targets(self.targets)], LEVEL_END)

    def test_xp_and_gold_go_up_and_down_but_climb(self):
        swing = self.targets.values["swing_max"]
        self.assertEqual(swing, 0.10)
        for name, column in (("xp", self.targets.xp), ("gold", self.targets.gold)):
            self.assertEqual(model.curve_misses(name, column, swing), [])
            dips = sum(now < before for before, now in zip(column, column[1:]))
            self.assertGreaterEqual(dips, 4, f"{name} hardly goes up and down: {column}")
        self.assertLessEqual(sum(self.targets.gold), self.targets.values["gold_total_max"])

    def test_curve_misses_names_the_fall_and_the_flat_block(self):
        self.assertEqual(model.curve_misses("xp", [10, 11, 10, 12, 13, 12], 0.10), [])
        self.assertIn("wave 3: xp 8 is 27% below", model.curve_misses("xp", [10, 11, 8, 12, 13, 12], 0.10)[0])
        self.assertIn("waves 4-6", model.curve_misses("xp", [10, 11, 12, 11, 11, 11], 0.10)[0])

    def test_curve_misses_leaves_out_a_block_cut_short(self):
        self.assertEqual(model.curve_misses("xp", [10, 11, 12, 13], 0.10), [])
        self.assertEqual(model.curve_misses("xp", [10, 11, 12, 13, 14], 0.10), [])

    def test_a_boss_wave_without_a_hit_rate_takes_the_nearest(self):
        targets = model.Targets(boss_hit_rate={3: 1.2, 6: 1.5})
        self.assertEqual([targets.hit_rate(wave) for wave in (3, 4, 5, 18)], [1.2, 1.2, 1.5, 1.5])

    def test_level_start(self):
        self.assertEqual(model.level_start(self.targets, 1), 0)
        self.assertEqual(model.level_start(self.targets, 4), 13)
        self.assertEqual(model.level_start(self.targets, 7), 21)
        self.assertEqual(model.level_start(self.targets, 18), 44)

    def test_groups_in_workbook(self):
        groups = self.targets.groups
        self.assertEqual(groups["grunt"].group, "C")
        self.assertEqual(groups["assassin"].damage_cap_pct, 0.134)
        self.assertEqual(groups["suicide_squad"].damage_cap_pct, 0.10)
        self.assertEqual(groups["knight"].group, "A")
        for enemy_id, row in groups.items():
            self.assertTrue(0.8 <= row.hp_factor <= 1.2, enemy_id)
        self.assertEqual(self.targets.centers, {"C": 3.0, "B": 5.0, "A": 7.5})

    def test_enemy_base_hp(self):
        self.assertEqual(model.enemy_base_hp("grunt", self.targets, STATS), 66)
        self.assertEqual(model.enemy_base_hp("knight", self.targets, STATS), 165)

    def test_damage_rounds_down_under_cap(self):
        self.assertEqual(model.enemy_damage(0.04, self.targets, STATS), 3)
        self.assertEqual(model.enemy_damage(0.20, self.targets, STATS), 18)
        # A group fill replaces the shared one: C sits on its cap.
        self.assertEqual(model.enemy_damage(0.04, self.targets, STATS, "C"), 4)
        fill_b = self.targets.values["damage_fill_B"]
        self.assertEqual(model.enemy_damage(0.10, self.targets, STATS, "B"), int(0.10 * fill_b * 100 + 1e-9))
        for enemy_id, row in self.targets.groups.items():
            self.assertLessEqual(model.enemy_damage(row.damage_cap_pct, self.targets, STATS, row.group),
                                 row.damage_cap_pct * 100, enemy_id)

    def test_mults_at_the_last_wave(self):
        self.assertAlmostEqual(model.hp_mult(self.targets, 18, STATS), 2.32, delta=0.01)
        plain = model.hero_hp(model.level_start(self.targets, 18), STATS) / model.hero_hp(0, STATS)
        self.assertAlmostEqual(plain, 7.10, delta=0.01)
        self.assertAlmostEqual(model.dmg_mult(self.targets, 18, STATS),
                               plain * self.targets.values["damage_scale2"] * self.targets.values["late_damage_commander"], delta=0.02)
        self.assertEqual(model.hp_mult(self.targets, 1, STATS), 1.0)
        self.assertEqual(model.dmg_mult(self.targets, 1, STATS), 1.0)


class RewardConfigTests(unittest.TestCase):
    def test_reward_config_numbers(self):
        cfg = model.read_reward_config(model.REWARD_CONFIG)
        self.assertEqual(cfg["rarity_levels"], [0, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60])
        self.assertEqual(cfg["rarity_weights"][0], [100, 0, 0, 0])
        self.assertEqual(cfg["rarity_weights"][7], [25, 45, 20, 10])
        self.assertEqual(cfg["reroll_levels"], [0, 20, 40, 60])
        self.assertEqual(cfg["reroll_prices"], [50, 100, 150, 200])
        self.assertEqual(cfg["card_prices"], [100, 250, 500, 1000])
        self.assertEqual(cfg["skill_card_prices"], [200, 500, 1000, 2000])
        for row in cfg["rarity_weights"]:
            self.assertEqual(sum(row), 100)


class WaveModelTests(unittest.TestCase):
    """Runs the model once on a copy of the workbook and checks what it wrote."""

    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.book_path = Path(cls.tmp.name) / "balance.xlsx"
        shutil.copy(generate.XLSX, cls.book_path)
        model.apply_model(cls.book_path)
        cls.result = model.load_run(cls.book_path)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def waves(self):
        result = {}
        for row in self.result.wave_rows:
            result.setdefault(row["wave"], []).append(row)
        return result

    def test_roster_follows_blocks(self):
        targets = self.result.targets
        for wave, rows in self.waves().items():
            allowed = {r.enemy_id for r in targets.roster if r.wave_from <= wave <= r.wave_to}
            for row in rows:
                self.assertIn(row["enemy_id"], allowed, f"wave {wave}")
        ids = lambda w: {row["enemy_id"] for row in self.waves()[w]}
        self.assertEqual(ids(1), {"grunt"})
        self.assertNotIn("archer", ids(1))
        self.assertIn("archer", ids(2))
        self.assertEqual(min(w for w, rows in self.waves().items()
                             if any(r["enemy_id"] == "knight" for r in rows)), 16)
        for r in targets.roster:
            if r.first_wave and r.first_wave > r.wave_from and r.first_wave not in targets.units:
                count = sum(row["count"] for row in self.waves()[r.first_wave] if row["enemy_id"] == r.enemy_id)
                self.assertEqual(count, int(targets.values["new_type_count"]), r.enemy_id)

    def test_every_block_type_shows_up(self):
        targets = self.result.targets
        for r in targets.roster:
            if any(w in targets.units for w in range(r.wave_from, r.wave_to + 1)):
                continue  # Its waves are filled by hand.
            seen = any(row["enemy_id"] == r.enemy_id
                       for w in range(r.wave_from, r.wave_to + 1) for row in self.waves()[w])
            self.assertTrue(seen, f"{r.enemy_id} in waves {r.wave_from}-{r.wave_to}")

    def test_boss_waves_valid_for_generator(self):
        with patch.object(generate, "XLSX", self.book_path):
            tables, errors = generate.read_tables()
        self.assertEqual(errors, [])
        generate.validate_waves(tables)
        for wave, rows in self.waves().items():
            self.assertLessEqual(len({row["enemy_id"] for row in rows}), 5, f"wave {wave}")
            self.assertFalse({row["enemy_id"] for row in rows} & set(model.BOSS_ROTATION), f"wave {wave} names a boss")
            units = model.sent_units([row["count"] for row in rows], self.result.config)
            self.assertLessEqual(units, self.result.config["wave_max_units"], f"wave {wave}")

    def test_spawn_budget_kept(self):
        cost = {e: int(d["spawn_cost"]) for e, d in self.result.enemies.items()}
        for wave, rows in self.waves().items():
            if wave in self.result.targets.units:
                continue
            total = sum(cost[row["enemy_id"]] * row["count"] for row in rows)
            budget = self.result.targets.budget[wave - 1]
            # A wave at the unit cap may leave a little of its budget: no trade fits any more.
            self.assertTrue(budget * 0.9 <= total <= budget, f"wave {wave}: spends {total} of {budget}")

    def test_hand_set_wave_keeps_its_units_and_its_pay(self):
        run = self.result
        factor = model.average_xp_factor(run.config, run.targets)
        self.assertTrue(run.targets.units)
        for wave, wanted in run.targets.units.items():
            self.assertEqual({row["enemy_id"]: row["count"] for row in run.rows_of(wave)}, wanted, f"wave {wave}")
            self.assertAlmostEqual(model.wave_xp(run, wave, factor), run.targets.xp[wave - 1], delta=0.1)
            self.assertAlmostEqual(model.wave_gold(run, wave), run.targets.gold[wave - 1], delta=0.5)

    def test_curve_leaves_hand_set_waves_alone(self):
        values = [100, 50, 60, 40, 40, 40]
        self.assertEqual(len(model.curve_misses("x", values, 0.1)), 3)
        self.assertEqual(model.curve_misses("x", values, 0.1, {2, 4}), [])

    def test_fit_units_trades_cheap_units_for_strong_ones(self):
        config = {"enemy_count_mult": 1.0, "wave_max_units": 10}
        got = model.fit_units({"a": 12, "b": 4}, 24, {"a": 1, "b": 3}, config)
        self.assertEqual(got, {"a": 3, "b": 7})
        self.assertEqual(model.fit_units({"a": 5, "b": 1}, 8, {"a": 1, "b": 3}, config), {"a": 5, "b": 1})
        self.assertEqual(model.fit_units({"a": 12, "b": 4}, 24, {"a": 1, "b": 3}, config, {"b": 5})["b"], 5)

    def test_boss_hp_tune_scales_the_boss(self):
        run = model.load_run(self.book_path)
        run.targets.boss_tune = {}
        plain = model.boss_hp_scale(run)
        run.targets.boss_tune = {1: 0.5, 2: 2.0}
        tuned = model.boss_hp_scale(run)
        self.assertAlmostEqual(tuned[0], plain[0] * 0.5, places=3)
        self.assertAlmostEqual(tuned[1], plain[1] * 2.0, places=3)
        self.assertEqual(tuned[2:], plain[2:])

    def test_boss_dmg_tune_scales_the_damage(self):
        run = model.load_run(self.book_path)
        run.targets.boss_dmg_tune = {}
        plain = model.boss_dmg_scale(run)
        self.assertEqual(plain[17], 1.0)
        run.targets.boss_dmg_tune = {1: 0.5, 18: 0.9}
        tuned = model.boss_dmg_scale(run)
        self.assertAlmostEqual(tuned[0], plain[0] * 0.5, places=3)
        self.assertAlmostEqual(tuned[17], 0.9)
        self.assertEqual(tuned[1:17], plain[1:17])

    def test_boss_strongest_hit_under_cap(self):
        run = self.result
        scales = model.boss_dmg_scale(run)
        self.assertEqual(model.boss_strongest_hit("bulwark"), 30)
        # The centipede hits 1.1 times as hard as the Bulwark, its health is 0.9 times.
        self.assertEqual(model.boss_strongest_hit("skeletal_centipede"), 33)
        for wave in model.boss_waves(run.config):
            cap = model.boss_hit_cap(run, wave)
            tune = run.targets.boss_dmg_tune.get(wave, 1.0)
            if cap is None:
                self.assertEqual(scales[wave - 1], tune, f"wave {wave}")
                continue
            hit = model.boss_hit(run, wave, scales[wave - 1])
            self.assertLessEqual(hit, cap, f"wave {wave}")
            # The factor only goes as low as the cap needs, then dmg_tune lowers it by its own share.
            self.assertGreaterEqual(hit, math.floor(cap * tune) - 1, f"wave {wave}")

    def test_boss_hit_cap_uses_measured_health(self):
        run = model.load_run(self.book_path)
        run.targets.boss_hit_cap = {5: 0.15}
        run.targets.boss_hero_hp = {5: 200}
        self.assertAlmostEqual(model.boss_hit_cap(run, 5), 30.0)
        run.targets.boss_hero_hp = {}
        self.assertAlmostEqual(model.boss_hit_cap(run, 5), 0.15 * model.hero_hp(model.level_start(run.targets, 5), run.stats))

    def test_enemy_stats_written(self):
        enemies = self.result.enemies
        self.assertEqual(enemies["grunt"]["base_hp"], 66)
        damage = lambda e: model.enemy_damage(self.result.targets.groups[e].damage_cap_pct, self.result.targets,
                                              self.result.stats, self.result.targets.groups[e].group)
        self.assertEqual(enemies["grunt"]["base_damage"], 4)
        self.assertEqual(enemies["assassin"]["base_damage"], damage("assassin"))
        self.assertEqual(enemies["suicide_squad"]["base_damage"], 0)
        self.assertEqual(enemies["suicide_squad"]["explode_damage"], 10)
        self.assertEqual(enemies["captain"]["explode_damage"], damage("captain"))
        self.assertEqual(enemies["brute"]["impact_damage"], damage("brute"))
        self.assertEqual(enemies["bulwark"]["base_hp"], 1600)

    def test_xp_reaches_level_path(self):
        run = self.result
        average = model.simulate_levels(run, model.average_xp_factor(run.config, run.targets), cap=50)
        for wave, (got, want) in enumerate(zip(average, run.targets.level_end), start=1):
            self.assertLessEqual(abs(got - want), 1, f"wave {wave}: level {got}, target {want}")

    def test_gold_hits_targets(self):
        run = self.result
        for wave in range(1, 19):
            low, high = model.gold_band(run.targets, wave)
            gold = model.wave_gold(run, wave)
            self.assertTrue(low - 1 <= gold <= high + 1, f"wave {wave}: gold {gold:.0f} not in {low:.0f}-{high:.0f}")

    def test_difficulty_climbs_wherever_the_bosses_come(self):
        run = self.result
        self.assertEqual(model.difficulty_misses(run, model.boss_hp_scale(run), model.boss_dmg_scale(run)), [])

    def test_difficulty_counts_units_and_boss(self):
        run = model.load_run(self.book_path)
        plain = model.difficulty(run, 9)
        for row in run.rows_of(9):
            row["count"] = 1
        self.assertLess(model.difficulty(run, 9), plain)
        run = model.load_run(self.book_path)
        scales, damage = model.boss_hp_scale(run), model.boss_dmg_scale(run)
        boss = model.boss_difficulty(run, 9, scales[8], damage[8])
        self.assertGreater(model.boss_difficulty(run, 9, scales[8] * 1.5, damage[8]), boss)
        self.assertGreater(model.boss_difficulty(run, 9, scales[8], damage[8] * 1.5), boss)

    def test_a_boss_too_strong_for_its_neighbours_is_named(self):
        run = model.load_run(self.book_path)
        run.targets.units = {}  # A wave set by hand is not held to the curve.
        scales, damage = model.boss_hp_scale(run), model.boss_dmg_scale(run)
        before = model.difficulty_misses(run, scales, damage)
        self.assertFalse([miss for miss in before if miss.startswith("wave 9: with a boss")])
        scales[8] *= 3
        misses = [miss for miss in model.difficulty_misses(run, scales, damage) if miss not in before]
        self.assertEqual(len(misses), 1)
        self.assertIn("wave 9: with a boss", misses[0])

    def test_combo_cycle(self):
        self.assertAlmostEqual(model.combo_cycle_seconds(STATS), 1.70)
        self.assertAlmostEqual(model.avg_boss_dps(0, self.result.targets, STATS), 20 * 3.5 / 1.70 * 0.6)

    def test_boss_kill_times(self):
        run = self.result
        scales = model.boss_hp_scale(run)
        # One for each wave and one for the bosses past them.
        self.assertEqual(len(scales), 19)
        self.assertEqual(scales[18], run.targets.values["boss_hp_scale_endless"])
        for wave in model.boss_waves(run.config):
            # hp_tune moves the time off 37.5 s by the wave's own factor.
            tune = run.targets.hp_tune(wave)
            seconds = model.boss_kill_seconds(run, wave, scales[wave - 1], 1.0)
            self.assertAlmostEqual(seconds, 37.5 * tune, delta=0.5, msg=f"wave {wave}")
            self.assertTrue(55 * tune <= model.boss_kill_seconds(run, wave, scales[wave - 1], 0.63) <= 65 * tune, f"wave {wave}")
            self.assertTrue(28 * tune <= model.boss_kill_seconds(run, wave, scales[wave - 1], 1.25) <= 32 * tune, f"wave {wave}")

    def test_structure_damage_follows_its_own_curve(self):
        targets = self.result.targets
        lin = targets.values["structure_dmg_linear"]
        quad = targets.values["structure_dmg_quadratic"]
        for wave, rows in self.waves().items():
            x = wave - 1
            for row in rows:
                scale = model.damage_scale(targets, wave)
                self.assertLessEqual(row["structure_dmg_mult"], round((1 + lin * x + quad * x * x), 4) + 1e-9)
                if scale == 1.0:
                    self.assertAlmostEqual(row["structure_dmg_mult"], round(1 + lin * x + quad * x * x, 4), places=4)
        last = self.waves()[18][0]
        self.assertLess(last["structure_dmg_mult"], round(1 + lin * 17 + quad * 17 * 17, 4))
        self.assertLess(last["structure_dmg_mult"], last["dmg_mult"])

    def test_damage_scale_softens_only_its_waves(self):
        targets = self.result.targets
        low, high, scale = (targets.values[k] for k in ("damage_scale_from", "damage_scale_to", "damage_scale"))
        low2, high2, scale2 = (targets.values[k] for k in ("damage_scale2_from", "damage_scale2_to", "damage_scale2"))
        self.assertLess(scale, 1.0)
        self.assertLess(scale2, 1.0)
        self.assertEqual(model.damage_scale(targets, int(low) - 1), 1.0)
        self.assertEqual(model.damage_scale(targets, int(high2) + 1), 1.0)
        for wave in (int(low), int(high)):
            self.assertEqual(model.damage_scale(targets, wave), scale)
        for wave in (int(low2), int(high2)):
            self.assertEqual(model.damage_scale(targets, wave), scale2)
        for wave in (int(low), int(high), int(low2), int(high2)):
            plain = model.hero_hp(model.level_start(targets, wave), STATS) / model.hero_hp(0, STATS)
            self.assertLess(model.dmg_mult(targets, wave, STATS), round(plain, 4))
        for wave in range(2, 19):
            self.assertGreaterEqual(model.dmg_mult(targets, wave, STATS), model.dmg_mult(targets, wave - 1, STATS))
            if wave != targets.values["late_damage_from"]:
                self.assertGreaterEqual(model.structure_dmg_mult(targets, wave), model.structure_dmg_mult(targets, wave - 1))

    def test_late_damage_softens_every_wave_from_its_start(self):
        targets = self.result.targets
        plain = copy.deepcopy(targets)
        del plain.values["late_damage_from"]
        start = int(targets.values["late_damage_from"])
        for wave in range(1, 19):
            hero, walls = (0.9, 0.6) if wave >= start else (1.0, 1.0)
            self.assertAlmostEqual(model.dmg_mult(targets, wave, STATS), model.dmg_mult(plain, wave, STATS) * hero, places=3)
            self.assertAlmostEqual(model.structure_dmg_mult(targets, wave), model.structure_dmg_mult(plain, wave) * walls, places=3)

    def test_structure_damage_climbs_slower_past_its_wave(self):
        targets = self.result.targets
        plain = copy.deepcopy(targets)
        del plain.values["structure_slow_from"]
        start, share = int(targets.values["structure_slow_from"]), targets.values["structure_slow_share"]
        self.assertTrue(0.0 < share < 1.0)
        reached = model.structure_dmg_mult(plain, start)
        for wave in range(1, 19):
            before, now = model.structure_dmg_mult(plain, wave), model.structure_dmg_mult(targets, wave)
            want = before if wave <= start else reached + (before - reached) * share
            self.assertAlmostEqual(now, want, places=3, msg=f"wave {wave}")

    def test_damage_does_not_jump_where_the_second_softening_starts(self):
        targets = self.result.targets
        wave = int(targets.values["damage_scale2_from"])
        self.assertLessEqual(model.dmg_mult(targets, wave, STATS), model.dmg_mult(targets, wave - 1, STATS) * 1.1)
        self.assertLessEqual(model.structure_dmg_mult(targets, wave),
                             model.structure_dmg_mult(targets, wave - 1) * 1.1)

    def test_gold_pays_the_target(self):
        run = self.result
        for wave in range(1, 19):
            want = run.targets.gold[wave - 1]
            self.assertAlmostEqual(model.wave_gold(run, wave), want, delta=want * 0.01, msg=f"wave {wave}")

    def test_stream_adds_units_to_normal_waves(self):
        run = self.result
        # The game has it off; the model still counts it when it is on.
        self.assertEqual(run.config["cycle_trickle_chance"], 0.0)
        chance = 0.2
        config = dict(run.config, cycle_trickle_chance=chance)
        interval = config["cycle_trickle_interval"]
        rows = run.rows_of(1)
        count = sum(row["count"] for row in rows)
        want = 1.0 + chance * rows[0]["spawn_duration"] / interval / count
        self.assertAlmostEqual(model.stream_factor(rows, config), want)
        self.assertGreater(model.stream_factor(rows, config), 1.0)

    def test_stream_follows_trickle_chance(self):
        run = self.result
        rows = run.rows_of(1)
        every_flag = dict(run.config, cycle_trickle_chance=1.0)
        no_flag = dict(run.config, cycle_trickle_chance=0.0)
        full = model.stream_factor(rows, every_flag) - 1.0
        a_fifth = dict(run.config, cycle_trickle_chance=0.2)
        self.assertEqual(model.stream_factor(rows, no_flag), 1.0)
        self.assertAlmostEqual(model.stream_factor(rows, a_fifth) - 1.0, full * 0.2)

    def test_model_is_idempotent(self):
        second = Path(self.tmp.name) / "again.xlsx"
        shutil.copy(self.book_path, second)
        model.apply_model(second)
        with closing(openpyxl.load_workbook(self.book_path)) as a, closing(openpyxl.load_workbook(second)) as b:
            self.assertEqual(a.sheetnames, b.sheetnames)
            for name in a.sheetnames:
                rows_a = list(a[name].iter_rows(values_only=True))
                rows_b = list(b[name].iter_rows(values_only=True))
                self.assertEqual(rows_a, rows_b, name)


if __name__ == "__main__":
    unittest.main()
