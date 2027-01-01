class_name GameModeData
extends Resource
## Rules of one game mode, read from data/config/game_modes/. The defaults are the endless mode: every
## factor at 1, so a run or a test with no mode plays by the plain numbers of the game.

const CAMPAIGN := &"campaign"
const ENDLESS := &"endless"
const NIGHTMARE := &"nightmare"
const CAVE := &"cave"
const INFERNO := &"inferno"
## Several players on a server (CoopMode). Only the name of the menu row: a co-op run plays by the rules of its map.
const COOP := &"coop"
const DARK_POINT := &"dark_point"
const PATH := "res://data/config/game_modes/%s.tres"
## The maps of the campaign in story order.
const CAMPAIGN_MAPS: Array[StringName] = [CAMPAIGN, CAVE, INFERNO, DARK_POINT]

@export var id: StringName = ENDLESS
@export var name_key: StringName = &"mode.endless"
## Locked until the campaign was won once.
@export var needs_campaign: bool = false
## One of the maps of the campaign. Its waves are not numbered for the player: the HUD shows how far the map has come
## and the end of the run leaves out the waves and the best wave.
@export var campaign_map: bool = false
## The guided first waves can be played in this mode.
@export var has_tutorial: bool = false
## The run is over once it is won; otherwise it goes on past the victory wave.
@export var ends_at_victory: bool = false
## A won run plays a film (WaveManager.enable_winning_outro): the last map of the campaign, where the story ends.
@export var has_win_film: bool = false
## Bosses that can come before the victory wave, each at most once in a run (BossSchedule).
@export var boss_pool: Array[StringName] = [&"gatebreaker", &"iron_wall", &"butcher", &"white_bone", &"stinger"]
## Splits boss_pool by stretches of the map: for each boss of it, in the same order, the first wave of its stretch, which
## runs to the next one named here. Bosses with the same wave share a pool, and a boss wave draws from the pool of its
## stretch. Empty keeps one pool for the whole map.
@export var boss_pool_from: Array[int] = []
## The boss of the victory wave; empty takes one of the pool that has not come.
@export var final_boss: StringName = &"night_blade"
## Waves of which at least one always has a boss, first and last; 0 leaves the draw as it falls. It moves the bosses of a
## run, never changes how many there are.
@export_range(0, 30) var sure_boss_from: int = 0
@export_range(0, 30) var sure_boss_to: int = 0
## Boss waves can pull the fight into the Hazard Trial room.
@export var has_hazard_trial: bool = true
## Game seconds the town gate stays shut after the commander walks out; below 0 keeps GameConfig.town_gate_cooldown.
@export var town_gate_cooldown: float = -1.0

@export_group("Lanes")
## Neighbouring spawn zones the waves come out of, by node name and in order round the map. A block of
## lane_block_waves waves draws one of these and keeps it, never the one of the block before. Empty keeps the lanes
## of WaveManager, drawn one by one.
@export var lane_clusters: Array[PackedStringArray] = []
@export_range(1, 30) var lane_block_waves: int = 1
## Chance of a wave to use only one lane of its cluster.
@export_range(0.0, 1.0) var single_lane_chance: float = 0.0
## Up to this wave a wave has one lane, the same for its whole block of waves.
@export var single_lane_last_wave: int = 0

@export_group("Rewards")
## Gold of kills, bosses and early clear bonuses.
@export var gold_mult: float = 1.0
@export var xp_mult: float = 1.0
## Prestige the run is turned into at its end.
@export var prestige_mult: float = 1.0
## Mithril a boss drops; below 0 keeps GameConfig.boss_mithril_drop.
@export var boss_mithril_drop: int = -1

@export_group("Swords")
## Every boss the run beats from this one on, 1 for the first, leaves a sword the run does not have yet, until it has
## them all. Which sword it is stays a draw (WeaponDrop.pick).
@export_range(1, 9) var first_sword_boss: int = 2
## Instead, of the bosses before the victory wave only the last one on the waves that always have a boss
## (sure_boss_from to sure_boss_to) leaves a sword.
@export var sure_boss_sword: bool = false
## The boss of the victory wave leaves one too, for the hidden boss after it.
@export var last_boss_sword: bool = false
## Swords last for ever: they do not wear, so nothing has to be mended.
@export var swords_never_wear: bool = false
## Damage of the swords the bosses leave, their blows and all their effects, next to their usual one, wherever they last
## for ever (RunState.swords_last). The plain sword keeps its own.
@export var boss_sword_damage_mult: float = 1.0

