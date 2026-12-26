#!/usr/bin/env python3
"""Turns wave bot results into per-wave numbers next to the balance targets: a CSV and an HTML page
with line charts (plain SVG, opens in any browser, no library needed).

    python tests/wave_bot_export.py RESULTS.jsonl [MORE.jsonl ...] --out OUT_FOLDER [--players LOG.jsonl ...]

--players adds a third line from the run logs of players: runs.jsonl files they sent in (written by
systems/economy/run_stats_recorder.gd in the game's data folder) or a CSV export of the Supabase
balance_logs table (its run column); the median over their runs.

Every JSON line is one run of tests/wave_bot.tscn. For each wave the page shows the median over the
runs that reached it, with the 25th and 75th percentiles as a band, and the target of the balance
model (tools/balance/model.py) where it has one: commander level, XP and gold per wave, damage taken
by the Fortress, the towers and the commander, deaths and cards bought.

Under the charts it writes four tables, each also as a CSV: how hard the mode is next to
balance/difficulty_targets.json (difficulty.csv), how a boss wave compares with the waves next to it
(boss_waves.csv), how often each card is taken and how much it deals
(cards.csv), and who hurts the Fortress and the commander in each part of the map (damage_sources.csv).

It also writes the bot's runs as bot_balance_logs_rows.csv: the columns of the Supabase table and the same
fields in the run column, so the file opens, filters and reads like the players' export.

The results must all be of one game mode; the players' line takes their runs of that mode. The model's
targets are the numbers of the campaign and the endless mode, so the other modes are drawn without them.

The difficulty of a wave is the model's index on what the run measured (model.difficulty_points). It may go up and
down, but a wave that falls more than swing_max below the one before is printed. One wave varies a lot from run to
run and bosses come on other waves in every run, so read it over a dozen runs or more.
"""

from __future__ import annotations

import argparse
import csv
from contextlib import closing
import functools
import html
import json
from pathlib import Path
import re
import statistics
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "balance"))

import openpyxl  # noqa: E402

import generate  # noqa: E402
import model  # noqa: E402

ENDLESS = "endless"
# The modes that play the numbers of the workbook as they are: only their charts get its targets.
PLAIN_MODES = ("campaign", ENDLESS)
DIFFICULTY = ROOT / "balance" / "difficulty_targets.json"
with closing(openpyxl.load_workbook(generate.XLSX, data_only=True)) as _book:
    DIFFICULTY_WEIGHTS = model.read_targets(_book)

# Per-wave values read from each run: (key in the wave row, label, unit).
SERIES = [
    ("commander_level", "Commander level (end of wave)", "level"),
    ("xp_gained", "XP gained in the wave", "XP"),
    ("gold_earned", "Gold earned in the wave", "gold"),
    ("difficulty", "Difficulty of the wave (seconds, commander health and Fortress health it costs)", "points"),
    ("gold_spent", "Gold spent in the wave", "gold"),
    ("card_gold", "Gold spent on cards", "gold"),
    ("fortress_taken", "Damage taken by the Fortress", "HP"),
    ("fortress_hp_min", "Lowest Fortress health", "HP"),
    ("fortress_hp_end", "Fortress health at the end of the wave", "HP"),
    ("towers_taken", "Damage taken by the towers", "HP"),
    ("hero_taken", "Damage taken by the commander", "HP"),
    ("commander_hp_min", "Lowest commander health", "HP"),
    ("commander_max_hp", "Commander max health", "HP"),
    ("deaths", "Commander deaths in the wave", "deaths"),
    ("cards_bought", "Cards bought in the wave", "cards"),
    ("cards_active", "Active skill cards bought", "cards"),
    ("cards_passive", "Passive cards bought", "cards"),
    ("cards_stat", "Stat cards bought", "cards"),
    ("cards_tower", "Tower upgrade cards bought", "cards"),
    ("rerolls", "Rerolls in the wave", "rerolls"),
    ("swaps", "Skill swaps in the wave", "swaps"),
    ("hero_kills", "Last hits by the commander", "kills"),
    ("tower_kills", "Last hits by the towers", "kills"),
    ("spawned", "Units that came in the wave", "units"),
    ("stuck_culls", "Stuck units removed", "units"),
    ("hard_cap_culls", "Units removed by the hard cap", "units"),
    ("skill_casts", "Skill casts", "casts"),
    ("dodges", "Dodges", "dodges"),
    ("potions_bought", "Potions bought", "potions"),
    ("potions_used", "Potions drunk", "potions"),
    ("repairs", "Emergency repairs", "repairs"),
    ("full_repairs", "Full repairs bought", "repairs"),
    ("top_tower_level", "Highest tower level", "level"),
    ("clear_s", "Time to clear the wave (from its start)", "s"),
    ("boss_alive_s", "Time to kill the boss (from its spawn; Enrage at 40)", "s"),
    ("boss_enraged", "Bosses put down after Enrage (share)", "share"),
    ("hero_damage", "Damage dealt by the commander", "damage"),
    ("basic_attack_damage", "Damage dealt by basic attacks", "damage"),
    ("skill_damage", "Damage dealt by skills", "damage"),
    ("tower_damage", "Damage dealt by the towers", "damage"),
]


