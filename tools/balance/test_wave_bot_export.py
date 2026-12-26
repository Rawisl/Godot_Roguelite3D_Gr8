"""Tests of the report writer tests/wave_bot_export.py on small made-up runs."""

import csv
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests"))

import wave_bot_export as export  # noqa: E402

LAST = export.last_wave()


def run(waves_cleared: int, result: str, left: float = 500.0, **more) -> dict:
    rows = [{"wave": w, "fortress_hp_end": left, "fortress_max_hp": 1000} for w in range(1, max(1, waves_cleared) + 1)]
    return {"mode": "campaign", "result": result, "waves_cleared": waves_cleared, "waves": rows, **more}


class ReportTest(unittest.TestCase):
    def test_a_run_sent_twice_counts_once(self):
        first = run(LAST, "VICTORY", seed=1)
        self.assertEqual(len(export.distinct([first, dict(first), run(LAST, "VICTORY", seed=2)])), 2)

    def test_wins_leave_out_runs_that_cleared_nothing(self):
        players = [run(LAST, "VICTORY"), run(3, "FORTRESS_DESTROYED"), run(0, "ABANDONED")]
        row = export.difficulty_rows("campaign", [], players)[0]
        self.assertEqual(row[-2:], [50.0, 2])

    def test_fortress_health_is_read_at_the_end_of_the_map(self):
        rows = export.difficulty_rows("campaign", [run(LAST, "DONE", 300.0)], [])
        self.assertEqual(rows[3][3:5], [30.0, 1])

    def test_length_counts_won_runs_only(self):
        rows = export.difficulty_rows("campaign", [], [run(LAST, "VICTORY", game_seconds=720.0), run(2, "ABANDONED", game_seconds=60.0)])
        self.assertEqual(rows[4][-2:], [12.0, 1])

    def test_difficulty_counts_the_siege_with_and_without_its_sources(self):
        wave = {"wave": 5, "clear_s": 40.0, "commander_max_hp": 200, "hero_taken": 100, "fortress_max_hp": 1000,
                "fortress_taken": 150, "deaths": 1}
        known = dict(wave, fortress_by={"grunt": 100, "commander_fall": 50})
        safe = export.wave_difficulty(dict(wave, fortress_by={}, fortress_taken=0), "campaign")
        want = safe + export.DIFFICULTY_WEIGHTS.values["difficulty_fortress"] * 0.1
        self.assertAlmostEqual(export.wave_difficulty(known, "campaign"), want)
        # A fall costs the campaign 5% of the Fortress; the sources may be missing or null.
        self.assertAlmostEqual(export.wave_difficulty(wave, "campaign"), want)
        self.assertAlmostEqual(export.wave_difficulty(dict(wave, fortress_by=None), "campaign"), want)

    def test_boss_waves_are_compared_with_the_plain_waves_beside_them(self):
        def played(boss_at: int | None) -> dict:
            rows = [{"wave": w, "clear_s": 40.0 * (2 if w == boss_at else 1), "commander_max_hp": 100, "hero_taken": 0,
                     "fortress_by": {}, **({"boss_alive_s": 30.0} if w == boss_at else {})} for w in (1, 2, 3)]
            return {"mode": "campaign", "waves": rows}
        rows = export.boss_wave_rows([played(None), played(2)])
        self.assertEqual(rows[1], [2, 1, "60", "+0%", 1, "120", "+100%", "-50%"])
        self.assertEqual(rows[0][4:], [0, "", "", ""])

    def test_every_mode_has_a_target(self):
        for mode in ("campaign", "endless", "cave", "dark_point", "nightmare"):
            self.assertTrue(export.difficulty_rows(mode, [], []), mode)

    def test_cards_show_how_often_they_are_taken_and_what_they_deal(self):
        rows = export.card_rows([{"cards_offered": {"a:C": 4}, "cards_picked": {"a:C": 1}, "damage_by": {"a:C": 300, "sword": 100},
                                  "casts_by": {"a:C": 3}}])
        self.assertEqual(rows[0], ["a:C", 4, 1, 25.0, 75.0, 3, 100.0])

    def test_sources_are_shares_of_their_part_of_the_map(self):
        head, rows = export.source_rows([{"waves": [{"wave": 1, "fortress_by": {"grunt": 30, "archer": 10}}]}])
        self.assertEqual(rows[0], ["Fortress", "grunt", 75.0])
        self.assertEqual(len(head), 3)

    def test_a_bot_run_reads_back_from_the_csv_with_the_columns_of_the_table(self):
        bot = run(LAST, "VICTORY", 500.0, source=export.BOT, version="3.1.0", seed=7, recorded_at="2026-12-25T10:00:00", bot={"soak": False})
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "bot.csv"
            export.write_table(path, export.TABLE, export.table_rows([bot]))
            with path.open(newline="", encoding="utf-8") as f:
                row = next(csv.DictReader(f))
            self.assertEqual(export.read_runs([path]), [{key: value for key, value in bot.items() if key != "bot"}])
        self.assertEqual(list(row), ["id", "user_id", "created_at", "version", "seed", "result", "waves_cleared", "bucket", "run", "install_id", "is_guest"])
        self.assertEqual([row["created_at"], row["seed"], row["bucket"], row["is_guest"]], ["2026-12-25 10:00:00+00", "7", "3", "true"])

    def test_the_run_column_is_written_as_the_table_gives_it_back(self):
        self.assertEqual(json.dumps(export.as_stored({"waves": [{"clear_s": 3.0, "wave": 1}], "seed": 1, "mode": "cave"})),
                         '{"mode": "cave", "seed": 1, "waves": [{"wave": 1, "clear_s": 3}]}')

    def test_players_have_the_same_columns_per_wave_as_the_bot(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "report.csv"
            stats = {key: {1: (1.0, 2.0, 3.0)} for key, _, _ in export.SERIES} | {"_runs": {1: 4}}
            export.write_csv(path, stats, {}, [1], stats)
            with path.open(newline="", encoding="utf-8") as f:
                row = next(csv.DictReader(f))
        self.assertEqual(row["player_runs"], row["runs"])
        for key, _, _ in export.SERIES:
            for part in ("p25", "median", "p75"):
                self.assertEqual(row[f"{key}_player_{part}"], row[f"{key}_{part}"])


if __name__ == "__main__":
    unittest.main()
