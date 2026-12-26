class_name GameModeData
extends Resource
## Rules of one game mode, read from data/config/game_modes/. The defaults are the endless mode: every
## factor at 1, so a run or a test with no mode plays by the plain numbers of the game.

const CAMPAIGN := &"campaign"
const ENDLESS := &"endless"
const NIGHTMARE := &"nightmare"
const CAVE := &"cave"
const DARK_POINT := &"dark_point"
const PATH := "res://data/config/game_modes/%s.tres"

@export var id: StringName = ENDLESS
@export var name_key: StringName = &"mode.endless"
## Locked until the campaign was won once.
@export var needs_campaign: bool = false
## What the menu says while it is locked.
@export var locked_key: StringName = &"mode.locked"
## One of the maps of the campaign. Its waves are not numbered for the player: the HUD shows how far the map has come
## and the end of the run leaves out the waves and the best wave.
@export var campaign_map: bool = false
## The guided first waves can be played in this mode.
@export var has_tutorial: bool = false
## The run is over once it is won; otherwise it goes on past the victory wave.
@export var ends_at_victory: bool = false
## Bosses that can come before the victory wave, each at most once in a run (BossSchedule).
@export var boss_pool: Array[StringName] = [&"gatebreaker", &"iron_wall", &"butcher", &"white_bone", &"stinger"]
## The boss of the victory wave; empty takes one of the pool that has not come.
@export var final_boss: StringName = &"night_blade"
## Boss waves can pull the fight into the Hazard Trial room.
@export var has_hazard_trial: bool = true

@export_group("Lanes")
## Neighbouring spawn zones the waves come out of, by node name and in order round the map. A block of
## lane_block_waves waves draws one of these and keeps it, never the one of the block before. Empty keeps the lanes
## of WaveManager, drawn one by one.
@export var lane_clusters: Array[PackedStringArray] = []
@export_range(1, 30) var lane_block_waves: int = 1
## Chance of a wave to use only one lane of its cluster.
@export_range(0.0, 1.0) var single_lane_chance: float = 0.0

@export_group("Rewards")
## Gold of kills, bosses and early clear bonuses.
@export var gold_mult: float = 1.0
@export var xp_mult: float = 1.0
## Prestige the run is turned into at its end.
@export var prestige_mult: float = 1.0
## Mithril a boss drops; below 0 keeps GameConfig.boss_mithril_drop.
@export var boss_mithril_drop: int = -1

@export_group("Swords")
## Chance of a boss to leave a sword the run does not own yet. The boss of the victory wave leaves none.
@export_range(0.0, 1.0) var sword_drop_chance: float = 0.5
## Above 0 the whole mode gives one sword, for certain, this many waves before the victory wave: its boss leaves it,
## or it falls from the sky once a wave without one is cleared. 0 leaves swords to the chance above.
@export_range(0, 29) var single_sword_waves_left: int = 0
## Swords last for ever: they do not wear, so nothing has to be mended.
@export var swords_never_wear: bool = false

@export_group("Enemies")
@export var enemy_hp_mult: float = 1.0
@export var damage_to_commander_mult: float = 1.0
@export var damage_to_fortress_mult: float = 1.0
## Share of its max HP the Fortress loses when the commander falls; below 0 keeps
## GameConfig.revive_fortress_cost_pct.
@export var commander_fall_cost_pct: float = -1.0
## Ground speed of the Grunt next to its usual one.
@export var grunt_speed_mult: float = 1.0
## Fastest any other unit walks, as a share of the Grunt's speed in this mode; 0 sets no limit.
@export var speed_cap_over_grunt: float = 0.0
## Units left of a flag that call the next wave early; below 0 keeps GameConfig.cycle_call_left.
@export var cycle_call_left: int = -1
## Every unit comes out elite. A boss only wears the purple column: its HP and size are below.
@export var all_elite: bool = false
## HP and size of the bosses, the hidden one included.
@export var boss_hp_mult: float = 1.0
## The mode's own HP factor of a boss by the wave it comes on, in place of GameConfig.boss_hp_scale, before
## boss_hp_mult. Empty keeps the campaign's.
@export var boss_hp_scale: Array[float] = []
@export var boss_size: float = 1.0