def read_runs(paths: list[Path]) -> list[dict]:
    """Runs from .jsonl files (one JSON run per line) or from a .csv export of the balance_logs table,
    whose run column holds the JSON of each run."""
    runs = []
    for path in paths:
        if path.suffix.lower() == ".csv":
            csv.field_size_limit(1 << 30)
            with path.open(newline="", encoding="utf-8-sig") as f:
                for row in csv.DictReader(f):
                    if row.get("run"):
                        runs.append(json.loads(row["run"]))
            continue
        for line in path.read_text(encoding="utf-8").splitlines():
            if line.strip():
                runs.append(json.loads(line))
    return runs


def distinct(runs: list[dict]) -> list[dict]:
    """Every run once: the game sent some runs to the server again on the next start."""
    seen: dict[str, dict] = {}
    for run in runs:
        seen.setdefault(json.dumps(run, sort_keys=True), run)
    return list(seen.values())


# Columns of the balance_logs table (backend/008_balance_logs.sql, 009_guest_balance_logs.sql) in the order
# of its CSV export; the cuts of bucket are those of 011_balance_logs_buckets.sql.
TABLE = ["id", "user_id", "created_at", "version", "seed", "result", "waves_cleared", "bucket", "run", "install_id", "is_guest"]
BOT = "wave_bot"  # the source field of a bot run


def as_stored(value):
    """The value as the table's jsonb column gives it back: keys by length, then by letters, and whole
    numbers without a decimal point."""
    if isinstance(value, dict):
        return {key: as_stored(value[key]) for key in sorted(value, key=lambda k: (len(k.encode()), k.encode()))}
    if isinstance(value, list):
        return [as_stored(item) for item in value]
    return int(value) if isinstance(value, float) and value.is_integer() else value


def table_rows(runs: list[dict]) -> list[list]:
    """The bot's runs as rows of the table. A bot has no account and no install, so those columns are empty;
    what only the bot measures (its bot key) stays in the .jsonl file."""
    rows = []
    for number, run in enumerate(runs, 1):
        cleared = int(run["waves_cleared"])
        log = as_stored({key: value for key, value in run.items() if key != "bot"})
        rows.append([number, "", run["recorded_at"].replace("T", " ") + "+00", run["version"], int(run["seed"]), run["result"],
                     cleared, 1 if cleared < 9 else 2 if cleared < 18 else 3,
                     json.dumps(log, separators=(",", ":"), ensure_ascii=False), "", "true"])
    return rows


