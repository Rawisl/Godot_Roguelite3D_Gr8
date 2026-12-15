from contextlib import closing
from pathlib import Path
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
    "sword_damage": 20,
    "damage_growth_per_level": 0.03,
    "combo_hit3_mult": 1.5,
    "hp_growth_target_level": 30,
    "hp_growth_target": 500,
    "hp_growth_after_target": 15,
    "hp_growth_round_to": 5,
    "attack_interval": 0.45,
    "combo_hit1_time_cut": 0.05,
    "combo_hit3_attack_lock": 0.4,
}

LEVEL_END = [3, 6, 8, 10, 15, 17, 19, 21, 23, 28,
             29, 30, 31, 32, 33, 34, 35, 36, 37, 39,
             40, 40, 41, 41, 42, 42, 43, 43, 44, 45]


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
        hit = model.sword_damage(0, STATS)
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

    def test_level_start(self):
        self.assertEqual(model.level_start(self.targets, 1), 0)
        self.assertEqual(model.level_start(self.targets, 6), 15)
        self.assertEqual(model.level_start(self.targets, 11), 28)
        self.assertEqual(model.level_start(self.targets, 30), 44)

    def test_groups_in_workbook(self):
        groups = self.targets.groups
        self.assertEqual(groups["grunt"].group, "C")
        self.assertEqual(groups["assassin"].damage_cap_pct, 0.20)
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

    def test_mults_at_wave_30(self):
        self.assertAlmostEqual(model.hp_mult(self.targets, 30, STATS), 2.32, delta=0.01)
        plain = model.hero_hp(model.level_start(self.targets, 30), STATS) / model.hero_hp(0, STATS)
        self.assertAlmostEqual(plain, 7.10, delta=0.01)
        self.assertAlmostEqual(model.dmg_mult(self.targets, 30, STATS),
                               plain * self.targets.values["damage_scale2"], delta=0.02)
        self.assertEqual(model.hp_mult(self.targets, 1, STATS), 1.0)
        self.assertEqual(model.dmg_mult(self.targets, 1, STATS), 1.0)