@export_group("Enemies")
@export var enemy_hp_mult: float = 1.0
## Extra HP factor of the ordinary units by wave (entry 0 is wave 1), on top of enemy_hp_mult; 1 past the end.
## Bosses have boss_hp_scale. A unit that is harder by this pays no more gold, unlike a heavier wave.
@export var unit_hp_by_wave: Array[float] = []
## Units of a normal wave next to the campaign's; they pay in full, unlike ScaleConfig.enemy_count_mult.
@export var enemy_count_mult: float = 1.0
@export var damage_to_commander_mult: float = 1.0
@export var damage_to_fortress_mult: float = 1.0
## The same for the hits of ordinary units alone, on top of damage_to_fortress_mult: a boss keeps its own.
@export var unit_damage_to_fortress_mult: float = 1.0
## Units whose hits on the commander are scaled by softer_units_mult, by EnemyData id; the others keep theirs.
@export var softer_units: Array[StringName] = []
@export var softer_units_mult: float = 1.0
## Hits of a boss on the commander until it enrages. The bosses named in calm_boss_exempt keep theirs.
@export var calm_boss_damage_mult: float = 1.0
@export var calm_boss_exempt: Array[StringName] = []
## Game seconds of fight until a boss enrages; below 0 keeps GameConfig.get_boss_timer.
@export var enrage_time: float = -1.0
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
## The chest type a boss drops (each map of the campaign has its own), and how many: boss_chests_base, or from boss_chests_from_wave on
## boss_chests_first, one more every boss_chests_step_waves waves. 0 for the wave keeps the base.
@export var boss_chest_id: StringName = &"ash"
@export var boss_chests_base: int = 1
@export var boss_chests_from_wave: int = 0
@export var boss_chests_first: int = 3
@export var boss_chests_step_waves: int = 10
## Chests of the hidden boss after the last wave; below 0 drops as many as the boss of the victory wave.
@export var hidden_boss_chests: int = -1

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


## The map that comes after this one in the campaign; empty after the last one and for a mode that is no map of it.
static func next_map(mode_id: StringName) -> StringName:
	var at := CAMPAIGN_MAPS.find(mode_id)
	return CAMPAIGN_MAPS[at + 1] if at >= 0 and at + 1 < CAMPAIGN_MAPS.size() else &""


## The mode of the run being played in this tree; the plain rules when there is none.
static func of_run(tree: SceneTree) -> GameModeData:
	var rs := tree.get_first_node_in_group(&"run_state") as RunState if tree != null else null
	return rs.mode if rs != null else load_mode(ENDLESS)


## Chests the boss of this wave drops.
func boss_chests(wave: int) -> int:
	if boss_chests_from_wave <= 0 or wave < boss_chests_from_wave:
		return boss_chests_base
	return boss_chests_first + floori(float(wave - boss_chests_from_wave) / float(maxi(1, boss_chests_step_waves)))


## Chests the hidden boss after the last wave drops.
func chests_of_hidden_boss() -> int:
	return hidden_boss_chests if hidden_boss_chests >= 0 else boss_chests(GameConfig.victory_wave)


## Whether a boss leaves a sword; order is which boss of the run it is, 1 for the first, and schedule the run's boss
## waves (BossSchedule). The one of the victory wave
## does with last_boss_sword only, the hidden one after it never (RunState gives one sword a wave).
func leaves_sword(order: int, wave: int, schedule: Dictionary[int, StringName]) -> bool:
	if wave == GameConfig.victory_wave:
		return last_boss_sword
	if sure_boss_sword:
		return wave == BossSchedule.last_sure_wave(schedule, self)
	return order >= first_sword_boss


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


## Factor of a hit on the Fortress in this mode.
func fortress_hit_mult(info: DamageInfo) -> float:
	var unit := info.source as Enemy if is_instance_valid(info.source) else null
	if unit != null and unit.is_boss():
		return damage_to_fortress_mult
	return damage_to_fortress_mult * unit_damage_to_fortress_mult


## Factor of a hit on the commander in this mode: some units, and a boss that has not enraged, can hit softer.
func commander_hit_mult(info: DamageInfo) -> float:
	var boss := info.source as BossEnemy if is_instance_valid(info.source) else null
	if boss != null:
		var is_calm := not boss.is_enraged and not DamageInfo.enemy_id_of(boss) in calm_boss_exempt
		return damage_to_commander_mult * (calm_boss_damage_mult if is_calm else 1.0)
	var id := info.unit_id if info.unit_id != &"" else DamageInfo.enemy_id_of(info.source)
	return damage_to_commander_mult * (softer_units_mult if id in softer_units else 1.0)


## Game seconds of fight until the boss enrages; order is which boss of the run it is, 1 for the first.
func get_enrage_time(order: int) -> float:
	return enrage_time if enrage_time >= 0.0 else GameConfig.get_boss_timer(order)


## A hit of an enemy scaled for its target. True damage only counts when a unit dealt it: a fall or a
## death penalty is no attack.
static func scale_hit(info: DamageInfo, mult: float) -> int:
	if info.amount <= 0 or (info.is_true and not info.source is Enemy):
		return info.amount
	return maxi(1, roundi(float(info.amount) * mult))