def game_mode(run: dict) -> str:
    """Game mode of a run. Old bot files have it in game_mode, their mode being how the bot fights. Runs from
    before the modes existed played by the endless rules."""
    if "game_mode" in run:
        return run["game_mode"]
    mode = run.get("mode", ENDLESS)
    return ENDLESS if mode in ("afk", "frontline") else mode


def model_targets() -> dict[str, list]:
    """Per-wave targets of the model: level at the end of the wave, XP and the gold band per wave."""
    with closing(openpyxl.load_workbook(generate.XLSX, data_only=True)) as book:
        targets = model.read_targets(book)
    waves = range(1, len(targets.level_end) + 1)
    return {
        "commander_level": list(targets.level_end),
        "xp_gained": list(targets.xp),
        "gold_earned": list(targets.gold),
        "gold_low": [model.gold_band(targets, w)[0] for w in waves],
        "gold_high": [model.gold_band(targets, w)[1] for w in waves],
        "difficulty": model.difficulty_line(model.load_run(generate.XLSX)),
        # Average player's boss time, on the waves a boss can come on.
        "boss_alive_s": [targets.values["boss_avg_seconds"] if w in model.boss_waves(model.game_numbers()) else None for w in waves],
    }


# Counts the bot only writes once something happened in the wave: a missing one is 0, in runs that
# carry the per-wave counts at all (xp_gained is written every wave that gives XP).
COUNTS = {"xp_gained", "gold_earned", "fortress_taken", "towers_taken", "hero_taken", "deaths",
          "cards_bought", "cards_active", "cards_passive", "cards_stat", "cards_tower", "rerolls",
          "gold_spent", "card_gold", "swaps", "hero_kills", "tower_kills", "spawned", "stuck_culls",
          "hard_cap_culls", "skill_casts", "dodges", "potions_bought", "potions_used", "repairs", "full_repairs"}


@functools.cache
def fall_cost(mode: str) -> float:
    """Share of its health the Fortress loses when the commander falls: the mode's own, or GameConfig's."""
    path = ROOT / "data" / "config" / "game_modes" / f"{mode}.tres"
    own = re.search(r"^commander_fall_cost_pct = ([\d.]+)", path.read_text(encoding="utf-8"), re.M) if path.exists() else None
    return float(own.group(1)) if own else generate.config_number("revive_fortress_cost_pct", "float")


def wave_difficulty(row: dict, mode: str) -> float | None:
    """The model's difficulty index of a wave as it was played (model.difficulty_points)."""
    if row.get("clear_s") is None or not row.get("commander_max_hp"):
        return None
    fortress = row.get("fortress_max_hp") or 1000
    # What a commander fall costs the Fortress is left out: the health it lost is counted already.
    if row.get("fortress_by") is not None:
        sieged = sum(taken for source, taken in row["fortress_by"].items() if source != "commander_fall")
    else:  # an older game, or a run too long to send its details
        sieged = max(0.0, (row.get("fortress_taken") or 0) - (row.get("deaths") or 0) * fall_cost(mode) * fortress)
    return model.difficulty_points(DIFFICULTY_WEIGHTS, row["clear_s"], (row.get("hero_taken") or 0) / row["commander_max_hp"],
                                   sieged / fortress)


def boss_wave_rows(runs: list[dict]) -> list[list]:
    """Mean difficulty of each wave with and without a boss, and how far the wave falls below the one before it or the
    next one below it. The waves next to it are taken without a boss."""
    plain: dict[int, list[float]] = {}
    boss: dict[int, list[float]] = {}
    for run in runs:
        for row in run.get("waves", []):
            points = wave_difficulty(row, game_mode(run))
            if points is not None:
                (boss if row.get("boss_alive_s") is not None else plain).setdefault(row["wave"], []).append(points)
    mean = {wave: statistics.fmean(values) for wave, values in plain.items()}
    rows = []
    for wave in sorted(set(plain) | set(boss)):
        now = statistics.fmean(boss[wave]) if wave in boss else None
        change = lambda after, before: f"{after / before - 1:+.0%}" if after and before else ""  # noqa: E731
        rows.append([wave, len(plain.get(wave, [])), f"{mean[wave]:.0f}" if wave in mean else "",
                     change(mean.get(wave), mean.get(wave - 1)), len(boss.get(wave, [])), f"{now:.0f}" if now else "",
                     change(now, mean.get(wave - 1)), change(mean.get(wave + 1), now)])
    return rows