class RewardConfigTests(unittest.TestCase):
    def test_reward_config_numbers(self):
        cfg = model.read_reward_config(model.REWARD_CONFIG)
        self.assertEqual(cfg["rarity_levels"], [0, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60])
        self.assertEqual(cfg["rarity_weights"][0], [100, 0, 0, 0])
        self.assertEqual(cfg["rarity_weights"][7], [30, 45, 20, 5])
        self.assertEqual(cfg["reroll_levels"], [0, 20, 40, 60])
        self.assertEqual(cfg["reroll_prices"], [50, 100, 150, 200])
        self.assertEqual(cfg["card_prices"], [100, 250, 500, 1000])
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
        bosses = model.BOSS_IDS
        for wave, rows in self.waves().items():
            allowed = {r.enemy_id for r in targets.roster if r.wave_from <= wave <= r.wave_to}
            for row in rows:
                if row["enemy_id"] in bosses:
                    continue
                self.assertIn(row["enemy_id"], allowed, f"wave {wave}")
        ids = lambda w: {row["enemy_id"] for row in self.waves()[w]}
        self.assertEqual(ids(1), {"grunt"})
        self.assertNotIn("archer", ids(1))
        self.assertIn("archer", ids(2))
        self.assertEqual(min(w for w, rows in self.waves().items()
                             if any(r["enemy_id"] == "knight" for r in rows)), 26)
        for r in targets.roster:
            if r.first_wave and r.first_wave > r.wave_from:
                count = sum(row["count"] for row in self.waves()[r.first_wave] if row["enemy_id"] == r.enemy_id)
                self.assertEqual(count, int(targets.values["new_type_count"]), r.enemy_id)

    def test_every_block_type_shows_up(self):
        targets = self.result.targets
        for r in targets.roster:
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
            boss = [row["enemy_id"] for row in rows if row["enemy_id"] in model.BOSS_IDS]
            if wave % 5 == 0:
                expected = "bulwark" if wave in (5, 15, 25) else "skeletal_centipede"
                self.assertEqual(boss, [expected], f"wave {wave}")
            else:
                self.assertEqual(boss, [], f"wave {wave}")

    def test_spawn_budget_kept(self):
        cost = {e: int(d["spawn_cost"]) for e, d in self.result.enemies.items()}
        for wave, rows in self.waves().items():
            if wave % 5 == 0:
                continue
            units = [row for row in rows if row["enemy_id"] not in model.BOSS_IDS]
            total = sum(cost[row["enemy_id"]] * row["count"] for row in units)
            cheapest = min(cost[row["enemy_id"]] for row in units)
            gap = self.result.targets.budget[wave - 1] - total
            self.assertTrue(0 <= gap < cheapest, f"wave {wave}: budget gap {gap}")

    def test_boss_wave_sends_four_escorts(self):
        for wave, rows in self.waves().items():
            if wave % 5 != 0:
                continue
            escorts = [row for row in rows if row["enemy_id"] not in model.BOSS_IDS]
            self.assertEqual(sum(row["count"] for row in escorts), 4, f"wave {wave}")
            counts = [row["count"] for row in escorts]
            self.assertLessEqual(max(counts) - min(counts), 1, f"wave {wave}: the types share the four evenly")

    def test_boss_hp_tune_scales_the_boss(self):
        run = model.load_run(self.book_path)
        run.targets.boss_tune = {}
        plain = model.boss_hp_scale(run)
        run.targets.boss_tune = {5: 0.5, 10: 2.0}
        tuned = model.boss_hp_scale(run)
        self.assertAlmostEqual(tuned[0], plain[0] * 0.5, places=3)
        self.assertAlmostEqual(tuned[1], plain[1] * 2.0, places=3)
        self.assertEqual(tuned[2:], plain[2:])

    def test_boss_dmg_tune_scales_the_damage(self):
        run = model.load_run(self.book_path)
        run.targets.boss_dmg_tune = {}
        plain = model.boss_dmg_scale(run)
        self.assertEqual(plain[5], 1.0)
        run.targets.boss_dmg_tune = {5: 0.5, 30: 0.9}
        tuned = model.boss_dmg_scale(run)
        self.assertAlmostEqual(tuned[0], plain[0] * 0.5, places=3)
        self.assertAlmostEqual(tuned[5], 0.9)
        self.assertEqual(tuned[1:5], plain[1:5])

    def test_boss_strongest_hit_under_cap(self):
        run = self.result
        scales = model.boss_dmg_scale(run)
        self.assertEqual(model.boss_strongest_hit("bulwark"), 30)
        # The centipede hits 1.1 times as hard as the Bulwark, its health is 0.9 times.
        self.assertEqual(model.boss_strongest_hit("skeletal_centipede"), 33)
        self.assertAlmostEqual(model.boss_size(run, 10), 0.9)
        for index, wave in enumerate(range(5, 31, 5)):
            cap = model.boss_hit_cap(run, wave)
            tune = run.targets.boss_dmg_tune.get(wave, 1.0)
            if cap is None:
                self.assertEqual(scales[index], tune, f"wave {wave}")
                continue
            hit = model.boss_hit(run, wave, scales[index])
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

    def test_xp_spread_in_flat_block(self):
        run = self.result
        self.assertTrue(all(m > 0 for m in run.xp_mult))
        gains = [model.wave_xp(run, w, 1.0) for w in range(21, 30)]
        self.assertLessEqual(max(gains) / min(gains), 1.10)

    def test_gold_hits_targets(self):
        run = self.result
        previous = 0.0
        for wave in range(1, 31):
            low, high = model.gold_band(run.targets, run.reward, wave)
            boss = model.boss_of_wave(wave, run.config) is not None
            factor = run.targets.values["boss_gold_factor"] if boss else 1.0
            gold = model.wave_gold(run, wave)
            self.assertTrue(low * factor - 1 <= gold <= high * factor + 1,
                            f"wave {wave}: gold {gold:.0f} not in {low * factor:.0f}-{high * factor:.0f}")
            if not model.boss_of_wave(wave - 1, run.config):
                self.assertGreaterEqual(gold, previous - 1, f"wave {wave}: gold went down")
            previous = gold

    def test_combo_cycle(self):
        self.assertAlmostEqual(model.combo_cycle_seconds(STATS), 1.70)
        self.assertAlmostEqual(model.avg_boss_dps(0, self.result.targets, STATS), 20 * 3.5 / 1.70 * 0.6)

    def test_boss_kill_times(self):
        run = self.result
        scales = model.boss_hp_scale(run)
        self.assertEqual(len(scales), 6)
        for index, wave in enumerate(range(5, 31, 5)):
            # hp_tune moves each boss's time off 37.5 s by its own factor.
            tune = model.boss_time_factor(run, wave)
            seconds = model.boss_kill_seconds(run, wave, scales[index], 1.0)
            self.assertAlmostEqual(seconds, 37.5 * tune, delta=0.5, msg=f"wave {wave}")
            self.assertTrue(55 * tune <= model.boss_kill_seconds(run, wave, scales[index], 0.63) <= 65 * tune, f"wave {wave}")
            self.assertTrue(28 * tune <= model.boss_kill_seconds(run, wave, scales[index], 1.25) <= 32 * tune, f"wave {wave}")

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
        last = self.waves()[30][0]
        self.assertLess(last["structure_dmg_mult"], round(1 + lin * 29 + quad * 29 * 29, 4))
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
        for wave in range(2, 31):
            self.assertGreaterEqual(model.dmg_mult(targets, wave, STATS), model.dmg_mult(targets, wave - 1, STATS))
            self.assertGreaterEqual(model.structure_dmg_mult(targets, wave), model.structure_dmg_mult(targets, wave - 1))

    def test_damage_does_not_jump_where_the_second_softening_starts(self):
        targets = self.result.targets
        wave = int(targets.values["damage_scale2_from"])
        self.assertLessEqual(model.dmg_mult(targets, wave, STATS), model.dmg_mult(targets, wave - 1, STATS) * 1.1)
        self.assertLessEqual(model.structure_dmg_mult(targets, wave),
                             model.structure_dmg_mult(targets, wave - 1) * 1.1)

    def test_boss_waves_pay_the_boss_gold_factor(self):
        run = self.result
        factor = run.targets.values["boss_gold_factor"]
        self.assertGreater(factor, 1.0)
        for wave in range(1, 31):
            want = model.gold_target(run.targets, run.reward, wave)
            if model.boss_of_wave(wave, run.config):
                want *= factor
            self.assertAlmostEqual(model.wave_gold(run, wave), want, delta=want * 0.01, msg=f"wave {wave}")

    def test_stream_adds_units_to_normal_waves(self):
        run = self.result
        interval = run.config["cycle_trickle_interval"]
        rows = run.rows_of(1)
        count = sum(row["count"] for row in rows)
        chance = run.config["cycle_trickle_chance"]
        self.assertGreater(chance, 0.0)
        self.assertLess(chance, 1.0)
        want = 1.0 + chance * rows[0]["spawn_duration"] / interval / count
        self.assertAlmostEqual(model.stream_factor(rows, run.config), want)
        self.assertGreater(model.stream_factor(rows, run.config), 1.0)
        self.assertEqual(model.stream_factor(run.rows_of(5), run.config), 1.0)

    def test_stream_follows_trickle_chance(self):
        run = self.result
        rows = run.rows_of(1)
        every_flag = dict(run.config, cycle_trickle_chance=1.0)
        no_flag = dict(run.config, cycle_trickle_chance=0.0)
        full = model.stream_factor(rows, every_flag) - 1.0
        self.assertEqual(model.stream_factor(rows, no_flag), 1.0)
        self.assertAlmostEqual(model.stream_factor(rows, run.config) - 1.0, full * run.config["cycle_trickle_chance"])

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