@export_group("Chests")
## The chest type a boss drops, and how many: boss_chests_base, or from boss_chests_from_wave on
## boss_chests_first, one more every boss_chests_step_waves waves. 0 for the wave keeps the base.
@export var boss_chest_id: StringName = &"ash"
@export var boss_chests_base: int = 1
@export var boss_chests_from_wave: int = 0
@export var boss_chests_first: int = 3
@export var boss_chests_step_waves: int = 10
## After the victory wave the run goes on as the survival challenge instead of ending.
@export var has_survival_challenge: bool = false

@export_group("Curse cards")
## First wave that can draw a card; 0 keeps GameConfig.curse_min_wave.
@export var curse_min_wave: int = 0
## The same chance on every normal wave; below 0 keeps the climbing chance of GameConfig.
@export var curse_flat_chance: float = -1.0


## Modes already read, so a hit, a kill or a spawn does not build the path and ask the loader again.
static var _loaded: Dictionary[StringName, GameModeData] = {}


static func load_mode(mode_id: StringName) -> GameModeData:
	var mode: GameModeData = _loaded.get(mode_id)
	if mode == null:
		mode = load(PATH % mode_id) as GameModeData
		if mode != null:
			_loaded[mode_id] = mode
	return mode


## The mode of the run being played in this tree; the plain rules when there is none.
static func of_run(tree: SceneTree) -> GameModeData:
	var rs := tree.get_first_node_in_group(&"run_state") as RunState if tree != null else null
	return rs.mode if rs != null else load_mode(ENDLESS)


## Chests the boss of this wave drops.
func boss_chests(wave: int) -> int:
	if boss_chests_from_wave <= 0 or wave < boss_chests_from_wave:
		return boss_chests_base
	return boss_chests_first + floori(float(wave - boss_chests_from_wave) / float(maxi(1, boss_chests_step_waves)))


## Chance of a boss on this wave to leave a sword. Which waves have one is up to the run (BossSchedule).
func sword_chance(wave: int) -> float:
	if wave <= 0:
		return 0.0
	if single_sword_waves_left > 0:
		return 1.0 if wave == single_sword_wave() else 0.0
	return 0.0 if wave == GameConfig.victory_wave else sword_drop_chance


## The wave of the mode's one sword, 0 when there is none. Its boss leaves it; without a boss there it falls from the
## sky once the wave is cleared.
func single_sword_wave() -> int:
	return maxi(1, GameConfig.victory_wave - single_sword_waves_left) if single_sword_waves_left > 0 else 0


## True when the mode caps any unit's walking speed. False in the plain rules, so a spawn can skip
## looking up the Grunt's speed.
func limits_speed() -> bool:
	return grunt_speed_mult < 1.0 or speed_cap_over_grunt > 0.0


## Ground speed limit of a unit in this mode, 0 for none. grunt_speed is the Grunt's usual speed.
func speed_limit(unit_id: StringName, grunt_speed: float) -> float:
	var grunt := grunt_speed * grunt_speed_mult
	if unit_id == &"grunt":
		return grunt if grunt_speed_mult < 1.0 else 0.0
	return grunt * speed_cap_over_grunt


## Share of its max HP the Fortress loses when the commander falls.
func get_fall_cost() -> float:
	return commander_fall_cost_pct if commander_fall_cost_pct >= 0.0 else GameConfig.revive_fortress_cost_pct


## A hit of an enemy scaled for its target. True damage only counts when a unit dealt it: a fall or a
## death penalty is no attack.
static func scale_hit(info: DamageInfo, mult: float) -> int:
	if info.amount <= 0 or (info.is_true and not info.source is Enemy):
		return info.amount
	return maxi(1, roundi(float(info.amount) * mult))