def per_wave(runs: list[dict], key: str) -> dict[int, list[float]]:
    values: dict[int, list[float]] = {}
    for run in runs:
        counted = any("xp_gained" in row for row in run.get("waves", []))
        for row in run.get("waves", []):
            value = wave_difficulty(row, game_mode(run)) if key == "difficulty" else row.get(key)
            if value is None and key == "clear_s":
                value = row.get("combat_s")  # the wave bot's name for the same time
            if value is None and key in COUNTS and counted:
                value = 0.0
            if value is None and key == "boss_enraged" and "boss_clear_s" in row:
                value = 0.0
            if value is not None:
                values.setdefault(int(row["wave"]), []).append(float(value))
    return values


def quantiles(values: list[float]) -> tuple[float, float, float]:
    if len(values) == 1:
        return values[0], values[0], values[0]
    q = statistics.quantiles(values, n=4, method="inclusive")
    return q[0], statistics.median(values), q[2]


def last_wave() -> int:
    return generate.config_number("victory_wave", "int")


def won(run: dict) -> bool:
    return run.get("waves_cleared", 0) >= last_wave() or (run.get("result") == "VICTORY")


def played(runs: list[dict]) -> list[dict]:
    """Runs that cleared a wave: the others are a look at the map, not a try."""
    return [run for run in runs if run.get("waves_cleared", 0) > 0]


def fortress_pct(run: dict, wave: int) -> float | None:
    """Fortress health left at the end of that wave, in percent."""
    for row in run.get("waves", []):
        if int(row["wave"]) == wave and row.get("fortress_max_hp"):
            return 100.0 * row["fortress_hp_end"] / row["fortress_max_hp"]
    return None


