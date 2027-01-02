class_name RunConfig
extends RefCounted

## Immutable configuration container initialized during run setup.
## RunLoader builds it with the meta shop upgrades already added; nothing changes it afterwards.

var start_wave: int = 1
var starting_gold: int = 0
var start_mult: float = 1.0
var run_seed: int = 0
var fortress_max_hp: int = 1000
var commander_max_hp: float = 100.0
var commander_level_cap: int = MetaUpgrades.get_commander_level_cap()
var emg_repair_heal_pct: float = 0.20
var gold_pct_meta: float = 0.0
## Free tower placements of the run: tower_placements_base plus the "Thêm trụ" meta item.
var tower_placements: int = GameConfig.tower_placements_base
var rerolls_per_run: int = 1
## Commander level at the start of the run ("start level" meta item).
var start_level: int = 0
## Reward cards of rank C or B that cost nothing at the start of the run ("free cards" meta item).
var free_cards: int = 0
## Healing potions the commander starts the run with ("start potions" meta item).
var start_potions: int = 0
## Rerolls that cost nothing at the start of the run ("free rerolls" meta item).
var free_rerolls: int = 0
## Seconds between two weapon changes ("swap cooldown" meta item).
var weapon_swap_cooldown: float = GameConfig.weapon_swap_cooldown
## Factor on what the Fortress pays for a fall of the commander ("fall cost" meta item).
var fall_cost_mult: float = 1.0
## Seconds added to the buff the commander comes back with ("revive buff" meta item).
var revive_buff_add: float = 0.0
## The guided first run: the run loads the tutorial scene (RunLoader.scene_path) instead of main.tscn.
var tutorial: bool = false
## The training room: the run loads RunLoader.TRAINING_SCENE, has no waves and records nothing.
var training: bool = false
## The beginner run: a real run, recorded as one, whose first waves are guided (BeginnerRun).
var beginner: bool = false
## A run the player started: the lessons of the beginner run this account never came to still show
## up in it (BeginnerRun).
var late_lessons: bool = false
## Meta level of the skill cards the account owns above level 0, by card id, taken once when the run
## is built (SkillCollection.meta_levels). Empty for tools and tests, which play by the plain numbers.
var skill_meta_levels: Dictionary[StringName, int] = {}
## The skill cards the account took into the run (SkillCollection.get_pool), taken once with the meta
## levels. Empty for tools and tests, which are offered every card.
var skill_pool: Array[StringName] = []
## The game mode of the run; its prestige factor is already in start_mult.
var mode: GameModeData = GameModeData.load_mode(GameModeData.ENDLESS)


static func create_default(p_seed: int = 0, p_meta: Dictionary = {}) -> RunConfig:
	var cfg := RunConfig.new()
	cfg.run_seed = p_seed
	cfg.start_wave = int(p_meta.get("start_wave", 1))
	cfg.starting_gold = int(p_meta.get("starting_gold", GameConfig.starting_gold if "starting_gold" in GameConfig else 0))
	cfg.start_mult = float(p_meta.get("start_mult", 1.0))
	cfg.fortress_max_hp = int(p_meta.get("fortress_max_hp", 1000))
	cfg.commander_max_hp = float(p_meta.get("commander_max_hp", 100.0))
	cfg.commander_level_cap = maxi(1, int(p_meta.get("commander_level_cap", cfg.commander_level_cap)))
	cfg.emg_repair_heal_pct = float(p_meta.get("emg_repair_heal_pct", 0.20))
	cfg.gold_pct_meta = float(p_meta.get("gold_pct_meta", 0.0))
	cfg.tower_placements = clampi(GameConfig.tower_placements_base + int(p_meta.get("extra_tower_placements", 0)), 0, GameConfig.tower_placements_max)
	cfg.rerolls_per_run = int(p_meta.get("rerolls_per_run", 1))
	cfg.start_level = clampi(int(p_meta.get("start_level", 0)), 0, cfg.commander_level_cap)
	cfg.free_cards = maxi(0, int(p_meta.get("free_cards", 0)))
	cfg.start_potions = maxi(0, int(p_meta.get("start_potions", 0)))
	cfg.free_rerolls = maxi(0, int(p_meta.get("free_rerolls", 0)))
	cfg.weapon_swap_cooldown = maxf(0.0, float(p_meta.get("weapon_swap_cooldown", GameConfig.weapon_swap_cooldown)))
	cfg.fall_cost_mult = clampf(float(p_meta.get("fall_cost_mult", 1.0)), 0.0, 1.0)
	cfg.revive_buff_add = maxf(0.0, float(p_meta.get("revive_buff_add", 0.0)))
	return cfg