def difficulty_rows(mode: str, bot: list[dict], players: list[dict]) -> list[list]:
    """One row per target of the mode: name, low, high, then the bot's and the players' value and runs."""
    target = json.loads(DIFFICULTY.read_text(encoding="utf-8")).get(mode)
    if target is None:
        return []
    last = last_wave()
    measures = [("Wins, % of runs past wave 1", float(target["win_min"]), float(target["win_max"]),
                 lambda run: 100.0 if won(run) else 0.0, statistics.fmean)]
    for key, wave in (("third", last // 3), ("two_thirds", last * 2 // 3), ("end", last)):
        measures.append((f"Fortress health left after wave {wave}, %", float(target[f"fortress_{key}_min"]),
                         float(target[f"fortress_{key}_max"]), lambda run, w=wave: fortress_pct(run, w), statistics.median))
    minutes = float(target["minutes"])
    for key, label in (("game_seconds", "Minutes of a won run at x1"), ("run_seconds", "Minutes of a won run as played")):
        measures.append((label, None, minutes, lambda run, k=key: run[k] / 60.0 if won(run) and run.get(k) else None, statistics.median))
    rows = []
    for label, low, high, value, middle in measures:
        row = [label, low, high]
        for runs in (bot, players):
            values = [v for v in map(value, played(runs)) if v is not None]
            row += [round(middle(values), 1) if values else None, len(values)]
        rows.append(row)
    return rows


def card_rows(runs: list[dict]) -> list[list]:
    """Per card: times offered, times taken, taken in percent, share of the commander's damage in percent,
    casts and damage per cast."""
    totals: dict[str, dict[str, float]] = {key: {} for key in ("cards_offered", "cards_picked", "damage_by", "casts_by")}
    for run in runs:
        for key, counts in totals.items():
            for card, count in (run.get(key) or {}).items():
                counts[card] = counts.get(card, 0) + count
    dealt = sum(totals["damage_by"].values()) or 1
    rows = []
    for card in sorted(set().union(*totals.values()), key=lambda c: (-totals["damage_by"].get(c, 0), c)):
        offered, picked, damage, casts = (totals[key].get(card, 0) for key in totals)
        rows.append([card, int(offered), int(picked), round(100.0 * picked / offered, 1) if offered else None,
                     round(100.0 * damage / dealt, 1), int(casts), round(damage / casts, 1) if casts and damage else None])
    return rows


def source_rows(runs: list[dict]) -> tuple[list[str], list[list]]:
    """Damage taken by who dealt it, in percent of all the damage of that third of the map (as many waves again
    in endless)."""
    size = max(1, last_wave() // 3)
    parts = sorted({(int(row["wave"]) - 1) // size for run in runs for row in run.get("waves", [])})
    head = ["target", "source"] + [f"waves {p * size + 1}-{(p + 1) * size}" for p in parts]
    rows = []
    for target, key in (("Fortress", "fortress_by"), ("commander", "hero_by")):
        sums: dict[str, dict[int, float]] = {}
        for run in runs:
            for row in run.get("waves", []):
                for source, amount in (row.get(key) or {}).items():
                    part = (int(row["wave"]) - 1) // size
                    sums.setdefault(source, {})[part] = sums.setdefault(source, {}).get(part, 0) + amount
        whole = {p: sum(by.get(p, 0) for by in sums.values()) for p in parts}
        for source in sorted(sums, key=lambda s: -sum(sums[s].values())):
            rows.append([target, source] + [round(100.0 * sums[source].get(p, 0) / whole[p], 1) if whole[p] else None for p in parts])
    return head, rows


def write_table(path: Path, head: list[str], rows: list[list]) -> str:
    """Writes the CSV and gives the same table back as HTML."""
    if not rows:
        return ""
    with path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(head)
        writer.writerows([["" if v is None else v for v in row] for row in rows])
    cells = lambda row, tag: "<tr>" + "".join(f"<{tag}>{html.escape('' if v is None else str(v))}</{tag}>" for v in row) + "</tr>"
    return "<table>" + cells(head, "th") + "".join(cells(row, "td") for row in rows) + "</table>"


def write_csv(path: Path, table: dict[str, dict[int, tuple]], targets: dict[str, list], waves: list[int],
              players: dict[str, dict[int, tuple]] | None = None) -> None:
    with path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        header = ["wave", "runs"] + (["player_runs"] if players else [])
        for key, _, _ in SERIES:
            header += [f"{key}_p25", f"{key}_median", f"{key}_p75"]
            if players:
                header += [f"{key}_player_p25", f"{key}_player_median", f"{key}_player_p75"]
            if key in targets:
                header.append(f"{key}_target")
        if targets:
            header += ["gold_target_low", "gold_target_high"]
        writer.writerow(header)
        for w in waves:
            row = [w, table["_runs"].get(w, 0)] + ([players["_runs"].get(w, 0)] if players else [])
            for key, _, _ in SERIES:
                q = table[key].get(w)
                row += [round(v, 2) for v in q] if q else ["", "", ""]
                if players:
                    pq = players[key].get(w)
                    row += [round(v, 2) for v in pq] if pq else ["", "", ""]
                if key in targets:
                    value = targets[key][w - 1] if w <= len(targets[key]) else None
                    row.append(round(value, 2) if value is not None else "")
            if targets:
                row += [round(targets["gold_low"][w - 1], 1) if w <= len(targets["gold_low"]) else "",
                        round(targets["gold_high"][w - 1], 1) if w <= len(targets["gold_high"]) else ""]
            writer.writerow(row)


def svg_chart(title: str, unit: str, waves: list[int], q: dict[int, tuple], target: list | None,
              band: tuple[list, list] | None, player: dict[int, tuple] | None = None) -> str:
    width, height, left, right, top, bottom = 560, 260, 52, 14, 30, 34
    plot_w, plot_h = width - left - right, height - top - bottom
    points = [v for w in waves for v in (q.get(w) or ())]
    if player:
        points += [v for w in waves for v in (player.get(w) or ())]
    if target:
        points += [target[w - 1] for w in waves if w <= len(target) and target[w - 1] is not None]
    if band:
        points += [band[1][w - 1] for w in waves if w <= len(band[1])]
    if not points:
        return ""
    top_value = max(points) * 1.08 or 1.0
    x = lambda w: left + (w - waves[0]) / max(1, waves[-1] - waves[0]) * plot_w
    y = lambda v: top + plot_h - v / top_value * plot_h
    parts = [f'<svg viewBox="0 0 {width} {height}" class="chart" role="img" aria-label="{html.escape(title)}">',
             f'<text x="{left}" y="18" class="title">{html.escape(title)}</text>']
    for i in range(5):
        v = top_value * i / 4
        parts.append(f'<line x1="{left}" x2="{width - right}" y1="{y(v):.1f}" y2="{y(v):.1f}" class="grid"/>')
        parts.append(f'<text x="{left - 6}" y="{y(v) + 4:.1f}" class="axis" text-anchor="end">{v:.0f}</text>')
    for w in waves:
        parts.append(f'<text x="{x(w):.1f}" y="{height - 14}" class="axis" text-anchor="middle">{w}</text>')
    parts.append(f'<text x="{width - right}" y="{height - 2}" class="axis" text-anchor="end">wave · {html.escape(unit)}</text>')
    if band:
        upper = [(x(w), y(band[1][w - 1])) for w in waves if w <= len(band[1])]
        lower = [(x(w), y(band[0][w - 1])) for w in reversed(waves) if w <= len(band[0])]
        poly = " ".join(f"{a:.1f},{b:.1f}" for a, b in upper + lower)
        parts.append(f'<polygon points="{poly}" class="target-band"/>')
    have = [w for w in waves if q.get(w)]
    if have:
        upper = [(x(w), y(q[w][2])) for w in have]
        lower = [(x(w), y(q[w][0])) for w in reversed(have)]
        poly = " ".join(f"{a:.1f},{b:.1f}" for a, b in upper + lower)
        parts.append(f'<polygon points="{poly}" class="bot-band"/>')
        line = " ".join(f"{x(w):.1f},{y(q[w][1]):.1f}" for w in have)
        parts.append(f'<polyline points="{line}" class="bot"/>')
        for w in have:
            parts.append(f'<circle cx="{x(w):.1f}" cy="{y(q[w][1]):.1f}" r="2.6" class="bot-dot"><title>wave {w}: {q[w][1]:.1f}</title></circle>')
    if target:
        marks = [w for w in waves if w <= len(target) and target[w - 1] is not None]
        if len(marks) == len([w for w in waves if w <= len(target)]):
            line = " ".join(f"{x(w):.1f},{y(target[w - 1]):.1f}" for w in marks)
            parts.append(f'<polyline points="{line}" class="target"/>')
        else:
            for w in marks:
                parts.append(f'<line x1="{x(w) - 8:.1f}" x2="{x(w) + 8:.1f}" y1="{y(target[w - 1]):.1f}" y2="{y(target[w - 1]):.1f}" class="target"><title>target, wave {w}: {target[w - 1]:.1f}</title></line>')
    played = [w for w in waves if player and player.get(w)]
    if played:
        upper = [(x(w), y(player[w][2])) for w in played]
        lower = [(x(w), y(player[w][0])) for w in reversed(played)]
        poly = " ".join(f"{a:.1f},{b:.1f}" for a, b in upper + lower)
        parts.append(f'<polygon points="{poly}" class="player-band"/>')
        line = " ".join(f"{x(w):.1f},{y(player[w][1]):.1f}" for w in played)
        parts.append(f'<polyline points="{line}" class="player"/>')
        for w in played:
            parts.append(f'<circle cx="{x(w):.1f}" cy="{y(player[w][1]):.1f}" r="2.6" class="player-dot"><title>players, wave {w}: {player[w][1]:.1f}</title></circle>')
    parts.append("</svg>")
    return "".join(parts)


PAGE = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Wave bot report: {mode}</title>
<style>
body {{ font-family: Arial, sans-serif; margin: 24px; color: #222; background: #fafafa; }}
h1 {{ font-size: 20px; margin: 0 0 4px; }}
h2 {{ font-size: 15px; margin: 20px 0 0; }}
p.meta {{ color: #555; margin: 0 0 16px; font-size: 13px; }}
.legend span {{ display: inline-block; margin-right: 16px; font-size: 13px; }}
.legend i {{ display: inline-block; width: 18px; height: 3px; vertical-align: middle; margin-right: 6px; }}
.grid-charts {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(560px, 1fr)); gap: 12px; }}
.chart {{ background: #fff; border: 1px solid #ddd; border-radius: 6px; width: 100%; }}
.title {{ font-size: 13px; font-weight: bold; fill: #222; }}
.axis {{ font-size: 10px; fill: #666; }}
.grid {{ stroke: #eee; }}
.bot {{ fill: none; stroke: #2a6fdb; stroke-width: 2; }}
.bot-dot {{ fill: #2a6fdb; }}
.bot-band {{ fill: #2a6fdb; opacity: 0.15; }}
.target {{ fill: none; stroke: #d9480f; stroke-width: 2; stroke-dasharray: 5 4; }}
.target-band {{ fill: #d9480f; opacity: 0.12; }}
.player {{ fill: none; stroke: #2b8a3e; stroke-width: 2; }}
.player-dot {{ fill: #2b8a3e; }}
.player-band {{ fill: #2b8a3e; opacity: 0.12; }}
table {{ border-collapse: collapse; font-size: 12px; margin-top: 16px; background: #fff; }}
td, th {{ border: 1px solid #ddd; padding: 3px 6px; text-align: right; }}
</style></head><body>
<h1>Wave bot report: {mode}</h1>
<p class="meta">{runs} bot runs · results: {results} · source: {sources}{player_meta}</p>
<p class="legend"><span><i style="background:#2a6fdb"></i>bot median (band: 25th to 75th percentile)</span>
{target_legend}{player_legend}</p>
{tables}<div class="grid-charts">{charts}</div>
<table><tr><th>wave</th><th>runs</th>{head}</tr>{rows}</table>
</body></html>
"""


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("results", nargs="+", type=Path)
    parser.add_argument("--out", type=Path, required=True, help="folder for wave_bot_report.csv and .html")
    parser.add_argument("--players", nargs="*", type=Path, default=[], help="run logs of players (runs.jsonl)")
    args = parser.parse_args(argv)
    runs = read_runs(args.results)
    if not runs:
        print("no runs")
        return 1
    modes = sorted({game_mode(run) for run in runs})
    if len(modes) > 1:
        print(f"runs of several game modes ({', '.join(modes)}): write one report per mode")
        return 1
    targets = model_targets() if modes[0] in PLAIN_MODES else {}
    table: dict = {"_runs": {}}
    for key, _, _ in SERIES:
        table[key] = {w: quantiles(v) for w, v in per_wave(runs, key).items()}
    for w, v in per_wave(runs, "wave").items():
        table["_runs"][w] = len(v)
    player_runs = [run for run in distinct(read_runs(args.players)) if game_mode(run) == modes[0] and run.get("source") != BOT]
    players: dict | None = None
    if player_runs:
        players = {key: {w: quantiles(v) for w, v in per_wave(player_runs, key).items()} for key, _, _ in SERIES}
        players["_runs"] = {w: len(v) for w, v in per_wave(player_runs, "wave").items()}
    waves = sorted(set(table["_runs"]) | {w for w in (per_wave(player_runs, "wave") if player_runs else {})})
    for key in ("xp_gained", "gold_earned", "difficulty"):
        medians = [table[key][w][1] for w in range(1, last_wave() + 1) if w in table[key]]
        for miss in model.curve_misses(f"measured {key}", medians, DIFFICULTY_WEIGHTS.values["swing_max"]):
            print(miss)
    args.out.mkdir(parents=True, exist_ok=True)
    write_csv(args.out / "wave_bot_report.csv", table, targets, waves, players)
    logs = table_rows([run for run in runs if run.get("source") == BOT])
    if logs:
        write_table(args.out / "bot_balance_logs_rows.csv", TABLE, logs)
    else:
        print("no bot_balance_logs_rows.csv: these runs are from before the bot wrote the players' fields, play them again")
    charts = []
    for key, label, unit in SERIES:
        band = (targets["gold_low"], targets["gold_high"]) if key == "gold_earned" and targets else None
        charts.append(svg_chart(label, unit, waves, table[key], targets.get(key), band, players[key] if players else None))
    difficulty = write_table(args.out / "difficulty.csv", ["measure", "low", "high", "bot", "bot runs", "players", "player runs"],
                             difficulty_rows(modes[0], runs, player_runs))
    tables = f"<h2>Difficulty</h2>{difficulty}" if difficulty else ""
    for name, group in (("bot", runs), ("players", player_runs)):
        suffix = "" if name == "bot" else "_players"
        bosses = write_table(args.out / f"boss_waves{suffix}.csv",
                             ["wave", "runs without boss", "difficulty", "vs wave before", "runs with boss", "difficulty with boss",
                              "vs wave before (boss)", "next wave vs boss"], boss_wave_rows(group))
        tables += f"<h2>Difficulty with and without a boss, {name}</h2>{bosses}" if bosses else ""
        cards = write_table(args.out / f"cards{suffix}.csv",
                            ["card", "offered", "taken", "taken %", "damage %", "casts", "damage per cast"], card_rows(group))
        sources = write_table(args.out / f"damage_sources{suffix}.csv", *source_rows(group))
        tables += f"<h2>Cards, {name}</h2>{cards}" if cards else ""
        tables += f"<h2>Damage taken by source, % of each part of the map, {name}</h2>{sources}" if sources else ""
    head = "".join(f"<th>{html.escape(key)}</th>" for key, _, _ in SERIES)
    rows = "".join(
        f"<tr><td>{w}</td><td>{table['_runs'].get(w, 0)}</td>"
        + "".join(f"<td>{table[key][w][1]:.1f}</td>" if table[key].get(w) else "<td></td>" for key, _, _ in SERIES)
        + "</tr>" for w in waves)
    results: dict[str, int] = {}
    for run in runs:
        results[run.get("result", "?")] = results.get(run.get("result", "?"), 0) + 1
    page = PAGE.format(mode=html.escape(modes[0]), runs=len(runs),
                       target_legend='<span><i style="background:#d9480f"></i>balance model target (band: gold range)</span>' if targets else "", results=html.escape(json.dumps(results)),
                       sources=html.escape(", ".join(p.name for p in args.results)),
                       tables=tables, charts="".join(charts), head=head, rows=rows,
                       player_legend='<span><i style="background:#2b8a3e"></i>players median (band: 25th to 75th percentile)</span>' if player_runs else "",
                       player_meta=f" · {len(player_runs)} player runs from {html.escape(', '.join(p.name for p in args.players))}" if player_runs else "")
    (args.out / "wave_bot_report.html").write_text(page, encoding="utf-8")
    print(f"wrote {args.out / 'wave_bot_report.csv'} and {args.out / 'wave_bot_report.html'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
