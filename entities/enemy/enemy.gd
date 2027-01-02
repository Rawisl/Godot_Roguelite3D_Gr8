class_name Enemy
extends CharacterBody3D
 
## Base enemy controller with state machine, navigation, spawn grace, and combat behaviors.
## Supports melee and ranged archetypes, prioritized targeting rules, and crowd optimizations.
# TODO(Ender-Via): when more than one lane exists, project onto the nearest lane and use that lane's length instead of the first lane's longest length.
 
signal state_changed(new_state: Enums.EnemyState, old_state: Enums.EnemyState)
 
const MeshMerger := preload("res://entities/enemy/skinned_mesh_merger.gd")
const FREEZE_MATERIAL := preload("res://art/materials/enemy_freeze.tres")
const PATH_UPDATE_INTERVAL: float = 0.3
## Units whose helmet, cape and weapon are drawn with the body (MeshMerger.join_gear), each with what stays apart: the
## Undead throws its scythe, a lit bomb glows alone, the giant's heads shatter one by one.
const JOINED_GEAR := {
	&"grunt": [], &"archer": [], &"brute": [], &"knight": [], &"rider": [], &"assassin": [], &"sniper": [],
	&"undead": [&"Scythe"], &"captain": [&"Bomb"], &"suicide_squad": [&"Bomb"],
	&"bone_miner": [], &"frost_archer": [], &"jade_guard": [], &"ice_bones": [], &"frost_mage": [],
	&"fallen_barbarian": [], &"haunted_armour": [], &"spider_rider": [], &"bone_bomber": [&"Keg"],
	&"ice_giant": [&"Giant_Head0", &"Giant_Head1"],
}
## Game seconds between two looks for something to steer around, and the metres to it that are always enough.
const AVOIDANCE_LOOK_INTERVAL := 0.25
const AVOIDANCE_MARGIN := 3.0
## A stun longer than this shows stars over the unit's head, this many metres above it.
const STUN_HALO_MIN: float = 0.5
const STUN_HALO_GAP: float = 1.0
## Game seconds of stun a unit still has when it comes down from a throw.
const FLIGHT_STUN_LEFT: float = 0.25
const KNOCKBACK_IMPULSE_SCALE: float = 10.0  # Scales knockback force into instantaneous velocity
## Speed lost per second while staggered.
const KNOCKBACK_DECAY: float = 10.0
## slot holder blocked by units or obstacles swings when in reach.
const STALL_ATTACK_TIME: float = 0.5
## A waiting unit this close to crowd_wait_ring has reached the ring and stands still.
const WAIT_RING_TOLERANCE: float = 0.3
## A knockback that carries a slot holder further than this from where it was hit frees its slot.
const KNOCKBACK_RELEASE_DISTANCE: float = 3.0
## How often a walking unit checks whether it is stuck, in game seconds.
const STUCK_CHECK_INTERVAL: float = 0.5
## A unit this close to the end of its path (beyond its attack range) has arrived, not stuck.
const STUCK_ARRIVE_MARGIN: float = 1.0
## The commander this close in front of a unit blocks it; that time never counts as stuck.
const COMMANDER_BLOCK_RADIUS: float = 2.5
## Detections after which the unit goes straight to the spawn zone instead of a new path.
const STUCK_DETECTIONS_TO_RECYCLE: int = 3
## Game seconds a unit may run after a hero the navmesh has no way to (the hero stands on ground not
## linked to the unit's, such as the strip beside a river bank) before it drops the chase.
const HERO_UNREACHABLE_GIVE_UP: float = 1.5
## How far ahead on its lane a unit leaving its spawn zone aims, in metres.
const SPAWN_EXIT_LOOKAHEAD: float = 3.0
## Per second the lane march factor moves toward its goal (a 0.6 rise takes 0.3 s).
const MARCH_EASE_RATE: float = 2.0
## Below this height the unit has fallen off the map.
const FALL_HEIGHT: float = -10.0
## A unit knocked further than this from the navmesh is put back on it.
const NAVMESH_SNAP_DISTANCE: float = 0.3
## Where a unit sent back goes when no wave manager is there to pick a spawn zone point.
const FALLBACK_SPAWN_POINT := Vector3(14.0, 0.0, 0.0)
## Radius of the hero's body capsule: a swing at the hero measures to its edge, not its centre.
const HERO_HIT_RADIUS: float = 0.4
## Share of the wind-up at the end of which a swinging boss stops turning toward its target.
const WINDUP_TURN_LOCK: float = 0.4
## A regular unit keeps the way it faces for a whole swing (wind-up, hit and follow-through) and
## only starts one while its target is within this many degrees of its facing; otherwise it turns
## in place first.
const SWING_START_FACE_DEG: float = 25.0
## The most metres a swing of a unit that chases the commander only reaches ahead of a moving commander
## (how far the commander gets during the wind-up).
const COMMIT_REACH_MAX: float = 3.0
## The fastest a running unit that chases the commander only turns, in radians per second.
const CHASE_TURN_RATE: float = 9.0
## Kind of the telegraph a common swing at the hero lays on the ground.
const SWING_MARK := &"enemy_swing"
## Dust played where a unit leaves and where it lands when the anti-stuck rules move it.
const RELOCATE_DUST := preload("res://art/vfx/build_dust.tscn")
## A navmesh snap shorter than this slides over SNAP_SLIDE_TIME instead of jumping with dust.
const SNAP_SLIDE_MAX: float = 1.0
const SNAP_SLIDE_TIME: float = 0.12
## Game seconds a unit removed as stuck takes to sink into the ground.
const SINK_TIME: float = 0.4
## The reason of a cull that comes with the death of the wave's boss (go_with_boss).
const BOSS_GONE_WITH := &"BOSS_DOWN"
## Commander bodies occupy physics layer 2.
const CHARGE_COMMANDER_MASK: int = 1 << 1
## Allies on the field: seconds a unit keeps the foe it took, and metres that one counts as nearer than another.
const FOE_KEEP_TIME := 0.3
const FOE_KEEP_MARGIN := 1.5

## Debug observer, empty in the game: a tool such as the skill lab sets it to see each melee strike
## as it lands, called with (unit, origin, forward, reach, arc_deg, target_point). reach is measured
## from origin at the strike; arc_deg is 360 when the swing has no cone (towers, the Fortress).
static var strike_observer: Callable = Callable()

## Units removed by the stuck ladder since the game started, for the exported error log.
static var stuck_cull_count: int = 0

## WAIT: not moved yet, walking in to the wait ring (walk animation applies),
## standing for the rest of this WAIT.
enum WaitPhase { NOT_MOVED, WALKING_IN, STANDING }

## 70/30 targeting toward the hero. OPEN: advancing, may spot the hero. CHASE: going for the hero
## until player_chase_duration passes without a hit. LOCKED: advancing, does not spot the hero again
## until it leaves aggro_range; a hit from the hero still turns the unit.
enum HeroMode { OPEN, CHASE, LOCKED }

@export var data: EnemyData
@export var explosion_fallback_height: float = 1.2
## Lowest height above the unit's feet the blast may start at, so a unit already lying down still bursts in the air.
@export var explosion_min_height: float = 0.8
 
var current_target: Node3D = null
var current_target_position: Vector3 = Vector3.ZERO
var has_target_position: bool = false
## Metres travelled along lane_curve toward the Fortress gate (bigger = closer).
## Updated every path_update_interval by the unit itself; towers only read it.
var nav_progress: float = 0.0
var speed_multiplier: float = 1.0
## Slow from weapon effects: share of speed lost and game seconds left. Kept apart from
## speed_multiplier, which is overwritten when the unit enrages or changes phase.
## One entry per source id: {pct, left}. A new hit of the same source refreshes its entry. The
## slow that applies is worked out by get_slow_factor() from every active source.
var _slows: Dictionary = {}
## Largest slow among the active sources (the number a status icon shows), 0 when not slowed.
var slow_pct: float:
	get: return 1.0 - get_slow_factor()
## Game seconds left of the longest active slow, 0 when not slowed.
var slow_timer: float:
	get:
		var left := 0.0
		for entry in _slows.values():
			left = maxf(left, float(entry["left"]))
		return left
## Wound (the Trong thuong card): share of extra damage taken and game seconds left.
var wound_pct: float = 0.0
var wound_timer: float = 0.0
## Extra damage taken from the commander only (Ten Chi Diem card), and the time left of it.
var mark_pct: float = 0.0
var mark_timer: float = 0.0
## Zaps of the Loi Tien card on this unit, and the game seconds they last without a new one.
var shock_stacks: int = 0
var shock_timer: float = 0.0
## Share of its own damage the unit loses (the Dan Khoi cloud), and the game seconds left.
var weaken_pct: float = 0.0
var weaken_timer: float = 0.0
## Healing cuts by source: {"pct", "left" (game seconds)}. Only the strongest counts.
var _heal_cuts: Dictionary[StringName, Dictionary] = {}
## Game seconds a ward still keeps every effect off this unit (a Ward Bearer near it renews it): no slow,
## burn, wound, stun, freeze, pull, push or taunt. Damage lands as usual.
var effect_ward_left: float = 0.0
## Game seconds in which nothing can ward the unit: a hit broke its guard.
var ward_off_left: float = 0.0
## True once the commander's killing hit burned what the unit would do in death: it does not rise again, split, blow up
## or leave anything behind.
var cleansed: bool = false
## Burn: damage per tick, game seconds left, progress to the next tick and who set it.
var burn_per_tick: float = 0.0
var burn_timer: float = 0.0
var burn_dealt_mult: float = 1.0
var burn_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL
var burn_source: Node = null
## A tower's fire has no damage type, like its shots.
var burn_typeless: bool = false
## Laser fires on this enemy, see apply_laser_fire.
var _laser_fires: Dictionary = {}
var _burn_clock: float = 0.0
## Skill the fire comes from, for the run statistics.
var _burn_cause: StringName = &""
var _burn_from_commander: bool = false
## A skill set the burn, not the sword in hand.
var _burn_from_skill: bool = false
var is_dead: bool = false

var spawn_wave: int = 1
## Curse card of the wave this unit spawned with, null without one. Kept until the unit dies.
var curse: WaveModifierData = null
## Share of its kill rewards this unit pays as (gold, XP, prestige, Mithril chance): below 1 for a
## flag unit of a wave the spawner grew (WaveManager.get_reward_scale), so the wave pays what it
## paid before it grew.
var reward_scale: Vector4 = Vector4.ONE
## Prestige fractions not paid yet, across units: a 0.7 share of 1 prestige pays on some kills.
static var _prestige_carry: float = 0.0
## True for a unit the spawner sent out elite: bigger, stronger, with a purple aura (UnitMarkers).
var is_elite: bool = false
## Extra factor of an elite's hits on the Fortress (StructureDamage), set by the spawner so the elite
## damage bonus does not carry over to the walls; 1 for every other unit.
var elite_fortress_factor: float = 1.0
## Straggler outline, curse aura and elite aura.
var _markers: UnitMarkers = null
var wave_hp_mult: float = 1.0
var wave_dmg_mult: float = 1.0
## Speed scale of the wave, times the speed factor of the curse card once one is applied.
var wave_speed_mult: float = 1.0
## Ground speed limit of the game mode, under the wave, frenzy and slow factors; 0 for none.
var mode_speed_limit: float = 0.0
var scaled_damage: int = 0
var scale_config: ScaleConfig = null

const BURN_EPSILON := 0.0001
const DEFAULT_SCALE_CONFIG: ScaleConfig = preload("res://data/config/scale_config.tres")

func _get_effective_scale_config() -> ScaleConfig:
	if scale_config != null:
		return scale_config
	return DEFAULT_SCALE_CONFIG
 
var current_state: Enums.EnemyState = Enums.EnemyState.SPAWN
var _previous_state: Enums.EnemyState = Enums.EnemyState.ADVANCE
 
var spawn_grace: bool = true
var is_in_spawn_zone: bool = true
## Outside every light of a dark map: only its eyes show, and nothing picks it as a target by itself.
## Written by DarkVeil on a dark map and by FogVeil in the fog of the first map; false otherwise.
var in_dark: bool = false
## A boss so long in the dark that its silhouette is gone too.
var lost_in_dark: bool = false
var spawn_grace_timer: float = 0.0
 
var attack_windup_timer: float = 0.0
## The swing being wound up shows its cone on the ground: where that cone starts, and how far the unit
## has stepped into the swing since (the cone already counts the step).
var _swing_marked := false
var _swing_mark_pos := Vector3.ZERO
var _swing_mark_step := Vector3.ZERO
var attack_recovery_timer: float = 0.0
var is_attacking_active: bool = false
 
var hero_mode: HeroMode = HeroMode.OPEN
## True while this melee unit is one of the max_aggro_melee that may close in on the hero.
var _holds_hero_place: bool = false
## Game seconds of chase left (paused while Battle Cry holds the unit).
var hero_chase_left: float = 0.0
## Game seconds spent running after the hero, against GameConfig.player_chase_budget.
var hero_chase_spent: float = 0.0
## life_timer value before which the unit does not roll again.
var _hero_roll_ready_at: float = 0.0
var _hero_in_range: bool = false
## Seeded by the wave manager from the run seed, so a run replays the same rolls.
var hero_rng := RandomNumberGenerator.new()
## Order of spawning, unique per enemy; gives towers a stable order to pick volley targets in.
static var _next_spawn_serial: int = 0
var spawn_serial: int = _take_spawn_serial()

static func _take_spawn_serial() -> int:
	_next_spawn_serial += 1
	return _next_spawn_serial
## True from spawn until the first contact with the hero or the Fortress (spawn_rush_speed_mult).
var rush_active: bool = false
## Bosses only: hit by the commander, minds it for aggro_duration.
var provoked_by_player: bool = false
var provoked_timer: float = 0.0
## A unit of the beginner run's siege: it goes for the Fortress whatever the commander does until it
## is taunted, towers leave it alone and it pays nothing.
var besieging: bool = false
## A besieging unit that has had enough of the commander's sword and fights back instead.
var turned_on_hero: bool = false
var taunted_by_player: bool = false
var taunt_timer: float = 0.0
## The decoy that taunted this unit, when it was not the commander's own cry: the unit goes for it while it stays.
var taunt_anchor: Node3D = null
## True while the taunt is a decoy's; the decoy may free itself, which a freed reference alone does not tell.
var taunted_by_decoy := false
var stagger_timer: float = 0.0
var knockback_immunity_timer: float = 0.0
## Game seconds before a skill can stun the unit again.
var stun_immunity_timer: float = 0.0
## Game seconds left of a freeze (0 = not frozen): the unit is stunned, its animation is paused and ice lies over it.
var frozen_timer: float = 0.0
## Meshes that carry the ice overlay while the unit is frozen.
var _frozen_meshes: Array[GeometryInstance3D] = []
## The stars over a unit stunned for longer than STUN_HALO_MIN, and the game seconds they still show.
var _stun_halo: Node3D
var _stun_halo_left: float = 0.0
## Height of the top of the model above the feet, measured the first time the stars are shown; -1 until then.
var _head_height: float = -1.0
## Poise left; sword hits of the commander take it down. -1 until the first hit fills it from data.
var poise_left: int = -1
## Game seconds left of the poise break (0 = not broken). It lies over the current state.
var poise_break_timer: float = 0.0
## True while the stagger is the short push of a poise break: it ends without knockback immunity.
var _poise_push: bool = false
## Metres of the step still to take in this swing at the hero, and whether the step has begun.
var _lunge_left: float = 0.0
## True while a regular unit turns in place toward its target before it starts the next swing.
var _aiming_swing: bool = false
var _lunge_started: bool = false
## A slide that leaves the state alone (sword nudge, break push of a light unit): the whole way it
## moves, the game seconds left of it and its length.
var _nudge_offset: Vector3 = Vector3.ZERO
var _nudge_timer: float = 0.0
## True while the slide is a skill's pull: the unit does not walk on its own meanwhile (its walk
## clip still plays), so only the pull moves it.
var _pulled: bool = false
## The unit is thrown up, null while it stands on the ground.
var _aloft: EnemyFlight
var _nudge_duration: float = 0.1
var knockback_immune: bool:
	get:
		return data.knockback_immune if data != null else false
 
var life_timer: float = 0.0
var straggler_marked: bool = false
var is_frenzied: bool = false
## Times this unit was sent back to the spawn zone by the stuck ladder.
var recycle_count: int = 0
## Times this unit was found stuck; the third one sends it back at once.
var stuck_detections: int = 0
## 0 not stuck, 1 a new path was asked for and the unit is watched for one more window.
var stuck_tier: int = 0
## True while the unit attacks the nearest building because no path reaches its target.
var breaking_through: bool = false
## A unit of the Hazard Trial room: it goes for the commander only, pays nothing on its own
## (the room counts the kill) and is never sent back or removed by the stuck ladder.
var in_hazard_room: bool = false
## A unit that goes for the commander only, whatever stands nearer. The spawner sets it.
var chase_commander_only: bool = false
## True while this unit fights for the commander (HeroAlly): its foes are the wild units, it pays nothing, no wave
## counts it and no tower minds it. Set before the unit enters the tree, or by HeroAlly on one that is already there.
var is_ally: bool = false
## Set by HeroAlly on an ally before it falls when its commander is gone: no death of its own plays, HeroAlly takes it
## down into the ground and away.
var melts_away: bool = false
## The units that fight for the commander now; a wild unit goes for the nearest of them or the commander.
static var allies: Array[Enemy] = []
## The foe this unit took last (get_valid_commander) and the time until which it keeps it.
var _foe: Node3D = null
var _foe_until: float = 0.0
## Chasing the commander only: the extra reach of the swing in progress, kept from its start so the hit lands on
## the cone that was shown; negative while no swing is under way.
var _swing_commit: float = -1.0
## Chasing the commander only: the way the unit runs now, zero until it runs; it starts from its facing.
var _run_dir: Vector3 = Vector3.ZERO
## Chasing the commander only: true from a change of state until the unit has walked one frame of its own.
var _restart_avoidance: bool = false
## Who landed the hit that took HP to 0: HERO, TOWER or OTHER (no killing hit).
var killer_source: StringName = &"OTHER"
## The blow that took its last HP; null for a death without one.
var _last_blow: DamageInfo
## Who dealt the hit that named killer_source: the commander or the tower.
var last_hitter: Node = null
## Co-op client: the other player made this kill. It pays the same, but is no kill of this commander.
var killed_by_ally: bool = false
var _charge_impacts: Dictionary[int, bool] = {}
var _charge_hit_ready_at: float = 0.0
var _charge_detour_until: float = -INF
var _following_charge_lane: bool = false
var _charge_query: PhysicsShapeQueryParameters3D
var _stuck_clock: float = 0.0
var _stuck_window: float = 0.0
var _stuck_anchor: float = INF
var _stuck_target_id: int = 0
var _normal_progress_time: float = 0.0
## Game seconds the unit has been running after a hero it has no path to.
var _hero_unreachable_time: float = 0.0
## Factor of the lane march on the unit's speed now (1.0 off the march), and the Fortress it measures from.
var _march_mult: float = 1.0
var _march_jitter: float = NAN
var _march_fortress: Node3D = null
var _fall_count: int = 0
var wait_timer: float = 0.0
var _wait_phase: WaitPhase = WaitPhase.NOT_MOVED
## Where the last knockback started, to measure how far it carried the unit.
var _knockback_origin: Vector3 = Vector3.ZERO
var _retarget_timer: float = 0.0
var _path_timer: float = 0.0
var _progress_timer: float = 0.0
var _full_targets_until: Dictionary = {}
## Avoidance: safe velocity the NavAgent returned for the last desired velocity.
var _safe_velocity: Vector3 = Vector3.ZERO
## True while avoidance is off because nothing to avoid is near (NearObstacles).
var _avoidance_rests := false
## Game seconds until the unit looks again.
var _avoidance_look := 0.0
var _has_safe_velocity: bool = false
var _stall_time: float = 0.0
## Side of the current sidestep while blocked: +1 left, -1 right, 0 none chosen yet.
var _sidestep_sign: float = 0.0
## Stall time at which the sidestep tries the other side.
var _sidestep_flip_at: float = 1.0
 
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
 
var anim_player: AnimationPlayer = null
var _base_anim_speed: float = 1.0
## TimeManager.arena_scale_for(self) of the last tick; scales the animation speed.
var _arena_time_factor: float = 1.0
 
# Shared node cache per physics frame to avoid get_nodes_in_group garbage collection overhead
static var _cached_towers: Array[Node] = []
static var _cached_enemies: Array[Node] = []
static var _last_cache_frame: int = -1
static var _node_cache_events_connected := false

## The level's CrowdTicks, which lets units of a crowd think every other tick; null when it has none.
static var crowd_ticks: CrowdTicks = null
## Which half of the crowd the unit thinks with, 0 or 1; -1 until CrowdTicks puts it in one.
var crowd_half := -1
## Physics ticks the current one covers: 2 after one the unit let pass. Whatever turns or slows by a share per
## tick goes by it; clocks get the time of both in delta.
var _ticks_covered := 1
var _has_rested := false
## True when the unit kept walking in the tick it let pass, so only one step is left to take.
var _has_glided := false

static func invalidate_node_cache() -> void:
	_last_cache_frame = -1
	_cached_towers.clear()
	_cached_enemies.clear()
# Shared lane reference used for nav_progress calculation.
static var _lane: Path3D = null
## The lane curve of the zone this unit spawned in; nav_progress is measured on it.
## Null falls back to the level's main lane.
var lane_path: Path3D = null
## The spawn zone this unit came out of; it leaves spawn grace when it walks out of that box.
var spawn_zone_area: Area3D = null
static var _lane_ref_length: float = 0.0
 
@onready var health: HealthComponent = %Health
@onready var nav: NavigationAgent3D = %NavAgent
@onready var _shown_model := get_node_or_null(^"Model") as Node3D
@onready var _body_shape := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
## The shape of the HurtBox area: what the commander's sword, towers, shots and area skills measure to.
@onready var _hurt_shape := get_node_or_null(^"HurtBox/CollisionShape3D") as CollisionShape3D
## Every shape of the HurtBox (a boss can have several); _hurt_shape is the first.
var _hurt_shapes: Array[CollisionShape3D] = []

## Undead: revives used so far, and the game seconds left lying down before the next one.
var revives_used: int = 0
var is_reviving: bool = false
var _revive_timer: float = 0.0
## Suicide Squad and Captain: game seconds left before the blast (negative: no fuse lit).
var _fuse_timer: float = -1.0
## True once this unit blew itself up (no reward, no kill).
var self_destructed: bool = false
## True between a Captain's death and its blast.
var blast_pending: bool = false
## Where the "explode" telegraph of the lit fuse or pending blast was sent, for its cancel.
var _blast_telegraph_pos: Vector3 = Vector3.ZERO
## Sent when the blast of this unit has dealt its damage.
signal blast_done
## True from the first blow of this unit that lands, on the commander or on a structure. A stealth unit is in the
## open from then on.
var has_struck: bool = false
## The one-hit ward came on or was used up, for whatever draws it.
signal ward_changed(on: bool)
## True while the next hit is taken whole by a ward (grant_ward).
var has_ward: bool = false
## Co-op server: a swing at the hero began, or was cut short before it landed.
signal swing_started(windup: float)
signal swing_cut
## Co-op client: set on a copy of a unit the server runs. Hits, effects and taunts go there instead of
## landing here.
var net_link: CoopPuppet = null
## Knight: the one invulnerable window was used, and the game seconds it has left.
var invuln_used: bool = false
var _invuln_timer: float = 0.0

var hit_by_commander: bool:
	get:
		return health.hit_by_commander if health != null else false
	set(v):
		if health != null:
			health.hit_by_commander = v
 
func _ready() -> void:
	add_to_group(BattleSide.ALLY_GROUP if is_ally else &"enemy")
	_markers = UnitMarkers.new()
	_markers.name = "UnitMarkers"
	_markers.setup(self)
	add_child(_markers)
	_collect_hurt_shapes()
	# A character comes as eight to ten skinned parts, each a draw and a skinning pass of its own.
	MeshMerger.merge_under(self)
	if data != null and JOINED_GEAR.has(data.id):
		MeshMerger.join_gear(self, JOINED_GEAR[data.id])
	# On a dark map the darkness rule hides the unit outside the lights, but never one of the commander's side.
	if not is_ally:
		get_tree().call_group(&"darkness", &"watch", self)

	if not _node_cache_events_connected and EventBus != null:
		_node_cache_events_connected = true
		EventBus.tower_built.connect(func(_slot_id, _type): invalidate_node_cache())
		EventBus.tower_destroyed.connect(func(_slot_id): invalidate_node_cache())

	# Phase-offset timers to prevent frame spikes across groups
	_path_timer = randf_range(0.0, PATH_UPDATE_INTERVAL)
	_retarget_timer = randf_range(0.0, GameConfig.retarget_interval)
	_progress_timer = randf_range(0.0, GameConfig.path_update_interval)
 
	if data == null:
		push_warning("Enemy missing EnemyData resource")
		return
 
	_setup_anim_player()
	_setup_lunge_step()
 
	var target_hp: int = data.get_scaled_hp(wave_hp_mult)
	health.max_hp = target_hp
	health.hp = target_hp
	health.damaged.connect(_on_health_damaged)
	health.died.connect(_on_health_gone)
 
	if scaled_damage == 0 and data != null:
		scaled_damage = data.get_scaled_damage(wave_dmg_mult)
	# A unit that chases the commander only walks to it; there is no rush along the lane to the Fortress.
	rush_active = (data.is_charger or data.spawn_rush_speed_mult > 1.0) and not chase_commander_only and not is_ally

	nav.radius = data.agent_radius if (data != null and "agent_radius" in data) else 0.5
	nav.path_desired_distance = 1.0
	nav.target_desired_distance = data.attack_range if data else 1.0
	# Steer around rubble (NavigationObstacle3D) and static obstacles;
	# layer 2 is used for units and layer 1 for obstacles, so units do not avoid each other.
	nav.avoidance_enabled = true
	nav.avoidance_layers = 2
	nav.avoidance_mask = 1
	nav.velocity_computed.connect(_on_velocity_computed)
 
	_play_locomotion_anim()
	_setup_navigation.call_deferred()
	_drop_real_shadows.call_deferred()


## Moving skinned units are drawn into every shadow cascade. Only the towers and the scenery cast, which is what the
## eye reads, at a fraction of the cost; UnitShadows puts a spot under a unit instead.
func _drop_real_shadows() -> void:
	for node in find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Whether the unit stands there to be seen, so that it darkens the ground under it (UnitShadows). A unit
## in stealth does too: its body is faint, and the spot shows where it stands. A unit the dark hides does
## not (DarkVeil leaves it visible and takes its meshes off their render layers): the spot would give it away.
func shows_on_ground() -> bool:
	if is_dead or in_dark or not is_visible_in_tree() or (data != null and data.is_flying):
		return false
	# A boss still under the floor, or high above it, as it makes its entrance darkens nothing yet.
	return _shown_model == null or (_shown_model.visible and _shown_model.position.y > -1.0 and _shown_model.position.y < 6.0)


## Locale key of what this unit is called: a boss is named by the look its wave gives it.
func get_name_key() -> String:
	return data.display_name_key


func _setup_anim_player() -> void:
	anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	_update_anim_speed()
 
## The leg step drawn on top of the attack clip while the unit steps at the hero.
func _setup_lunge_step() -> void:
	for node in find_children("*", "Skeleton3D", true, false):
		var skeleton := node as Skeleton3D
		if skeleton.find_bone(EnemyLungeStep.FRONT_THIGH) < 0:
			continue
		var step := EnemyLungeStep.new()
		step.name = "LungeStep"
		step.enemy = self
		skeleton.add_child(step)
		return


## 0 to 1 and back over the step before a swing at the hero lands; 0 the rest of the time.
func lunge_step_weight() -> float:
	if not _lunge_started or current_state != Enums.EnemyState.ATTACK or is_attacking_active:
		return 0.0
	var step_time: float = maxf(0.01, GameConfig.enemy_attack_lunge_time)
	var left := _get_attack_windup() - attack_windup_timer
	return sin(PI * clampf(1.0 - left / step_time, 0.0, 1.0))


## Steps the unit towards the hero over the last enemy_attack_lunge_time of the wind-up, stopping at
## its body, so the swing lands from where the step ends. The step eases in and out (smoothstep),
## a little each frame, so it reads as a step and not a jump.
func _step_into_swing(delta: float) -> void:
	if _lunge_left <= 0.0 or delta <= 0.0:
		return
	var step_time: float = maxf(0.01, GameConfig.enemy_attack_lunge_time)
	var into := attack_windup_timer - (_get_attack_windup() - step_time)
	if into < 0.0:
		return
	_lunge_started = true
	var diff := _get_attack_point(current_target) - global_position
	diff.y = 0.0
	var contact: float = (data.agent_radius if data != null else 0.5) + HERO_HIT_RADIUS
	var gap := diff.length() - contact
	if gap <= 0.0:
		_lunge_left = 0.0
		return
	var lunge := _attack_lunge()
	var want := lunge * smoothstep(0.0, 1.0, into / step_time)
	var step := minf(minf(want - (lunge - _lunge_left), _lunge_left), gap)
	if step <= 0.0:
		return
	_lunge_left -= step
	# Moved now rather than through velocity: the swing of this frame is checked before the body moves.
	# A regular unit steps the way it faces, which it keeps for the whole swing.
	move_and_collide((diff.normalized() if is_boss() else _facing()) * step)


func _update_anim_speed() -> void:
	if anim_player != null and is_instance_valid(anim_player):
		anim_player.speed_scale = 0.0 if frozen_timer > 0.0 else _base_anim_speed * _arena_time_factor
 
## A unit lying down to revive keeps its death pose, whatever state it is sent to meanwhile (FRENZY, a taunt).
func play_anim(clip_name: StringName, base_speed: float = 1.0) -> void:
	if is_reviving:
		return
	if anim_player == null or not is_instance_valid(anim_player):
		return
	if not anim_player.has_animation(clip_name):
		return
	_base_anim_speed = base_speed
	_update_anim_speed()
	anim_player.play(clip_name)
 
func _play_locomotion_anim() -> void:
	var clip: StringName = data.anim_walk if (data != null and not data.anim_walk.is_empty()) else &"move/Running_A"
	play_anim(clip, 1.0)
 
func _play_attack_anim() -> void:
	var clip: StringName = data.anim_attack if (data != null and not data.anim_attack.is_empty()) else &"melee/Melee_1H_Attack_Slice_Diagonal"
	if not _syncs_attack_clip():
		play_anim(clip, 1.0)
		return
	# Every swing plays its clip from the top, timed so the blade passes as the hit lands. play()
	# alone keeps a clip that is still playing going, and the next swing would show no swing.
	var windup := maxf(0.05, _get_attack_windup())
	play_anim(clip, maxf(0.05, data.anim_attack_hit_time) / windup)
	if anim_player != null and is_instance_valid(anim_player) and anim_player.current_animation == clip:
		anim_player.seek(0.0, true)


## True while a hit holds the attack clip still (its speed is 0 only then).
func _attack_clip_frozen() -> bool:
	return _syncs_attack_clip() and anim_player != null and is_instance_valid(anim_player) and anim_player.speed_scale == 0.0


## True for a regular melee unit, whose attack clip is timed to its wind-up.
func _syncs_attack_clip() -> bool:
	return data != null and not data.is_ranged and not is_boss() and data.anim_attack_hit_time > 0.0
 
func _setup_navigation() -> void:
	if not is_inside_tree():
		return
	var next_frame := get_tree().physics_frame
	if not next_frame.is_connected(_resolve_initial_target):
		next_frame.connect(_resolve_initial_target, CONNECT_ONE_SHOT)


func _resolve_initial_target() -> void:
	if is_inside_tree() and not has_target_position and current_target == null:
		_find_default_target()
 
## Walking and flying units both use the projection on the
## lane, never the navmesh path, so walking around an obstacle does not change the order.
## Without a lane_curve the projection on x is used (fallback, the Fortress is on -x).
func update_nav_progress() -> void:
	var lane := _get_lane()
	if lane == null:
		nav_progress = -global_position.x
		return
	var local := lane.to_local(global_position)
	# Flying units count by the point below them; the lane is drawn on the ground plane.
	local.y = 0.0
	var remaining := lane.curve.get_baked_length() - lane.curve.get_closest_offset(local)
	nav_progress = _lane_ref_length - remaining


## The unit's own lane when it has one, else the level's main lane. Every lane measures against
## the longest one (_lane_ref_length), so nav_progress compares units of different lanes.
func _get_lane() -> Path3D:
	var main := _get_main_lane()
	if is_instance_valid(lane_path) and lane_path.is_inside_tree() and lane_path.curve != null and lane_path.curve.point_count >= 2:
		return lane_path
	return main


func _get_main_lane() -> Path3D:
	if is_instance_valid(_lane) and _lane.is_inside_tree():
		return _lane
	_lane = null
	_lane_ref_length = 0.0
	for node in get_tree().get_nodes_in_group(&"lane_curve"):
		var path := node as Path3D
		if path == null or path.curve == null or path.curve.point_count < 2:
			continue
		if _lane == null:
			_lane = path
		_lane_ref_length = maxf(_lane_ref_length, path.curve.get_baked_length())
	return _lane

## The one check of everything that picks a target by itself (aiming skills, homing effects): false
## for a unit in the dark. Area damage still hits it. True for anything that is not an enemy.
static func is_seen(node: Node) -> bool:
	return node != null and node.get(&"in_dark") != true


## The units of a list something may pick from by itself, in the same order.
static func seen_only(units: Array[Node3D]) -> Array[Node3D]:
	var seen: Array[Node3D] = []
	seen.assign(units.filter(is_seen))
	return seen


func can_be_targeted() -> bool:
	if is_dead or spawn_grace or is_in_spawn_zone or is_reviving:
		return false
	return true


## Units in stealth are never picked by a tower and do not count as a unit in its range. Area
## damage (a Cannon blast aimed at another unit) still hits them.
func is_hidden_from_towers() -> bool:
	return besieging or is_in_stealth()


## True for a stealth unit until its first blow lands, except within stealth_reveal_radius of a commander.
func is_in_stealth() -> bool:
	if data == null or not data.is_stealth or has_struck:
		return false
	if data.stealth_reveal_radius <= 0.0 or not is_inside_tree():
		return true
	return not Heroes.any_within(get_tree(), global_position, data.stealth_reveal_radius)


## Puts a ward on the unit that takes the next hit whole, whoever deals it. It does not stack, and
## burning goes through it without using it up.
func grant_ward() -> void:
	if is_dead or has_ward or ward_off_left > 0.0:
		return
	has_ward = true
	ward_changed.emit(true)


func _spend_ward() -> void:
	has_ward = false
	ward_changed.emit(false)


## Damage multiplier by type: 0 while the Knight is invulnerable (commander hits show IMMUNE),
## else 1. Bosses override it with their resisted types.
func get_resist(_dmg_type: Enums.DamageType) -> float:
	return get_untyped_resist()


## Damage multiplier for a hit with no type (a tower's): 0 while the Knight is invulnerable (towers
## drop it), else 1. A boss's resisted types never reduce it.
func get_untyped_resist() -> float:
	return 0.0 if is_invulnerable() else 1.0


func is_invulnerable() -> bool:
	return _invuln_timer > 0.0


## The first time a Knight drops under invuln_hp_threshold of its max HP and is still alive, it
## is invulnerable for invuln_duration game seconds. Once per unit; a hit from above the
## threshold to 0 kills it.
func _check_invuln_trigger() -> void:
	if invuln_used or data == null or data.invuln_duration <= 0.0 or data.invuln_hp_threshold <= 0.0:
		return
	if health.hp <= 0 or float(health.hp) >= data.invuln_hp_threshold * float(health.max_hp):
		return
	invuln_used = true
	_invuln_timer = data.invuln_duration
	_set_model_flag(&"set_invulnerable", true)


func _tick_invuln(delta: float) -> void:
	if _invuln_timer <= 0.0:
		return
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _invuln_timer <= 0.0:
		_set_model_flag(&"set_invulnerable", false)


## True when dropping to 0 HP lays the unit down to revive instead of killing it.
func _will_revive() -> bool:
	return data != null and not cleansed and revives_used < data.revive_count


## Lies down for revive_delay game seconds: no rewards, no enemy_died, not targetable, no
## attack slot, not counted as stuck. Then stands up where it lay with revive_hp_pct of its max HP
## and its hit damage times revive_dmg_mult. hit_by_commander is kept.
func _start_revive() -> void:
	revives_used += 1
	_thaw()
	_hide_stun_halo()
	# Before is_reviving, which keeps every other clip off the unit (play_anim).
	_play_death_pose()
	is_reviving = true
	_cancel_swing_mark()
	_revive_timer = data.revive_delay
	_release_melee_slot()
	current_target = null
	has_target_position = false
	is_attacking_active = false
	velocity = Vector3.ZERO
	# A slide still running (the sword nudge of the killing hit) must not resume after standing up.
	_nudge_timer = 0.0
	_pulled = false
	_end_aloft()
	_set_model_flag(&"set_reviving", true)


func _tick_revive(delta: float) -> void:
	_revive_timer -= delta
	if _revive_timer > 0.0:
		return
	is_reviving = false
	health.hp = clampi(roundi(float(health.max_hp) * data.revive_hp_pct), 1, health.max_hp)
	health.dot_remainder = 0.0
	health.hp_changed.emit(health.hp, health.max_hp)
	scaled_damage = maxi(1, int(round(float(scaled_damage) * data.revive_dmg_mult)))
	_set_model_flag(&"set_reviving", false)
	_reset_stuck_tracking()
	_play_locomotion_anim()
	# FRENZY sent while it lay down still applies.
	if is_frenzied:
		change_state(Enums.EnemyState.FRENZY)
		_find_default_target()
	else:
		_retarget_now()


func _play_death_pose() -> void:
	for clip in [&"general/Death_A", &"general/Death_B", &"Death_A", &"Death_B"]:
		if anim_player != null and anim_player.has_animation(clip):
			play_anim(clip, 1.0)
			return


## Flat distance from from_pos to the nearest point of the target's collider.
func _get_distance_to_target(target: Node3D, from_pos: Vector3) -> float:
	var diff := _closest_point_on_target(target, from_pos) - from_pos
	diff.y = 0.0
	return diff.length()


func _find_collision_shape(target: Node3D) -> CollisionShape3D:
	var col_shape := target.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col_shape == null:
		for child in target.get_children():
			if child is CollisionShape3D:
				return child
	return col_shape


## Nearest point of the target's box, cylinder or sphere collider to from_pos; the node origin
## for any other shape.
func _closest_point_on_target(target: Node3D, from_pos: Vector3) -> Vector3:
	var col_shape := _find_collision_shape(target)
	if col_shape != null and col_shape.shape != null:
		if col_shape.shape is BoxShape3D:
			var half_extents := (col_shape.shape as BoxShape3D).size * 0.5
			var local_pos := col_shape.global_transform.affine_inverse() * from_pos
			var clamped_local := Vector3(
				clampf(local_pos.x, -half_extents.x, half_extents.x),
				clampf(local_pos.y, -half_extents.y, half_extents.y),
				clampf(local_pos.z, -half_extents.z, half_extents.z)
			)
			return col_shape.global_transform * clamped_local
		elif col_shape.shape is CylinderShape3D:
			var cyl := col_shape.shape as CylinderShape3D
			var local_pos := col_shape.global_transform.affine_inverse() * from_pos
			var clamped_xz := Vector2(local_pos.x, local_pos.z).limit_length(cyl.radius)
			var clamped_y := clampf(local_pos.y, -cyl.height * 0.5, cyl.height * 0.5)
			return col_shape.global_transform * Vector3(clamped_xz.x, clamped_y, clamped_xz.y)
		elif col_shape.shape is SphereShape3D:
			var sph := col_shape.shape as SphereShape3D
			var to_from := from_pos - col_shape.global_position
			to_from.y = 0.0
			if to_from.length() <= sph.radius:
				return from_pos
			return col_shape.global_position + to_from.normalized() * sph.radius
	return target.global_position


## Gathers every CollisionShape3D under the HurtBox. Call again after shapes are added or removed.
func _collect_hurt_shapes() -> void:
	_hurt_shapes.clear()
	var hurt_box := get_node_or_null(^"HurtBox")
	if hurt_box == null:
		return
	for child in hurt_box.get_children():
		if child is CollisionShape3D:
			_hurt_shapes.append(child as CollisionShape3D)
	_hurt_shape = _hurt_shapes[0] if not _hurt_shapes.is_empty() else null


## The point of the hurt box nearest to from; from itself when it lies inside. Everything that hits
## a unit by distance measures to this point instead of to the unit's origin, so a wide body is
## reached at its surface. A unit with no hurt shape (or a disabled one) is measured at its origin.
## A boss with several shapes returns the nearest point over all of them.
## A shape other than box, sphere, capsule or cylinder is measured at the shape's centre.
func get_hit_point(from: Vector3) -> Vector3:
	if _hurt_shapes.size() <= 1:
		return _nearest_on_shape(_hurt_shape, from)
	var best := global_position
	var best_dist := INF
	for shape_node in _hurt_shapes:
		if shape_node.disabled or shape_node.shape == null:
			continue
		var point := _nearest_on_shape(shape_node, from)
		var dist := point.distance_squared_to(from)
		if dist < best_dist:
			best_dist = dist
			best = point
	return best


## The point of one hurt shape nearest to from; the unit's origin when the shape is missing or disabled.
func _nearest_on_shape(shape_node: CollisionShape3D, from: Vector3) -> Vector3:
	if shape_node == null or shape_node.shape == null or shape_node.disabled:
		return global_position
	var xform := shape_node.global_transform
	var local := xform.affine_inverse() * from
	var shape := shape_node.shape
	if shape is BoxShape3D:
		var half := (shape as BoxShape3D).size * 0.5
		local = Vector3(clampf(local.x, -half.x, half.x), clampf(local.y, -half.y, half.y), clampf(local.z, -half.z, half.z))
	elif shape is SphereShape3D:
		local = local.limit_length((shape as SphereShape3D).radius)
	elif shape is CapsuleShape3D:
		var capsule := shape as CapsuleShape3D
		var core_y := maxf(0.0, capsule.height * 0.5 - capsule.radius)
		var axis_point := Vector3(0.0, clampf(local.y, -core_y, core_y), 0.0)
		local = axis_point + (local - axis_point).limit_length(capsule.radius)
	elif shape is CylinderShape3D:
		var cylinder := shape as CylinderShape3D
		var flat := Vector2(local.x, local.z).limit_length(cylinder.radius)
		local = Vector3(flat.x, clampf(local.y, -cylinder.height * 0.5, cylinder.height * 0.5), flat.y)
	else:
		return xform.origin
	return xform * local


## True when this unit has at least one enabled hurt shape to measure to.
func has_hurt_shape() -> bool:
	for shape_node in _hurt_shapes:
		if shape_node.shape != null and not shape_node.disabled:
			return true
	return false


## get_hit_point for reach checks that ignore height: from is lifted to the hurt shape's own height
## first, so a point on the ground reaches the capsule's side rather than its lower cap. Allocation free.
func get_flat_hit_point(from: Vector3) -> Vector3:
	if _hurt_shapes.size() <= 1:
		if _hurt_shape != null:
			from.y = _hurt_shape.global_position.y
		return get_hit_point(from)
	var best := global_position
	var best_dist := INF
	for shape_node in _hurt_shapes:
		if shape_node.disabled or shape_node.shape == null:
			continue
		var lifted := from
		lifted.y = shape_node.global_position.y
		var point := _nearest_on_shape(shape_node, lifted)
		var dist := point.distance_squared_to(lifted)
		if dist < best_dist:
			best_dist = dist
			best = point
	return best


## Squared flat (XZ) distance from from to the hurt box. The height is taken from the hurt shape
## itself, so a tall body is not counted as far away by the height difference. A boss with several
## shapes takes the nearest one. Allocation free: towers call it on every scan.
func flat_hit_distance_sq(from: Vector3) -> float:
	if _hurt_shapes.size() <= 1:
		if _hurt_shape != null:
			from.y = _hurt_shape.global_position.y
		var diff := get_hit_point(from) - from
		return diff.x * diff.x + diff.z * diff.z
	var best := INF
	for shape_node in _hurt_shapes:
		if shape_node.disabled or shape_node.shape == null:
			continue
		var lifted := from
		lifted.y = shape_node.global_position.y
		var diff := _nearest_on_shape(shape_node, lifted) - lifted
		best = minf(best, diff.x * diff.x + diff.z * diff.z)
	if best == INF:
		var diff := global_position - from
		return diff.x * diff.x + diff.z * diff.z
	return best


## No point of the hurt box is further than this from the unit's position, on the flat. For a unit with no
## enabled hurt shape 0, since flat_hit_distance_sq measures to its position then.
func flat_hit_reach() -> float:
	var reach := 0.0
	for shape_node in _hurt_shapes:
		var shape := shape_node.shape
		if shape_node.disabled or shape == null:
			continue
		var xform := shape_node.global_transform
		var half := Vector3.ZERO
		var round_part := 0.0
		if shape is BoxShape3D:
			half = (shape as BoxShape3D).size * 0.5
		elif shape is SphereShape3D:
			round_part = (shape as SphereShape3D).radius
		elif shape is CapsuleShape3D:
			round_part = (shape as CapsuleShape3D).radius
			half.y = maxf(0.0, (shape as CapsuleShape3D).height * 0.5 - round_part)
		elif shape is CylinderShape3D:
			round_part = (shape as CylinderShape3D).radius
			half.y = (shape as CylinderShape3D).height * 0.5
		var b := xform.basis
		var out := Vector2(xform.origin.x - global_position.x, xform.origin.z - global_position.z).length() \
				+ half.x * Vector2(b.x.x, b.x.z).length() + half.y * Vector2(b.y.x, b.y.z).length() \
				+ half.z * Vector2(b.z.x, b.z.z).length() \
				+ round_part * maxf(b.x.length(), maxf(b.y.length(), b.z.length()))
		reach = maxf(reach, out)
	return reach


## True for an elite outside the tutorial: it has the elite part of its skill.
func has_elite_skill() -> bool:
	if not is_elite:
		return false
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	return run_state == null or not run_state.is_tutorial


## Factor on the size of this unit's skills (SkillEnemy makes an elite's bigger).
func skill_size_mult() -> float:
	return 1.0


func get_explode_radius() -> float:
	return data.explode_radius * skill_size_mult() if data != null else 0.0


## Blast damage of this unit: explode_damage scaled by the wave damage multiplier.
func get_explode_damage() -> int:
	if data == null or data.explode_damage <= 0:
		return 0
	return maxi(1, int(round(float(data.explode_damage) * wave_dmg_mult)))


func is_fuse_lit() -> bool:
	return _fuse_timer >= 0.0


## Starts the wind-up before a blast: the red ring for explode_windup and the lit bomb.
func _light_fuse() -> void:
	_fuse_timer = maxf(0.0, data.explode_windup)
	velocity.x = 0.0
	velocity.z = 0.0
	_blast_telegraph_pos = global_position
	send_area_warning(&"explode", _blast_telegraph_pos, get_explode_radius(), data.explode_windup)
	_set_model_flag(&"set_fuse", true)


## Ends a lit fuse or a pending Captain blast with no blast: the bomb goes dark and the red ring is
## cancelled, so the player is not told to dodge a blast that never comes. No-op when neither.
func _cancel_blast() -> void:
	if not is_fuse_lit() and not blast_pending:
		return
	_fuse_timer = -1.0
	blast_pending = false
	_set_model_flag(&"set_fuse", false)
	EventBus.telegraph_cancelled.emit(&"explode", _blast_telegraph_pos)


func _notification(what: int) -> void:
	# Freed while the fuse is lit or the blast is pending (wave cleanup, scene exit): no blast comes.
	if what == NOTIFICATION_EXIT_TREE:
		_cancel_blast()
		_cancel_swing_mark()


## Captures the bomb's world position under Model before detonation side effects or fallback height.
## Keeps the bomb's XZ but never lets the origin sit below explosion_min_height above the unit.
func _get_explosion_position() -> Vector3:
	var model := get_node_or_null(^"Model")
	if model != null:
		var bomb := model.find_child("Bomb", true, false) as Node3D
		if bomb != null:
			var pos := bomb.global_position
			pos.y = maxf(pos.y, global_position.y + explosion_min_height)
			return pos
	return global_position + Vector3.UP * explosion_fallback_height


## Deals explode_damage (BLAST) in explode_radius around the unit to the commander in Frontline,
## every tower (wall slots included) and the Fortress. Never to other units. The
## commander takes nothing while dodging or in Commander mode (its own damage rules).
func detonate() -> Array[Node3D]:
	var hits: Array[Node3D] = []
	var tree := get_tree() if is_inside_tree() else null
	if tree == null or data == null:
		return hits
	var radius: float = get_explode_radius()
	var center := global_position
	var explosion_pos := _get_explosion_position()
	var amount := get_explode_damage()
	var targets: Array[Node3D] = []
	for foe in BattleSide.foes(tree, is_ally):
		if _get_distance_to_target(foe, center) <= radius:
			targets.append(foe)
	var buildings: Array[StringName] = []
	if not is_ally:
		buildings = [&"tower", &"fortress"]
	for grp in buildings:
		for node in tree.get_nodes_in_group(grp):
			var n3d := node as Node3D
			if n3d == null or not is_instance_valid(n3d) or targets.has(n3d):
				continue
			if _get_distance_to_target(n3d, center) <= radius:
				targets.append(n3d)
	for tgt in targets:
		if not tgt.has_method(&"take_damage"):
			continue
		var dir := tgt.global_position - center
		dir.y = 0.0
		var hit_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector3.ZERO
		# Only the commander is pushed by the blast (explode_knockback of the Bomber and the Captain).
		var kb: float = data.explode_knockback if _is_hero(tgt) else 0.0
		var blast := DamageInfo.new(amount, Enums.DamageType.PHYSICAL, self, kb, hit_dir)
		blast.is_area = true
		tgt.take_damage(blast)
		hits.append(tgt)
	_set_model_flag(&"set_fuse", false)
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.hide()
	EventBus.enemy_exploded.emit(explosion_pos, radius, center)
	EventBus.screen_shake_requested.emit(0.3, &"explode")
	blast_pending = false
	blast_done.emit()
	return hits


## The fuse of a Suicide Squad ran out: the blast, then the unit is gone with no gold, XP,
## prestige or kill (it was not killed). The wave still counts it as gone.
func _self_destruct() -> void:
	_fuse_timer = -1.0
	detonate()
	if is_dead:
		return
	self_destructed = true
	is_dead = true
	_release_melee_slot()
	remove_from_group(&"enemy")
	collision_layer = 0
	collision_mask = 0
	if data != null and not in_hazard_room and not is_ally:
		_emit_died_without_reward()
	var old_state := current_state
	current_state = Enums.EnemyState.DEAD
	state_changed.emit(Enums.EnemyState.DEAD, old_state)
	set_physics_process(false)
	queue_free()


## A Captain killed: the blast comes explode_windup game seconds later where it fell.
func _schedule_death_blast() -> void:
	blast_pending = true
	_blast_telegraph_pos = global_position
	send_area_warning(&"explode", _blast_telegraph_pos, get_explode_radius(), data.explode_windup)
	_set_model_flag(&"set_fuse", true)
	var tree := get_tree() if is_inside_tree() else null
	if tree == null or data.explode_windup <= 0.0:
		detonate()
		return
	tree.create_timer(data.explode_windup, false, true).timeout.connect(_on_death_blast_timeout)


func _on_death_blast_timeout() -> void:
	if blast_pending:
		detonate()


## Calls a trait effect (set_invulnerable, set_reviving) on the model under Model, when it has one.
func _set_model_flag(method: StringName, on: bool) -> void:
	var model := get_node_or_null(^"Model")
	if model == null:
		return
	for child in model.get_children():
		if child.has_method(method):
			child.call(method, on)


func can_be_recycled() -> bool:
	return not in_hazard_room and not is_ally


func can_be_culled() -> bool:
	return not in_hazard_room and not is_ally


## Bosses keep their own stuck handling, are never sent back or removed and never go into FRENZY.
func is_boss() -> bool:
	return data is BossData


## The marker shown on a unit still alive a while after the wave's last spawn. Once per unit.
func mark_straggler() -> void:
	if is_dead or straggler_marked:
		return
	straggler_marked = true
	EventBus.straggler_marker_shown.emit(self)


## FRENZY for a unit still alive late in the wave: faster, goes for the Fortress only, ignores taunt
## and the waiting slots. For good: nothing turns it off. A unit still spawning or staggered gets
## the flag now and walks in FRENZY when that ends.
func enter_frenzy() -> void:
	if is_dead or is_frenzied or is_boss():
		return
	_clear_taunt_flags()
	taunt_timer = 0.0
	breaking_through = false
	if current_state == Enums.EnemyState.SPAWN or current_state == Enums.EnemyState.STAGGER:
		is_frenzied = true
		speed_multiplier = wave_speed_mult * GameConfig.frenzy_speed_mult
		EventBus.frenzy_started.emit(self)
		return
	change_state(Enums.EnemyState.FRENZY)


## Removes the unit with no gold, prestige or kill. The wave counts it as gone, so the wave can
## end. False for a boss or a unit already dead. reason is STUCK or HARD_CAP, for the log.
func cull(reason: StringName) -> bool:
	if is_dead or not can_be_culled():
		return false
	if reason == &"STUCK":
		stuck_cull_count += 1
	_log_stuck_event(4 if reason == &"STUCK" else 0, reason)
	_cancel_blast()
	_cancel_swing_mark()
	is_dead = true
	_release_melee_slot()
	remove_from_group(&"enemy")
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	_emit_died_without_reward()
	current_state = Enums.EnemyState.DEAD
	var model := get_node_or_null(^"Model") as Node3D
	# A stuck unit that is sent away sinks into the ground in a puff of dust.
	if reason == &"STUCK" and model != null and is_inside_tree():
		play_relocate_dust(global_position)
		var tween := create_tween()
		tween.tween_property(model, ^"position:y", model.position.y - 2.0, SINK_TIME)
		tween.tween_callback(queue_free)
	elif reason == BOSS_GONE_WITH and is_inside_tree():
		UnitVanish.play(self)
	else:
		queue_free()
	return true


## Units of its wave it still has to let out, for a body that holds some.
func units_held() -> int:
	return 0


## Goes with the boss of its wave: gone at once for the game, with nothing paid, while its body comes apart. False
## for a boss or a unit already dead.
func go_with_boss() -> bool:
	return cull(BOSS_GONE_WITH)


## Sends the unit back to a random point of the spawn zone to walk the lane again. HP, buffs,
## rewards and FRENZY stay; the wave budget is not refunded. False for a boss or a dead unit.
func recycle() -> bool:
	if is_dead or not can_be_recycled():
		return false
	recycle_count += 1
	_log_stuck_event(3, &"RECYCLE")
	_release_melee_slot()
	var wm := get_tree().get_first_node_in_group(&"wave_manager") if is_inside_tree() else null
	var point: Vector3 = FALLBACK_SPAWN_POINT
	if wm != null and wm.has_method(&"random_spawn_zone_point"):
		point = wm.call(&"random_spawn_zone_point", spawn_wave)
	_relocate(point)
	velocity = Vector3.ZERO
	_charge_detour_until = -INF
	_following_charge_lane = false
	_has_safe_velocity = false
	breaking_through = false
	_reset_stuck_tracking()
	stuck_tier = 0
	current_target = null
	has_target_position = false
	change_state(Enums.EnemyState.SPAWN)
	return true


## Watches a walking unit for lack of progress along its path and climbs the ladder: a new path
## first, then back to the spawn zone, then removed once it was sent back recycle_max times.
## Queueing, attacking, staggering, spawning and being blocked by the commander never count.
func _update_stuck_ladder(delta: float) -> void:
	# The room is an open arena with only the commander to reach; the ladder is for the lane.
	if is_dead or is_boss() or in_hazard_room or is_ally:
		return
	_stuck_clock += delta
	if _stuck_clock < STUCK_CHECK_INTERVAL:
		return
	var step := _stuck_clock
	_stuck_clock = 0.0
	check_stuck(step)


## One check of the stuck ladder covering step game seconds. Runs every STUCK_CHECK_INTERVAL.
func check_stuck(step: float) -> void:
	if is_dead or is_boss() or _check_fall():
		return
	if _drop_unreachable_hero(step):
		return
	if not _is_stuck_tracked():
		_reset_stuck_tracking()
		return
	_check_blocked_path()
	var remaining := _remaining_path_length()
	var target_id := current_target.get_instance_id() if is_instance_valid(current_target) else 0
	if target_id != _stuck_target_id or _stuck_anchor == INF:
		_stuck_target_id = target_id
		_start_stuck_window(remaining)
		return
	if _arrived(remaining):
		_start_stuck_window(remaining)
		return
	if _stuck_anchor - remaining >= GameConfig.stuck_progress_min:
		_normal_progress_time += step
		if _normal_progress_time >= GameConfig.stuck_reset_time:
			stuck_tier = 0
		_start_stuck_window(remaining)
		return
	_stuck_window += step
	var limit := GameConfig.stuck_detect_time if stuck_tier == 0 else GameConfig.stuck_escalate_time
	if _stuck_window < limit - 0.001:
		return
	stuck_detections += 1
	_normal_progress_time = 0.0
	if stuck_tier == 0 and stuck_detections < STUCK_DETECTIONS_TO_RECYCLE:
		stuck_tier = 1
		_log_stuck_event(1, &"REPATH")
		# Setting the target again always asks the agent for a new path.
		nav.target_position = nav.target_position
		_start_stuck_window(remaining)
	elif recycle_count >= GameConfig.recycle_max:
		cull(&"STUCK")
	else:
		recycle()


## A unit running after a hero it has no path to walks to the nearest point of the mesh and stands
## there pressed against whatever lies between, for the whole chase (the stuck ladder leaves a hero
## chase alone, as a hero keeping its distance is not being stuck). Once the hero has been out of
## reach for HERO_UNREACHABLE_GIVE_UP seconds the unit drops the chase and takes its lane again;
## it is not moved or removed. True when it did.
func _drop_unreachable_hero(step: float) -> bool:
	var chasing := current_state == Enums.EnemyState.CHASE \
			or (current_state == Enums.EnemyState.WAIT and _wait_phase == WaitPhase.WALKING_IN)
	if not chasing or spawn_grace or not _is_hero(current_target) or not _has_navmesh() or nav.is_target_reachable():
		_hero_unreachable_time = 0.0
		return false
	_hero_unreachable_time += step
	if _hero_unreachable_time < HERO_UNREACHABLE_GIVE_UP:
		return false
	_hero_unreachable_time = 0.0
	release_commander_aggro()
	return true


func _is_stuck_tracked() -> bool:
	if spawn_grace or not (current_state == Enums.EnemyState.ADVANCE or current_state == Enums.EnemyState.CHASE
			or current_state == Enums.EnemyState.FRENZY):
		return false
	if not (is_instance_valid(current_target) or has_target_position):
		return false
	# Running after the hero is not being stuck: a hero keeping its distance would otherwise get the
	# unit removed, and the chase ends on its own (player_chase_budget).
	if _is_hero(current_target):
		return false
	return not _is_blocked_by_commander()


## A commander standing right in front of the unit. Waiting behind it is not being stuck.
func _is_blocked_by_commander() -> bool:
	for hero: Node3D in Heroes.all(get_tree()):
		if hero != current_target and _stands_in_the_way(hero):
			return true
	return false


func _stands_in_the_way(cmd: Node3D) -> bool:
	var to_cmd := cmd.global_position - global_position
	to_cmd.y = 0.0
	if to_cmd.length() > COMMANDER_BLOCK_RADIUS:
		return false
	var heading := nav.get_next_path_position() - global_position
	heading.y = 0.0
	if heading.length_squared() < 0.001:
		heading = nav.target_position - global_position
		heading.y = 0.0
	return heading.length_squared() < 0.001 or to_cmd.dot(heading) > 0.0


func _arrived(remaining: float) -> bool:
	var reach: float = data.attack_range if data != null else 1.5
	return remaining <= reach + STUCK_ARRIVE_MARGIN


func _start_stuck_window(remaining: float) -> void:
	_stuck_anchor = remaining
	_stuck_window = 0.0


func _reset_stuck_tracking() -> void:
	_stuck_anchor = INF
	_stuck_window = 0.0
	_stuck_target_id = 0


## Length left along the navmesh path to the target; the straight distance without a path.
func _remaining_path_length() -> float:
	var path := nav.get_current_navigation_path()
	var index := nav.get_current_navigation_path_index()
	if path.is_empty() or index < 0 or index >= path.size():
		var flat := nav.target_position - global_position
		flat.y = 0.0
		return flat.length()
	var here := global_position
	here.y = path[index].y
	var total := here.distance_to(path[index])
	for i in range(index, path.size() - 1):
		total += path[i].distance_to(path[i + 1])
	return total


func _has_navmesh() -> bool:
	if not is_inside_tree() or nav == null:
		return false
	var map := nav.get_navigation_map()
	return map.is_valid() and not NavigationServer3D.map_get_regions(map).is_empty()


## When no path reaches the target (buildings and the commander close a narrow point), the unit
## attacks the nearest ground tower to open a way, and goes back to its usual
## targets once a path to the Fortress exists again.
func _check_blocked_path() -> void:
	# A unit that chases the commander only never turns on a tower to open a way to the Fortress.
	if chase_commander_only or not _has_navmesh() or is_frenzied or _is_charger():
		return
	if breaking_through:
		if _fortress_reachable():
			breaking_through = false
			_find_best_target()
		return
	if nav.is_target_reachable() or _is_structure(current_target):
		return
	var structure := _find_breakthrough_structure()
	if structure != null:
		breaking_through = true
		set_target(structure)
		if current_state != Enums.EnemyState.CHASE:
			change_state(Enums.EnemyState.CHASE)


func _fortress_reachable() -> bool:
	var goal := _get_fortress_fallback_position()
	var fortress := _get_valid_fortress()
	if fortress != null:
		goal = _get_attack_point(fortress)
	var path := NavigationServer3D.map_get_path(nav.get_navigation_map(), global_position, goal, true, nav.navigation_layers)
	if path.is_empty():
		return false
	var end := path[path.size() - 1]
	return Vector2(end.x - goal.x, end.z - goal.z).length() <= nav.target_desired_distance + STUCK_ARRIVE_MARGIN


func _is_structure(t: Node3D) -> bool:
	return is_instance_valid(t) and t.is_in_group(&"tower")


## The nearest ground tower by straight distance, in any direction. Wall towers are
## out of reach from the lane and never chosen.
func _find_breakthrough_structure() -> Node3D:
	_update_node_cache()
	var best: Node3D = null
	var best_dist := INF
	for list: Array[Node] in [_cached_towers]:
		for node in list:
			var n := node as Node3D
			if n == null or not is_instance_valid(n) or not _is_target_valid(n) or _is_wall_tower(n):
				continue
			var d := global_position.distance_to(n.global_position)
			if d < best_dist:
				best_dist = d
				best = n
	return best


func _is_wall_tower(n: Node3D) -> bool:
	if n.is_in_group(&"tower_wall"):
		return true
	if "slot" in n and n.slot != null and "zone" in n.slot:
		return n.slot.zone == Enums.SlotZone.WALL
	return n.global_position.y >= 2.5


## Off the map: back to the nearest navmesh point behind the fall. The second fall in the wave
## sends the unit back to the spawn zone instead.
func _check_fall() -> bool:
	if global_position.y > FALL_HEIGHT:
		return false
	_fall_count += 1
	if _fall_count >= 2 or not _has_navmesh():
		if recycle_count >= GameConfig.recycle_max:
			cull(&"STUCK")
		else:
			recycle()
		return true
	var behind := global_position + Vector3(1.0, 0.0, 0.0)
	behind.y = 0.0
	_relocate(NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), behind))
	velocity = Vector3.ZERO
	_log_stuck_event(0, &"FELL")
	return true


## After a knockback: back onto the navmesh when it carried the unit off it.
func _snap_to_navmesh() -> void:
	if not _has_navmesh():
		return
	var closest := NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), global_position)
	var off := Vector2(closest.x - global_position.x, closest.z - global_position.z).length()
	if off <= NAVMESH_SNAP_DISTANCE:
		return
	var dest := Vector3(closest.x, maxf(closest.y, global_position.y), closest.z)
	if off > SNAP_SLIDE_MAX:
		_relocate(dest)
	elif is_inside_tree():
		create_tween().tween_property(self, ^"global_position", dest, SNAP_SLIDE_TIME)
	else:
		global_position = dest


## Moves the unit for the anti-stuck rules with a puff of dust where it leaves and where it lands,
## and the model popping back in, so the jump reads as a move and not as a glitch.
func _relocate(pos: Vector3) -> void:
	play_relocate_dust(global_position)
	global_position = pos
	play_relocate_dust(pos)
	_pop_model_in()


func play_relocate_dust(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var root := get_tree().current_scene
	if root == null:
		return
	var fx := RELOCATE_DUST.instantiate() as Node3D
	root.add_child(fx)
	fx.global_position = pos
	for child in fx.get_children():
		if child is CPUParticles3D:
			(child as CPUParticles3D).emitting = true
	get_tree().create_timer(1.0, false).timeout.connect(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free())


func _pop_model_in() -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model == null or not is_inside_tree():
		return
	var base := model.scale
	model.scale = base * 0.2
	create_tween().tween_property(model, ^"scale", base, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## tier 1 new path, 3 sent back, 4 removed as stuck, 0 other events (hard cap, fall). Sent back,
## removed and the hard cap go to the log for the exported error log.
func _log_stuck_event(tier: int, reason: StringName) -> void:
	var type_id: StringName = data.id if data != null else &""
	if tier > 0:
		EventBus.stuck_event_logged.emit(tier, type_id, global_position, spawn_wave)
	if tier >= 3 or reason == &"HARD_CAP":
		var run_state := get_tree().get_first_node_in_group(&"run_state") if is_inside_tree() else null
		var run_seed: int = int(run_state.get(&"run_seed")) if run_state != null else 0
		Log.warn("nav", "%s %s at %s, wave %d, state %s, nav left %.1f m, frenzy %s, seed %d", [
			reason, type_id, global_position, spawn_wave, Enums.EnemyState.keys()[current_state],
			_remaining_path_length(), is_frenzied, run_seed])
 
## Apply wave scale factors at spawn time. Immutable while alive.
func apply_wave_scale(hp_mult: float, dmg_mult: float, p_speed_mult: float, wave_num: int = 1, p_scale_config: ScaleConfig = null) -> void:
	spawn_wave = wave_num
	wave_hp_mult = hp_mult
	wave_dmg_mult = dmg_mult
	wave_speed_mult = p_speed_mult
	if p_scale_config != null:
		scale_config = p_scale_config

	if is_frenzied:
		speed_multiplier = wave_speed_mult * GameConfig.frenzy_speed_mult
	else:
		speed_multiplier = wave_speed_mult

	if data != null:
		var s_hp: int = data.get_scaled_hp(hp_mult)
		if health != null:
			health.max_hp = s_hp
			health.hp = s_hp
		scaled_damage = data.get_scaled_damage(dmg_mult)
 
## Makes a unit about to spawn an elite: size times its own scale and the purple aura. Its HP and
## damage come from the wave scale the spawner applies with the elite factors.
func make_elite(size: float) -> void:
	if is_boss():
		return
	is_elite = true
	scale *= size
	if _markers != null:
		_markers.refresh()

## Radius and height of the elite column around this unit, in its own space.
func elite_aura_size() -> Vector2:
	return Vector2(UnitMarkers.ELITE_AURA_RADIUS, UnitMarkers.ELITE_AURA_HEIGHT)


## Puts a curse card on a unit about to spawn, after its wave scale. Bosses never carry one and a
## unit keeps the first card it got. The speed factor goes into wave_speed_mult so every later
## speed recalculation keeps it.
func apply_curse(mod: WaveModifierData) -> void:
	if mod == null or curse != null or is_boss():
		return
	curse = mod
	wave_speed_mult *= mod.speed_mult
	if _markers != null:
		_markers.refresh()
	if is_frenzied:
		speed_multiplier = wave_speed_mult * GameConfig.frenzy_speed_mult
	else:
		speed_multiplier = wave_speed_mult
 
## A frozen unit whose target is lost or that has to wait its turn does not walk off: it chooses anew once it has thawed.
func _is_held_by_ice(new_state: Enums.EnemyState) -> bool:
	if frozen_timer <= 0.0 or stagger_timer <= 0.0 or current_state != Enums.EnemyState.STAGGER:
		return false
	return new_state in [Enums.EnemyState.ADVANCE, Enums.EnemyState.CHASE, Enums.EnemyState.WAIT]


func change_state(new_state: Enums.EnemyState) -> void:
	if current_state == new_state or _is_held_by_ice(new_state):
		return
	var old_state := current_state
	current_state = new_state
	_cancel_swing_mark()
	_aiming_swing = false
	_swing_commit = -1.0
	_run_dir = Vector3.ZERO
	_restart_avoidance = true
	state_changed.emit(new_state, old_state)
 
	match new_state:
		Enums.EnemyState.SPAWN:
			spawn_grace = true
			is_in_spawn_zone = true
			spawn_grace_timer = 0.0
			_play_locomotion_anim()
		Enums.EnemyState.ADVANCE:
			_retarget_timer = 0.0
			_play_locomotion_anim()
		Enums.EnemyState.CHASE:
			_retarget_timer = 0.0
			_play_locomotion_anim()
		Enums.EnemyState.ATTACK:
			if rush_active and current_target != null and is_instance_valid(current_target) \
					and current_target.is_in_group(&"fortress"):
				end_rush(false)
			attack_windup_timer = 0.0
			attack_recovery_timer = 0.0
			is_attacking_active = false
			velocity = Vector3.ZERO
			_play_attack_anim()
		Enums.EnemyState.STAGGER:
			play_anim(&"general/Hit_B", 1.0)
		Enums.EnemyState.WAIT:
			wait_timer = 0.0
			_wait_phase = WaitPhase.NOT_MOVED
			_path_timer = PATH_UPDATE_INTERVAL  # aim at the wait ring on the first WAIT frame
			velocity = Vector3.ZERO
			play_anim(&"general/Idle_B", 1.0)
		Enums.EnemyState.FRENZY:
			if not is_frenzied:
				is_frenzied = true
				EventBus.frenzy_started.emit(self)
			speed_multiplier = wave_speed_mult * GameConfig.frenzy_speed_mult
			_play_locomotion_anim()
			_find_default_target()
		Enums.EnemyState.DEAD:
			set_physics_process(false)
			velocity = Vector3.ZERO
			_end_aloft()
			_hide_stun_halo()
			_thaw()
			if not melts_away:
				_play_death_anim()
 
func _physics_process(delta: float) -> void:
	if is_dead:
		return
	# A tower sold, rebuilt or torn down since the last tick: nothing below may be handed the freed node.
	if not is_instance_valid(current_target):
		current_target = null
	if not _has_rested and crowd_ticks != null and crowd_ticks.lets_rest(self):
		_rest_tick(delta)
		return
	_ticks_covered = 2 if _has_rested else 1
	_has_rested = false
	delta *= _ticks_covered
	# Arena units run on arena time while the boss fight is in the Hazard room.
	var time_factor := TimeManager.arena_scale_for(self)
	_apply_arena_time_factor(time_factor)
	delta *= time_factor
	if is_reviving:
		_tick_revive(delta)
		return
	_tick_invuln(delta)
	_tick_sword_nudge(delta)
	if is_fuse_lit():
		velocity.x = 0.0
		velocity.z = 0.0
		_fuse_timer -= delta
		if _fuse_timer <= 0.0:
			_self_destruct()
		return
 
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0
 
	_update_timers(delta)
	_following_charge_lane = false
	_update_march(delta)
	_update_state(delta)
	_update_stuck_ladder(delta)
	_apply_avoidance(delta)
	if _pulled and _nudge_timer > 0.0:
		# Pulled in by a skill: the unit keeps its walk clip but takes no steps of its own.
		velocity.x = 0.0
		velocity.z = 0.0
	var charging := _is_charger() and not spawn_grace and Vector2(velocity.x, velocity.z).length_squared() > 0.001
	_move_scaled(time_factor)
	if charging:
		_check_charge_contacts()


## True while the unit only walks or waits, so a tick can pass without it (CrowdTicks). Override for a unit
## with something of its own that has to run every tick.
func can_rest_tick() -> bool:
	match current_state:
		Enums.EnemyState.SPAWN, Enums.EnemyState.ADVANCE, Enums.EnemyState.CHASE, Enums.EnemyState.WAIT, Enums.EnemyState.FRENZY:
			return not (is_boss() or is_reviving or is_fuse_lit() or _is_charger()) \
					and _nudge_timer <= 0.0 and poise_break_timer <= 0.0 and is_on_floor()
	return false


## Lets a tick pass: the unit only keeps going the way it went. Against a wall it stands, and the next tick
## takes both steps, sliding along it.
func _rest_tick(delta: float) -> void:
	_has_rested = true
	_has_glided = not is_on_wall()
	if _has_glided and (velocity.x != 0.0 or velocity.z != 0.0):
		global_position += Vector3(velocity.x, 0.0, velocity.z) * delta * _arena_time_factor


## The share of the way to where it faces that a unit turns in this tick.
func _turn_share() -> float:
	return 0.2 if _ticks_covered == 1 else 0.36


## move_and_slide on arena time: the step shrinks with the factor, the speed the unit keeps does not. After a
## tick the unit stood still in, the step is that much longer.
func _move_scaled(time_factor: float) -> void:
	var step := minf(time_factor, 1.0) * (1 if _has_glided else _ticks_covered)
	_has_glided = false
	if step == 1.0:
		move_and_slide()
		return
	velocity *= step
	move_and_slide()
	if step > 0.0:
		velocity /= step


## Animations follow arena time too. Only touches the player when the factor changed.
func _apply_arena_time_factor(time_factor: float) -> void:
	if is_equal_approx(time_factor, _arena_time_factor):
		return
	_arena_time_factor = time_factor
	_update_anim_speed()


func _is_charger() -> bool:
	return data != null and data.is_charger and rush_active


## Ground speed with every factor: wave, frenzy, slow, the spawn rush and the lane march.
func _move_speed() -> float:
	var rush: float = data.spawn_rush_speed_mult if (data != null and rush_active) else 1.0
	var speed: float = (data.move_speed if data else 3.5) * rush
	if mode_speed_limit > 0.0:
		speed = minf(speed, mode_speed_limit)
	return speed * speed_multiplier * get_slow_factor() * _march_mult * weather_mult(&"enemy_speed_mult")


## Eases _march_mult toward the speed factor the lane march asks for now (1.0 off the march), so a
## unit speeds up and slows down over a third of a second and does not jump.
func _update_march(delta: float) -> void:
	_march_mult = move_toward(_march_mult, _march_target_mult(), MARCH_EASE_RATE * delta)


## Factor on the unit's own speed for the lane march: GameConfig.lane_march_mult with this unit's
## jitter, for a unit walking its lane with no fight near.
## Only units the wave manager put on a lane march; bosses, chargers, FRENZY, Hazard room units and units after the hero do not.
func _march_target_mult() -> float:
	if GameConfig.lane_march_mult <= 1.0 or data == null:
		return 1.0
	# A unit walking its lane is in ADVANCE, or in CHASE after the Fortress or a tower; one after the hero is not on the march.
	var walking := current_state == Enums.EnemyState.ADVANCE \
			or (current_state == Enums.EnemyState.CHASE and not _is_hero(current_target))
	if not walking or spawn_grace or lane_path == null or is_boss() \
			or rush_active or is_frenzied or in_hazard_room or besieging or breaking_through \
			or provoked_by_player or taunted_by_player or hero_mode == HeroMode.CHASE:
		return 1.0
	if not is_instance_valid(_march_fortress):
		_march_fortress = get_tree().get_first_node_in_group(&"fortress") as Node3D
	if _march_fortress != null and _flat_distance_to(_march_fortress) <= GameConfig.lane_march_end_distance:
		return 1.0
	if Heroes.any_within(get_tree(), global_position, data.aggro_range + GameConfig.lane_march_hero_margin):
		return 1.0
	return maxf(1.0, GameConfig.lane_march_mult * (1.0 + _march_jitter_value()))


## This unit's share of lane_march_jitter, drawn once from its own seed (set by the spawner from the
## run seed), so a run replays the same.
func _march_jitter_value() -> float:
	if is_nan(_march_jitter):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([hero_rng.seed, "march"])
		_march_jitter = rng.randf_range(-GameConfig.lane_march_jitter, GameConfig.lane_march_jitter)
	return _march_jitter


func _flat_distance_to(node: Node3D) -> float:
	var d := node.global_position - global_position
	d.y = 0.0
	return d.length()


## The rush ends at the first contact with the hero or the Fortress; the unit then walks and fights
## like any melee unit. Contact with the hero counts as spotting it: the unit chases it.
func end_rush(hit_hero: bool) -> void:
	# The Hazard room keeps its charge-only Brute: there is no Fortress to rush to.
	if not rush_active or in_hazard_room:
		return
	rush_active = false
	_charge_detour_until = -INF
	_following_charge_lane = false
	if hit_hero and _uses_hero_rolls():
		_hero_roll_ready_at = life_timer + GameConfig.player_roll_cooldown
		_start_hero_chase()


func _check_charge_contacts() -> void:
	if not in_hazard_room:
		for index in get_slide_collision_count():
			var tower := get_slide_collision(index).get_collider() as Tower
			if tower != null:
				_hit_charge_tower(tower)

	if TimeManager.game_time < _charge_hit_ready_at:
		return
	if not is_inside_tree() or not is_instance_valid(_body_shape) or _body_shape.shape == null:
		return
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return
	if _charge_query == null:
		_charge_query = PhysicsShapeQueryParameters3D.new()
		_charge_query.collision_mask = CHARGE_COMMANDER_MASK
	_charge_query.shape = _body_shape.shape
	_charge_query.transform = _body_shape.global_transform
	for result in world.direct_space_state.intersect_shape(_charge_query):
		var commander := result.get("collider") as Node3D
		if commander != null and commander.is_in_group(&"commander"):
			_hit_charge_commander(commander)
	# An ally's body lies on no layer of its own: it is run over when it stands in the way.
	for ally in allies:
		if is_instance_valid(ally) and not ally.is_dead and _get_distance_to_target(ally, global_position) <= data.agent_radius + 0.3:
			_hit_charge_commander(ally)


func _hit_charge_tower(tower: Tower) -> void:
	if not is_instance_valid(tower) or tower.is_queued_for_deletion() or tower.is_in_group(&"tower_wall"):
		return
	if tower.health == null or tower.health.hp <= 0:
		return
	var lane := _get_lane()
	if lane != null:
		var tower_offset := lane.curve.get_closest_offset(lane.to_local(tower.global_position))
		_charge_detour_until = maxf(_charge_detour_until, tower_offset + data.attack_range)
	var id := tower.get_instance_id()
	if _charge_impacts.has(id):
		return
	_charge_impacts[id] = true
	# Scaled like every other hit of the wave; the tower then moves it to the structure curve.
	var impact := maxi(1, int(round(float(data.impact_damage) * wave_dmg_mult)))
	tower.take_damage(DamageInfo.new(impact, data.damage_type, self))
	_sound_attack(&"enemy_siege")


func _hit_charge_commander(commander: Node3D) -> void:
	if TimeManager.game_time < _charge_hit_ready_at or not is_instance_valid(commander) or not commander.has_method(&"take_damage"):
		return
	if commander.is_queued_for_deletion() or commander.get(&"is_dead") == true \
			or (commander.has_method(&"is_in_town") and commander.is_in_town()):
		return
	# Allies stand in the way too, and they have no dodge.
	if commander.get(&"is_dodging") == true:
		return
	_charge_hit_ready_at = TimeManager.game_time + GameConfig.charge_commander_cooldown
	var hit_direction := commander.global_position - global_position
	hit_direction.y = 0.0
	hit_direction = hit_direction.normalized() if not hit_direction.is_zero_approx() else Vector3.FORWARD
	var damage := scaled_damage if scaled_damage > 0 else data.base_damage
	commander.take_damage(DamageInfo.new(damage, data.damage_type, self, data.impact_knockback, hit_direction))
	end_rush(true)
 
func is_effect_warded() -> bool:
	return effect_ward_left > 0.0


## Keeps every effect off the unit for the next seconds, and rids it of those already on it.
func hold_effect_ward(seconds: float) -> void:
	if is_dead or seconds <= 0.0 or ward_off_left > 0.0:
		return
	if not is_effect_warded():
		_shake_off_effects()
	effect_ward_left = maxf(effect_ward_left, seconds)


func _shake_off_effects() -> void:
	_slows.clear()
	wound_timer = 0.0
	wound_pct = 0.0
	mark_timer = 0.0
	mark_pct = 0.0
	shock_timer = 0.0
	shock_stacks = 0
	weaken_timer = 0.0
	weaken_pct = 0.0
	_heal_cuts.clear()
	_refresh_heal_cut()
	burn_timer = 0.0
	_laser_fires.clear()
	stagger_timer = 0.0
	_nudge_timer = 0.0
	_pulled = false
	if taunted_by_player:
		_clear_taunt_flags()
		taunt_timer = 0.0
		_find_best_target()


## Slows the unit by pct (0.2 = 20% slower) for duration game seconds. A new hit only refreshes
## the slow, it never adds up. Refused for bosses, so no ice shows on them either (WeaponFxManager), for dead or
## spawning units and when the hit cannot hurt the unit (resist 0). damage_type -1 is a hit with no type (a tower's), checked against
## get_untyped_resist.
func apply_slow(pct: float, duration: float, damage_type: int = -1, source: StringName = &"other") -> bool:
	if net_link != null:
		return net_link.send_effect(CoopProtocol.Effect.SLOW, pct, duration, Vector3.ZERO, damage_type, source)
	if is_dead or spawn_grace or is_boss() or is_in_group(&"boss") or is_effect_warded() or duration <= 0.0 or pct <= 0.0:
		return false
	var resist := get_untyped_resist() if damage_type < 0 else float(call(&"get_resist", damage_type))
	if resist <= 0.0:
		return false
	_slows[source] = {"pct": clampf(pct, 0.0, 1.0), "left": duration}
	return true


#region Answers of the commander's passive cards
## Takes away what keeps hits or effects off the unit (invulnerable, a ward, an effect ward) and keeps new wards off
## for seconds. True when there was something to take.
func break_guard(seconds: float) -> bool:
	if is_dead or seconds <= 0.0:
		return false
	var had := is_invulnerable() or has_ward or is_effect_warded()
	if is_invulnerable():
		_invuln_timer = 0.0
		_set_model_flag(&"set_invulnerable", false)
	if has_ward:
		_spend_ward()
	effect_ward_left = 0.0
	ward_off_left = maxf(ward_off_left, seconds)
	if had:
		EventBus.enemy_guard_broken.emit(self)
	return had


## Brings a unit that holds on to something high (a tower, a pillar) down to the floor. True when it was up there. Override
## for a unit that climbs.
func pull_down() -> bool:
	return false


## True while it throws itself at something: a charge, a pounce, a leap, a lit fuse. Override for a skill of its own.
func is_lunging() -> bool:
	return not is_dead and (rush_active or is_fuse_lit())


## Stops a lunge where it is and freezes the unit for seconds when it can be frozen. True when a lunge was stopped.
func break_lunge(seconds: float) -> bool:
	if net_link != null:
		return net_link.is_lunging() and net_link.send_effect(CoopProtocol.Effect.LUNGE, seconds, 0.0)
	if is_dead or spawn_grace or is_boss() or is_effect_warded() or not is_lunging():
		return false
	_cut_lunge()
	stun_immunity_timer = 0.0
	apply_freeze(seconds)
	return true


## Ends the lunge itself. Override together with is_lunging.
func _cut_lunge() -> void:
	end_rush(false)
	if is_fuse_lit():
		_cancel_blast()


## True while it casts or draws a long shot that can be cut short. Override.
func is_channeling() -> bool:
	return false


## Cuts that short: it has to wait for the whole of its rest and start over. Override together with is_channeling.
func interrupt_channel() -> void:
	pass


## True when the unit does something as it dies that burning its body takes away.
func has_death_trick() -> bool:
	return data != null and (data.revive_count > 0 or data.explode_on_death or data.explode_on_contact)


## True while nothing can heal the unit.
func is_heal_sealed() -> bool:
	return health.heal_taken_mult <= 0.0


## Brings a hidden unit into the open for good.
func reveal() -> void:
	has_struck = true
#endregion


#region What a player's cards see of it, also when the server of a co-op run has the unit
func seems_lunging() -> bool:
	return net_link.is_lunging() if net_link != null else is_lunging()


func seems_channeling() -> bool:
	return net_link.is_channeling() if net_link != null else is_channeling()


func break_channel() -> void:
	if net_link != null:
		net_link.send_effect(CoopProtocol.Effect.CHANNEL, 0.0, 0.0)
	else:
		interrupt_channel()


## Shows a hidden unit and has one that sits up on something come down. True when it does.
func bring_down() -> bool:
	if net_link != null:
		net_link.send_effect(CoopProtocol.Effect.DOWN, 0.0, 0.0)
		return false
	reveal()
	return not is_dead and pull_down()


## Which of its models it wears, for a unit that changes them: each has clips of its own.
func model_number() -> int:
	return 0


## The blow that took its last HP, on a co-op client the last one heard of; null without one.
func last_blow() -> DamageInfo:
	return _last_blow


func remember_blow(info: DamageInfo) -> void:
	_last_blow = info
#endregion


## Whether one of these sources slows it now.
func is_slowed_by(sources: Array[StringName]) -> bool:
	return sources.any(func(source: StringName) -> bool: return _slows.has(source))


## 1.0 while not slowed, otherwise the share of speed that is left. Sources combine as
## x * (1 + y) * (1 + z) ...: x is the smallest slow among the active sources and y, z the others
## (frost sword 20% and the Bang gia card 30% give 0.2 * 1.3 = 26%). Never above 95%.
func get_slow_factor() -> float:
	return 1.0 - slow_total(_slows)


## True while the slow of this source is on the unit.
func has_slow(source: StringName) -> bool:
	return _slows.has(source)


static func slow_total(slows: Dictionary) -> float:
	var pcts: Array[float] = []
	for entry in slows.values():
		pcts.append(float(entry["pct"]))
	if pcts.is_empty():
		return 0.0
	pcts.sort()
	var total := pcts[0]
	for i in range(1, pcts.size()):
		total *= 1.0 + pcts[i]
	return minf(total, 0.95)


## Wound: the unit takes pct more damage for duration game seconds. A new hit only refreshes the
## time (and the share, when the card level went up); it never stacks.
func apply_wound(pct: float, duration: float) -> bool:
	if net_link != null:
		return net_link.send_effect(CoopProtocol.Effect.WOUND, pct, duration)
	if is_dead or is_effect_warded() or pct <= 0.0 or duration <= 0.0:
		return false
	wound_pct = pct
	wound_timer = duration
	return true


## Marks the unit for the commander: each call adds step to the extra damage it takes from them, up to
## cap, and starts the time over.
func apply_commander_mark(step: float, cap: float, duration: float) -> bool:
	if is_dead or is_effect_warded() or step <= 0.0 or duration <= 0.0:
		return false
	mark_pct = minf(mark_pct + step, cap)
	mark_timer = duration
	return true


## The unit deals pct less damage for duration game seconds. A new one only refreshes it, it never adds up.
func apply_weaken(pct: float, duration: float) -> bool:
	if is_dead or spawn_grace or is_effect_warded() or pct <= 0.0 or duration <= 0.0:
		return false
	weaken_pct = minf(pct, 1.0)
	weaken_timer = duration
	return true


## Multiplies what this unit's hits deal to the commander, the towers and the Fortress. Read when the hit
## lands, by whoever takes it.
func get_weaken_mult() -> float:
	return 1.0 - weaken_pct


## Factor of the weather on this unit for a WeatherData stat; one that fights for the commander is left alone.
func weather_mult(key: StringName) -> float:
	return 1.0 if is_ally else WeatherController.multiplier(self, key)


## Factor on every hit this unit deals: what weakens it, and the weather.
func get_hit_mult() -> float:
	return get_weaken_mult() * weather_mult(&"enemy_damage_mult")


## The unit gets pct less from every heal for duration game seconds. Sources never add up: the strongest
## one counts, and a weaker one takes over when it ends first. Bosses heal by their own rules and are left out.
func apply_heal_cut(pct: float, duration: float, source: StringName) -> bool:
	if net_link != null:
		return net_link.seal_healing(pct, duration, source)
	if is_dead or spawn_grace or is_boss() or is_effect_warded() or pct <= 0.0 or duration <= 0.0:
		return false
	_heal_cuts[source] = {"pct": minf(pct, 1.0), "left": duration}
	_refresh_heal_cut()
	return true


func _refresh_heal_cut() -> void:
	var cut := 0.0
	for entry: Dictionary in _heal_cuts.values():
		cut = maxf(cut, entry["pct"])
	health.heal_taken_mult = 1.0 - cut


## One more zap on the unit, which starts their time over; at limit zaps it is stunned and they start
## from nothing. None is added while the unit cannot be stunned (a boss, or just after a stun). Returns
## whether this one stunned it.
func add_shock(limit: int, duration: float, stun: float) -> bool:
	if is_dead or spawn_grace or is_boss() or is_in_group(&"boss") or is_effect_warded() \
			or stun_immunity_timer > 0.0 or limit <= 0 or duration <= 0.0:
		return false
	shock_stacks = mini(shock_stacks + 1, limit)
	shock_timer = duration
	# Refused in the middle of a charge or a leap: the zaps stay for the next one.
	# A copy of the server's unit (net_link) shows the zaps and leaves the stun to the server.
	if shock_stacks < limit or net_link == null and not apply_stun(stun):
		return false
	shock_stacks = 0
	shock_timer = 0.0
	return true


## Sets the unit on fire: raw_total damage spread evenly over duration game seconds, one tick per
## second through take_damage as a DoT hit. A new hit only resets the time left, it does not add
## damage. Refused under the same rules as apply_slow. from_skill is the fire of a skill, which is no hit of the
## sword. typeless is a tower's fire, which no resisted type reduces; a weaker fire of another kind does not put it out.
## cause names the ticks for the run statistics.
func apply_burn(raw_total: float, duration: float, damage_type: Enums.DamageType, source: Node = null, dealt_mult: float = 1.0,
		from_skill := false, typeless := false, cause: StringName = &"") -> bool:
	if net_link != null:
		# way.x says that it is the fire of a skill; its name goes along as the source.
		return net_link.send_effect(CoopProtocol.Effect.BURN, raw_total * dealt_mult, duration,
				Vector3.RIGHT if from_skill else Vector3.ZERO, damage_type, cause)
	if is_dead or spawn_grace or is_effect_warded() or duration <= 0.0 or raw_total <= 0.0:
		return false
	var resist := get_untyped_resist() if typeless else float(call(&"get_resist", damage_type))
	if resist <= 0.0:
		return false
	if burn_timer > 0.0 and burn_typeless and not typeless \
			and burn_per_tick * burn_dealt_mult > raw_total / duration * dealt_mult + 0.001:
		return false
	if burn_timer <= 0.0:
		_burn_clock = 0.0
	burn_per_tick = raw_total / duration
	burn_timer = duration
	burn_damage_type = damage_type
	burn_typeless = typeless
	burn_dealt_mult = dealt_mult
	_burn_cause = cause
	burn_source = source if is_instance_valid(source) else null
	_burn_from_commander = burn_source != null and burn_source.is_in_group(&"commander")
	_burn_from_skill = from_skill
	return true


## Puts the fire out when one of causes lit it.
func stop_burn_of(causes: Array[StringName]) -> void:
	if burn_timer > 0.0 and _burn_cause in causes:
		burn_timer = 0.0
		_burn_clock = 0.0


## A cannon's laser fire: per_second damage for duration seconds, kept apart per cannon (cannon_id ->
## {per_second, left}). The strongest fire counts whole, every other one the fire_share of the
## card. False when a stronger fire of another kind (the commander's sword, a skill) burns on.
## tower is null once that cannon fell, its id still names its fire.
func apply_laser_fire(per_second: float, duration: float, cannon_id: int, tower: Node = null) -> bool:
	if is_dead or spawn_grace or is_effect_warded() or duration <= 0.0 or per_second <= 0.0:
		return false
	_laser_fires[cannon_id] = {"per_second": per_second, "left": duration}
	var total := _laser_fire_total()
	if burn_timer > 0.0 and not burn_typeless and burn_per_tick * burn_dealt_mult > total + 0.001:
		return false
	return apply_burn(total * duration, duration, Enums.DamageType.PHYSICAL, tower, 1.0, false, true)


## True while the fire on it is the one of the laser cannons (Phao Laser): it is seen but makes no sound.
func is_laser_burn() -> bool:
	return burn_timer > 0.0 and burn_typeless and not _laser_fires.is_empty()


func _laser_fire_total() -> float:
	var strongest := 0.0
	var sum := 0.0
	for fire: Dictionary in _laser_fires.values():
		sum += float(fire["per_second"])
		strongest = maxf(strongest, float(fire["per_second"]))
	return strongest + (sum - strongest) * TowerCards.laser_now(get_tree(), &"fire_share")


## Drops the fires that ran out, so the burn weakens when a cannon stops feeding it.
func _tick_laser_fires(delta: float) -> void:
	var gone := false
	for id: int in _laser_fires.keys():
		_laser_fires[id]["left"] = float(_laser_fires[id]["left"]) - delta
		if float(_laser_fires[id]["left"]) <= BURN_EPSILON:
			_laser_fires.erase(id)
			gone = true
	if gone and burn_typeless and not _laser_fires.is_empty():
		burn_per_tick = _laser_fire_total()


## Runs the slow and burn clocks. Called from _update_timers and from states that skip it.
func _tick_status(delta: float) -> void:
	if is_dead:
		return
	if not _slows.is_empty():
		for source in _slows.keys():
			_slows[source]["left"] = float(_slows[source]["left"]) - delta
			if float(_slows[source]["left"]) <= 0.0:
				_slows.erase(source)
	if wound_timer > 0.0:
		wound_timer = maxf(0.0, wound_timer - delta)
		if wound_timer == 0.0:
			wound_pct = 0.0
	if mark_timer > 0.0:
		mark_timer = maxf(0.0, mark_timer - delta)
		if mark_timer == 0.0:
			mark_pct = 0.0
	if shock_timer > 0.0:
		shock_timer = maxf(0.0, shock_timer - delta)
		if shock_timer == 0.0:
			shock_stacks = 0
	if weaken_timer > 0.0:
		weaken_timer = maxf(0.0, weaken_timer - delta)
		if weaken_timer == 0.0:
			weaken_pct = 0.0
	if not _heal_cuts.is_empty():
		for source: StringName in _heal_cuts.keys():
			_heal_cuts[source]["left"] -= delta
			if _heal_cuts[source]["left"] <= 0.0:
				_heal_cuts.erase(source)
		_refresh_heal_cut()
	if burn_timer > 0.0:
		var step := minf(delta, burn_timer)
		burn_timer -= step
		_burn_clock += step
		while _burn_clock >= 1.0 - BURN_EPSILON and not is_dead:
			_burn_clock -= 1.0
			_burn_tick()
		if burn_timer <= BURN_EPSILON:
			burn_timer = 0.0
			_burn_clock = 0.0
	if not _laser_fires.is_empty():
		_tick_laser_fires(delta)


func _burn_tick() -> void:
	var source: Node = burn_source if is_instance_valid(burn_source) else null
	var info := DamageInfo.outgoing(burn_per_tick, burn_dealt_mult, burn_damage_type, source, 0.0, Vector3.ZERO, true)
	info.typeless = burn_typeless
	info.hit_by_commander = info.hit_by_commander or _burn_from_commander
	info.is_weapon_effect = true
	info.cause = _burn_cause
	info.is_skill = _burn_from_skill
	take_damage(info)


func _update_timers(delta: float) -> void:
	life_timer += delta

	effect_ward_left = maxf(0.0, effect_ward_left - delta)
	ward_off_left = maxf(0.0, ward_off_left - delta)
	_tick_status(delta)

	_progress_timer -= delta
	if _progress_timer <= 0.0:
		_progress_timer += GameConfig.path_update_interval
		update_nav_progress()
 
	if knockback_immunity_timer > 0.0:
		knockback_immunity_timer = maxf(0.0, knockback_immunity_timer - delta)
	if stun_immunity_timer > 0.0:
		stun_immunity_timer = maxf(0.0, stun_immunity_timer - delta)
	_tick_aloft(delta)
	_tick_freeze(delta)
	_tick_stun_halo(delta)
	_tick_poise(delta)
 
	if provoked_timer > 0.0:
		provoked_timer -= delta
		if provoked_timer <= 0.0:
			provoked_by_player = false

	_update_hero_rules(delta)
 
	if taunt_timer > 0.0:
		taunt_timer -= delta
		if taunt_timer <= 0.0:
			_clear_taunt_flags()
			_find_best_target()
		elif taunted_by_player:
			var cmd := _taunt_target()
			if cmd == null or global_position.distance_to(cmd.global_position) > GameConfig.leash_distance:
				_clear_taunt_flags()
				taunt_timer = 0.0
				provoked_by_player = false
				provoked_timer = 0.0
				_find_best_target()
 
## Where a unit steps to leave its spawn zone: along its own lane, so a unit of a side zone walks onto
## its causeway and not west into the river bank. West (the main lane's way) when it has no lane.
func _spawn_exit_direction() -> Vector3:
	var lane := _get_lane()
	if lane != null:
		var local := lane.to_local(global_position)
		local.y = 0.0
		var ahead := minf(lane.curve.get_closest_offset(local) + SPAWN_EXIT_LOOKAHEAD, lane.curve.get_baked_length())
		var dir := lane.to_global(lane.curve.sample_baked(ahead)) - global_position
		dir.y = 0.0
		if dir.length_squared() > 0.01:
			return dir
	return Vector3(-1.0, 0.0, 0.0)


func _update_state(delta: float) -> void:
	match current_state:
		Enums.EnemyState.SPAWN:
			spawn_grace_timer += delta
			if spawn_grace_timer >= GameConfig.spawn_grace_time:
				spawn_grace = false
				is_in_spawn_zone = false
				change_state(Enums.EnemyState.FRENZY if is_frenzied else Enums.EnemyState.ADVANCE)
				return
 
			_move_towards_direction(_spawn_exit_direction())
 
		Enums.EnemyState.ADVANCE:
			_retarget_timer += delta
			if _retarget_timer >= GameConfig.retarget_interval:
				_retarget_timer = 0.0
				_find_best_target()
				if current_state != Enums.EnemyState.ADVANCE:
					return
 
			if current_target != null and is_instance_valid(current_target) and _is_target_valid(current_target):
				change_state(Enums.EnemyState.CHASE)
				return
 
			_update_navigation_movement(delta)
 
		Enums.EnemyState.CHASE:
			_retarget_timer += delta
			if _retarget_timer >= GameConfig.retarget_interval:
				_retarget_timer = 0.0
				if not _keeps_slot_target():
					_find_best_target()
 
			if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
				_retarget_now()
				return
 
			if not _try_hold_melee_slot(current_target):
				change_state(Enums.EnemyState.WAIT)
				return
 
			var diff := _get_attack_point(current_target) - global_position
			diff.y = 0.0
			var dist_to_target: float = diff.length()
			var attack_rng: float = _arrive_distance(current_target)
			_set_nav_arrive_distance(attack_rng)
			if dist_to_target <= attack_rng or (dist_to_target <= attack_rng + _commit_reach() \
					and _attack_target_off_deg() <= SWING_START_FACE_DEG):
				change_state(Enums.EnemyState.ATTACK)
				return
			# Holding a slot but blocked by an obstacle/building; hit from here when in reach.
			if (_stall_time >= STALL_ATTACK_TIME and dist_to_target <= _melee_reach()
					and _uses_melee_slot(current_target) and current_target.has_melee_slot(self)):
				change_state(Enums.EnemyState.ATTACK)
				return
			# Give the slot up, skip this target for a while and choose another one.
			if _stall_time >= GameConfig.crowd_wait_retarget_time and _uses_melee_slot(current_target):
				var stuck_on := current_target
				_release_melee_slot()
				_skip_full_target(stuck_on)
				_stall_time = 0.0
				_retarget_now()
				return
			_update_target_tracking(delta)
			_update_navigation_movement(delta)
 
		Enums.EnemyState.ATTACK:
			velocity.x = 0.0
			velocity.z = 0.0
			# A Suicide Squad in reach of its target winds up and blows itself up instead of swinging.
			if data != null and data.explode_on_contact:
				if not is_fuse_lit():
					_light_fuse()
				return
			# Finish the swing before choosing again, unless the target died or became ruined.
			if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
				_retarget_now()
				return
 
			var windup := _get_attack_windup()
			if is_boss():
				var turn_locked := not is_attacking_active and attack_windup_timer >= windup * (1.0 - WINDUP_TURN_LOCK)
				if not turn_locked:
					_turn_to_attack_target()
			elif _aiming_swing:
				# Between swings: turn in place, and swing once the target is in front. A target that
				# left the reach meanwhile is chased.
				var aim_diff := _get_attack_point(current_target) - global_position
				aim_diff.y = 0.0
				if aim_diff.length() > _melee_reach():
					change_state(Enums.EnemyState.CHASE)
					return
				_turn_to_attack_target()
				if _attack_target_off_deg() > SWING_START_FACE_DEG:
					return
				_aiming_swing = false
				_play_attack_anim()
 
			if not is_attacking_active:
				if attack_windup_timer <= 0.0:
					# A regular unit commits to its facing for the whole swing, so it lines up first.
					if not is_boss() and _attack_target_off_deg() > SWING_START_FACE_DEG:
						_start_aiming_swing()
						return
					_swing_commit = _commit_reach()
					_send_swing_telegraph(windup)
					_lunge_left = _attack_lunge()
					_lunge_started = false
				# A hit freezes the attack clip for a moment (HitReactionManager); the swing waits with it,
				# so the blade still passes as the hit lands.
				if not _attack_clip_frozen():
					attack_windup_timer += delta
					var step_from := global_position
					_step_into_swing(delta)
					_swing_mark_step += global_position - step_from
				_update_swing_mark()
				if attack_windup_timer >= _get_attack_windup():
					is_attacking_active = true
					attack_windup_timer = 0.0
					_swing_marked = false  # it lands: the cone fades by itself
					if _syncs_attack_clip():
						# The rest of the swing plays at its own pace.
						_base_anim_speed = 1.0
						_update_anim_speed()
					_execute_attack_action()
					_swing_commit = -1.0
					var total_interval: float = _get_attack_interval()
					attack_recovery_timer = maxf(0.0, total_interval - _get_attack_windup())
			else:
				attack_recovery_timer -= delta
				if attack_recovery_timer <= 0.0:
					is_attacking_active = false
					if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
						if is_frenzied:
							change_state(Enums.EnemyState.FRENZY)
						else:
							change_state(Enums.EnemyState.ADVANCE)
					else:
						var diff_after := _get_attack_point(current_target) - global_position
						diff_after.y = 0.0
						var dist_after: float = diff_after.length()
						if dist_after <= _melee_reach():
							attack_windup_timer = 0.0
							if not is_boss() and _attack_target_off_deg() > SWING_START_FACE_DEG:
								_start_aiming_swing()
							else:
								_play_attack_anim()
						else:
							change_state(Enums.EnemyState.CHASE)
 
		Enums.EnemyState.STAGGER:
			if _poise_push and stagger_timer <= GameConfig.enemy_poise_settle_time:
				# The push of a break is over: stand still before choosing what to do.
				velocity.x = 0.0
				velocity.z = 0.0
			else:
				velocity.x = move_toward(velocity.x, 0.0, KNOCKBACK_DECAY * delta)
				velocity.z = move_toward(velocity.z, 0.0, KNOCKBACK_DECAY * delta)
			_release_slot_if_knocked_out()
			stagger_timer -= delta
			if stagger_timer <= 0.0:
				var was_poise_push := _poise_push
				if not _poise_push:
					knockback_immunity_timer = GameConfig.enemy_knockback_immunity_time
				_poise_push = false
				_snap_to_navmesh()
				# A broken unit pushed out of its swing walks straight back at its target.
				var resumes_chase := _previous_state == Enums.EnemyState.CHASE 						or (was_poise_push and _previous_state == Enums.EnemyState.ATTACK)
				if is_frenzied or _previous_state == Enums.EnemyState.FRENZY:
					change_state(Enums.EnemyState.FRENZY)
				elif resumes_chase and current_target != null and is_instance_valid(current_target) and _is_target_valid(current_target):
					change_state(Enums.EnemyState.CHASE)
				else:
					change_state(Enums.EnemyState.ADVANCE)
 
		Enums.EnemyState.WAIT:
			velocity.x = 0.0
			velocity.z = 0.0
			if not is_instance_valid(current_target) or not _is_target_valid(current_target):
				_retarget_now()
				return
			# Around the hero (or the decoy that taunted it) the unit follows on the outer ring until a place comes free.
			if _is_crowd_target(current_target):
				if _try_hold_hero_place(current_target):
					change_state(Enums.EnemyState.CHASE)
					return
				_wait_near_hero(delta)
				return
			# A slot came free (its holder died or left); take it instead of waiting out the timer.
			if (_uses_melee_slot(current_target) and _try_hold_melee_slot(current_target)
					and current_target.has_melee_slot(self)):
				change_state(Enums.EnemyState.CHASE)
				return
			wait_timer += delta
			if wait_timer >= GameConfig.crowd_wait_retarget_time:
				wait_timer = 0.0
				# Still full after the wait, skip it for a while and choose again.
				_skip_full_target(current_target)
				_retarget_now()
				return
			_walk_to_wait_ring(delta)
 
		Enums.EnemyState.FRENZY:
			if current_target == null or not is_instance_valid(current_target) or not current_target.is_in_group(&"fortress"):
				_find_default_target()
			if current_target != null and is_instance_valid(current_target):
				_try_hold_melee_slot(current_target)
				var diff_f := _get_attack_point(current_target) - global_position
				diff_f.y = 0.0
				if diff_f.length() <= (data.attack_range if data else 1.5):
					change_state(Enums.EnemyState.ATTACK)
					return
			_update_target_tracking(delta)
			_update_navigation_movement(delta)
 
		Enums.EnemyState.DEAD:
			velocity = Vector3.ZERO
 
func _get_attack_windup() -> float:
	return data.attack_windup if data != null and data.attack_windup > 0.0 else GameConfig.enemy_windup_time


## Chasing the commander only: a swing is not given up because the commander keeps moving. The unit starts
## it once the commander is within reach plus the ground the commander covers during the wind-up, and the
## swing (and its cone on the ground) reaches that much further; the unit does not dash. 0 for any other unit.
func _commit_reach() -> float:
	if not chase_commander_only or data == null or data.is_ranged or not _is_hero(current_target):
		return 0.0
	if _swing_commit >= 0.0:
		return _swing_commit
	var mover := current_target as CharacterBody3D
	if mover == null:
		return 0.0
	var flat := Vector3(mover.velocity.x, 0.0, mover.velocity.z)
	return minf(flat.length() * _get_attack_windup(), COMMIT_REACH_MAX)


## Turns a step toward the point the unit swings at.
func _turn_to_attack_target() -> void:
	if current_target == null or not is_instance_valid(current_target):
		return
	var look_dir := _get_attack_point(current_target) - global_position
	look_dir.y = 0.0
	if look_dir.length_squared() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(look_dir.x, look_dir.z), _turn_share())


## Degrees between the unit's facing and the point it swings at (0 when it stands on it).
func _attack_target_off_deg() -> float:
	if current_target == null or not is_instance_valid(current_target):
		return 0.0
	var look_dir := _get_attack_point(current_target) - global_position
	look_dir.y = 0.0
	if look_dir.length_squared() < 0.0001:
		return 0.0
	return rad_to_deg(_facing().angle_to(look_dir.normalized()))


## Stops before the next swing to turn toward the target, standing idle meanwhile.
func _start_aiming_swing() -> void:
	_aiming_swing = true
	attack_windup_timer = 0.0
	play_anim(&"general/Idle_B", 1.0)


## Every melee swing at the hero shows its cone on the ground for the wind-up, so it can be dodged.
## Ranged units have none: their shot hurts along its flight, not in an area.
## Bosses send their own telegraph for each attack, so they skip this one.
func _send_swing_telegraph(windup: float) -> void:
	_cancel_swing_mark()
	if not _is_hero(current_target) or data == null or data.is_ranged:
		return
	if is_boss():
		return
	if not is_ally:
		swing_started.emit(windup)
	_swing_marked = not is_ally
	_swing_mark_pos = global_position
	_swing_mark_step = Vector3.ZERO
	send_swing_warning(SWING_MARK, _swing_mark_pos, _facing(), _melee_reach(), data.attack_arc_deg, 0.0, windup)


## The red ground of a blow about to land round a point. An ally's cannot hurt the player, so it shows none.
func send_area_warning(kind: StringName, at: Vector3, radius: float, seconds: float) -> void:
	if not is_ally:
		EventBus.telegraph_started.emit(kind, at, radius, seconds)


## The red cone (arc_deg above 0) or strip (width above 0) of a blow about to land along forward.
func send_swing_warning(kind: StringName, origin: Vector3, forward: Vector3, reach: float, arc_deg: float,
		width: float, seconds: float) -> void:
	if not is_ally:
		EventBus.melee_telegraph_started.emit(kind, origin, forward, reach, arc_deg, width, seconds)


## Keeps the cone true to the swing: a sword hit or a skill slides the unit without stopping its
## wind-up, and the hit lands from where it stands then. A hit pause or arena time holds the fill too.
func _update_swing_mark() -> void:
	if not _swing_marked:
		return
	var from := _swing_mark_pos
	_swing_mark_pos = global_position - _swing_mark_step
	EventBus.telegraph_updated.emit(SWING_MARK, from, _swing_mark_pos, attack_windup_timer)


## The swing was cut short (stagger, stun, death, lost target): its cone goes away with it.
func _cancel_swing_mark() -> void:
	if not _swing_marked:
		return
	_swing_marked = false
	swing_cut.emit()
	EventBus.telegraph_cancelled.emit(SWING_MARK, _swing_mark_pos)


## True for whom this unit fights on foot: the commander and its allies, or for an ally every wild unit.
## t is left without a type on purpose: a freed target may not be passed as a Node3D, and is nobody's hero.
func _is_hero(t: Variant) -> bool:
	return BattleSide.is_foe(t, is_ally)


## The hero, or the decoy that taunted this unit: the targets that a crowd closes in on within max_aggro_melee places
## and waits round on the wait ring.
func _is_crowd_target(t: Variant) -> bool:
	return _is_hero(t) or (taunted_by_decoy and is_instance_valid(t) and t == taunt_anchor)


## Flat direction the unit faces (the model looks along +Z of its yaw).
func _facing() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))


## True when the hero stands inside the swing cone of this unit.
func _in_swing_arc(t: Node3D) -> bool:
	var to_t := t.global_position - global_position
	to_t.y = 0.0
	if to_t.length_squared() < 0.0001:
		return true
	var arc: float = data.attack_arc_deg if data != null else 100.0
	return _facing().angle_to(to_t.normalized()) <= deg_to_rad(arc) * 0.5


func _get_attack_interval() -> float:
	return data.attack_interval if data != null else 1.0


func _execute_attack_action() -> void:
	_execute_melee_strike()


## A common enemy sounds as it attacks: a swing at the hero, a thud on a building, a bow. Bosses
## have sounds of their own.
func _sound_attack(id: StringName) -> void:
	if not is_boss():
		EventBus.sfx_requested.emit(id, global_position, -1)
 
func _execute_melee_strike() -> void:
	if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
		return
 
	var diff := _get_attack_point(current_target) - global_position
	diff.y = 0.0
	var dist := diff.length()
	var at_hero := _is_hero(current_target)
	if at_hero:
		_sound_attack(&"enemy_swing")
	if strike_observer.is_valid():
		var arc: float = (data.attack_arc_deg if data != null else 100.0) if _is_hero(current_target) else 360.0
		strike_observer.call(self, global_position, _facing(), _melee_reach() - _attack_lunge(), arc,
				_get_attack_point(current_target))
	# Co-op server: the player's own machine judges the hit, against what that player sees.
	if at_hero and current_target.has_method(&"judge_swing"):
		current_target.call(&"judge_swing", self, _melee_reach() - _attack_lunge(), data.attack_arc_deg)
		_lunge_left = 0.0
		_lunge_started = false
		return
	if dist > _melee_reach():
		return
	if _is_hero(current_target) and not _in_swing_arc(current_target):
		return
	# The swing at the hero stepped forward over the end of the wind-up; the reach counts from there.
	var lunge := _attack_lunge()
	_lunge_left = 0.0
	_lunge_started = false
	if lunge > 0.0 and dist > _melee_reach() - lunge:
		return

	if current_target.has_method("take_damage"):
		var dmg: int = scaled_damage if scaled_damage > 0 else (data.base_damage if data else 6)
		var dmg_type := data.damage_type if data else Enums.DamageType.PHYSICAL
		var hit_dir := diff.normalized() if diff.length_squared() > 0.001 else Vector3.FORWARD
		var kb_force: float = data.knockback_force if data != null else 0.0
		if _is_charger() and at_hero:
			kb_force = 0.0
		var info := DamageInfo.new(dmg, dmg_type, self, kb_force, hit_dir)
		has_struck = true
		current_target.take_damage(info)
		if not at_hero:
			_sound_attack(&"enemy_siege")
 
func _move_towards_direction(dir: Vector3) -> void:
	var move_dir := dir
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
		var move_speed: float = _move_speed()
		velocity.x = move_dir.x * move_speed
		velocity.z = move_dir.z * move_speed
		var target_yaw := atan2(move_dir.x, move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, _turn_share())
	else:
		velocity.x = 0.0
		velocity.z = 0.0
 
func _update_target_tracking(delta: float) -> void:
	_path_timer += delta
	if _path_timer >= PATH_UPDATE_INTERVAL:
		_path_timer = 0.0
		if current_target != null and is_instance_valid(current_target):
			nav.target_position = _get_attack_point(current_target)
		elif has_target_position:
			nav.target_position = current_target_position
		else:
			_find_default_target()
 
func _update_navigation_movement(_delta: float) -> void:
	var target_dest := Vector3.ZERO
	if current_target != null and is_instance_valid(current_target):
		target_dest = _get_attack_point(current_target)
	elif has_target_position:
		target_dest = current_target_position
	elif in_hazard_room or is_ally:
		velocity.x = 0.0
		velocity.z = 0.0
		return
 
	var direct_diff := target_dest - global_position
	direct_diff.y = 0.0
	var dist_to_dest := direct_diff.length()
	if _is_charger() and not in_hazard_room and dist_to_dest > data.attack_range * 2.0:
		var lane := _get_lane()
		if lane != null:
			var offset := lane.curve.get_closest_offset(lane.to_local(global_position))
			var ahead := minf(offset + data.agent_radius, lane.curve.get_baked_length())
			if offset >= _charge_detour_until and ahead > offset:
				_following_charge_lane = true
				_move_towards_direction(lane.to_global(lane.curve.sample_baked(ahead)) - global_position)
				return
 
	# Stop if navigation agent finished and enemy reached the target distance
	if nav.is_navigation_finished() and dist_to_dest <= nav.target_desired_distance:
		velocity.x = move_toward(velocity.x, 0.0, _ticks_covered)
		velocity.z = move_toward(velocity.z, 0.0, _ticks_covered)
		return
 
	var next_path_pos := nav.get_next_path_position()
	# The path is up to PATH_UPDATE_INTERVAL old: on its last leg run for where the commander is now, or
	# the unit reaches the old point and turns back.
	if chase_commander_only and nav.is_target_reachable() and next_path_pos.is_equal_approx(nav.get_final_position()):
		next_path_pos = target_dest
	var move_dir := (next_path_pos - global_position)
	move_dir.y = 0.0
 
	# Fallback to direct steering if navigation mesh is unavailable or path vector is empty
	if move_dir.length_squared() <= 0.001 and dist_to_dest > 0.1:
		move_dir = direct_diff
 
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
		if chase_commander_only:
			move_dir = _eased_run_dir(move_dir, _delta)
		var move_speed: float = _move_speed()
		velocity.x = move_dir.x * move_speed
		velocity.z = move_dir.z * move_speed
 
		var target_yaw := atan2(move_dir.x, move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, _turn_share())
	else:
		velocity.x = 0.0
		velocity.z = 0.0
 
## Chasing the commander only: the way a running unit goes this frame, from the way it ran toward wanted,
## no faster than CHASE_TURN_RATE, so a commander that doubles back does not make the unit snap round.
func _eased_run_dir(wanted: Vector3, delta: float) -> Vector3:
	# Kept apart from velocity, which the avoidance hands back a frame late.
	if _run_dir == Vector3.ZERO:
		_run_dir = _facing()
	var angle := _run_dir.signed_angle_to(wanted, Vector3.UP)
	var step := CHASE_TURN_RATE * delta
	_run_dir = _run_dir.rotated(Vector3.UP, clampf(angle, -step, step)).normalized()
	return _run_dir


func _update_node_cache() -> void:
	var cur_frame := Engine.get_physics_frames()
	if _last_cache_frame != cur_frame or cur_frame <= 1:
		_last_cache_frame = cur_frame
		_cached_towers = get_tree().get_nodes_in_group(&"tower")
		_cached_enemies = get_tree().get_nodes_in_group(&"enemy")
 
## The way this unit pushes on: west to the straight wall, or to the middle of a round Fortress,
## which units reach from every side.
func _advance_direction() -> Vector3:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D if is_inside_tree() else null
	if _ring_radius(fortress) <= 0.0:
		return Vector3(-1.0, 0.0, 0.0)
	var way := fortress.global_position - global_position
	way.y = 0.0
	return way.normalized()


## Radius of the circle units stand on to hit a round Fortress, 0 for a straight one.
static func _ring_radius(fortress: Node3D) -> float:
	if fortress == null or not fortress.has_method(&"get_ring_radius"):
		return 0.0
	return fortress.call(&"get_ring_radius")


func _is_target_ahead(target_pos: Vector3, tolerance: float = 0.5) -> bool:
	var advance_dir := _advance_direction()
	var to_target := (target_pos - global_position)
	to_target.y = 0.0
	return to_target.dot(advance_dir) >= -tolerance
 
func _is_target_valid(t: Node3D) -> bool:
	if t == null or not is_instance_valid(t) or t.is_queued_for_deletion():
		return false
	# The decoy that taunted this unit is in no group, but it is a target as long as the taunt holds.
	if taunted_by_decoy and t == taunt_anchor:
		return true
	if _is_skipped_full_target(t):
		return false

	if is_ally or t.is_in_group(BattleSide.ALLY_GROUP):
		return _is_unit_valid(t as Enemy)
 
	if t.is_in_group(&"commander"):
		if t.has_method(&"is_in_hazard_room") and bool(t.call(&"is_in_hazard_room")) != in_hazard_room:
			return false
		if t.has_method(&"is_in_town") and t.is_in_town():
			return false
		if "health" in t and t.health != null and t.health.hp <= 0:
			return false
		return true
 
	# The Hazard room has only the commander: the arena's Fortress and towers stay in the tree, and
	# going for one walks the unit off the edge of the room.
	if in_hazard_room:
		return false

	if t.is_in_group(&"fortress"):
		if "health" in t and t.health != null and t.health.hp <= 0:
			return false
		return true
 
	if t.is_in_group(&"tower"):
		var is_wall: bool = false
		if t.is_in_group(&"tower_wall"):
			is_wall = true
		elif t.has_meta("is_wall"):
			is_wall = bool(t.get_meta("is_wall"))
		elif "slot" in t and t.slot != null and "zone" in t.slot:
			is_wall = (t.slot.zone == Enums.SlotZone.WALL)
		elif t.get_parent() != null and "zone" in t.get_parent():
			is_wall = (t.get_parent().zone == Enums.SlotZone.WALL)
		elif t.get_parent() != null and t.get_parent().get_parent() != null and "zone" in t.get_parent().get_parent():
			is_wall = (t.get_parent().get_parent().zone == Enums.SlotZone.WALL)
		elif t.global_position.y >= 2.5:
			is_wall = true
 
		# Melee ground units cannot target wall towers.
		var can_target_wall := (data != null and (data.is_ranged or data.is_flying))
		if is_wall and not can_target_wall:
			return false
		if "health" in t and t.health != null and t.health.hp <= 0:
			return false
		return true
 
	return false
 
## A unit of the other side that can be fought now: an ally for a wild unit, a wild one for an ally.
func _is_unit_valid(unit: Enemy) -> bool:
	return unit != null and unit != self and unit.is_ally != is_ally and not unit.is_dead and not unit.spawn_grace \
			and not unit.is_reviving and unit.in_hazard_room == in_hazard_room and unit.can_be_targeted()


## Whom this unit fights the way units fight the commander: the commander, or one of its allies when that one is
## nearer. An ally goes for the nearest wild unit. Null when there is nobody.
func _get_valid_commander() -> Node3D:
	if not is_ally and allies.is_empty():
		return _get_valid_hero()
	if is_instance_valid(_foe) and life_timer < _foe_until and _is_target_valid(_foe):
		return _foe
	_foe = _nearest_foe()
	_foe_until = life_timer + FOE_KEEP_TIME
	return _foe


## The commander this unit would go for: the nearest it can fight, but a taunt holds it to the one who cried. Null while
## none can be fought.
func _get_valid_hero() -> Node3D:
	if taunted_by_player and _is_hero(current_target) and _is_target_valid(current_target):
		return current_target
	return Heroes.pick(Heroes.all(get_tree()).filter(_is_target_valid), global_position, current_target)


## Lets go of a unit a mode made work at a spot (the Inferno's sappers): the hold ends and it picks a target again.
func release_hold() -> void:
	_clear_taunt_flags()
	taunt_timer = 0.0
	_find_best_target()


## The nearest one of the other side. The one it already goes for counts as FOE_KEEP_MARGIN nearer, so a unit
## between two of them does not turn to and fro.
func _nearest_foe() -> Node3D:
	var pool: Array[Node3D] = []
	if is_ally:
		_update_node_cache()
		for node in _cached_enemies:
			if is_instance_valid(node):
				pool.append(node as Node3D)
	else:
		pool.append(_get_valid_hero())
		pool.append_array(allies)
	var best: Node3D = null
	var best_distance := INF
	for foe in pool:
		if not is_instance_valid(foe) or not _is_target_valid(foe):
			continue
		var distance := _flat_distance_to(foe)
		if foe == current_target:
			distance -= FOE_KEEP_MARGIN
		if distance < best_distance:
			best_distance = distance
			best = foe
	return best
 
## Ends the hold the commander, or a decoy of it, has on this unit.
func _clear_taunt_flags() -> void:
	taunted_by_player = false
	taunted_by_decoy = false
	taunt_anchor = null


## The node a taunted unit goes for: the decoy that taunted it while that stays, else the commander.
## A decoy that is gone ends the taunt (null).
func _taunt_target() -> Node3D:
	if not taunted_by_decoy:
		return _get_valid_hero()
	if is_instance_valid(taunt_anchor) and not taunt_anchor.is_queued_for_deletion():
		return taunt_anchor
	taunt_anchor = null
	taunted_by_decoy = false
	return null


func _get_valid_fortress() -> Node3D:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress != null and _is_target_valid(fortress):
		return fortress
	return null
 
func _find_closest_valid_tower(wall_only: bool) -> Node3D:
	_update_node_cache()
	var closest: Node3D = null
	var min_dist: float = INF
	var best_id: int = 0
	for tw in _cached_towers:
		var tw_node := tw as Node3D
		if tw_node != null and is_instance_valid(tw_node) and _is_target_valid(tw_node):
			var is_wall: bool = false
			if tw_node.is_in_group(&"tower_wall"):
				is_wall = true
			elif tw_node.has_meta("is_wall"):
				is_wall = bool(tw_node.get_meta("is_wall"))
			elif "slot" in tw_node and tw_node.slot != null and "zone" in tw_node.slot:
				is_wall = (tw_node.slot.zone == Enums.SlotZone.WALL)
			elif tw_node.get_parent() != null and "zone" in tw_node.get_parent():
				is_wall = (tw_node.get_parent().zone == Enums.SlotZone.WALL)
			elif tw_node.global_position.y >= 2.5:
				is_wall = true
 
			if wall_only != is_wall:
				continue
			if not _is_target_ahead(tw_node.global_position):
				continue
			var d := global_position.distance_to(tw_node.global_position)
			if d < min_dist - 0.001:
				min_dist = d
				closest = tw_node
				best_id = tw_node.get_instance_id()
			elif absf(d - min_dist) <= 0.001:
				var cur_id := tw_node.get_instance_id()
				if cur_id < best_id:
					min_dist = d
					closest = tw_node
					best_id = cur_id
	return closest
 
func _find_closest_valid_tower_any() -> Node3D:
	_update_node_cache()
	var closest: Node3D = null
	var min_dist: float = INF
	var best_id: int = 0
	for tw in _cached_towers:
		var tw_node := tw as Node3D
		if tw_node != null and is_instance_valid(tw_node) and _is_target_valid(tw_node):
			if not _is_target_ahead(tw_node.global_position):
				continue
			var d := global_position.distance_to(tw_node.global_position)
			if d < min_dist - 0.001:
				min_dist = d
				closest = tw_node
				best_id = tw_node.get_instance_id()
			elif absf(d - min_dist) <= 0.001:
				var cur_id := tw_node.get_instance_id()
				if cur_id < best_id:
					min_dist = d
					closest = tw_node
					best_id = cur_id
	return closest
 
func _find_best_target() -> void:
	if in_hazard_room or chase_commander_only or is_ally or _is_charger():
		_find_default_target()
		return
	if current_state == Enums.EnemyState.FRENZY:
		_find_default_target()
		return
 
	# Battle Cry taunt overrides regular targeting rules up to leash distance
	if taunted_by_player:
		var cmd := _taunt_target()
		if cmd != null:
			var dist_to_cmd := global_position.distance_to(cmd.global_position)
			if dist_to_cmd <= GameConfig.leash_distance:
				set_target(cmd)
				if not _try_hold_hero_place(cmd):
					change_state(Enums.EnemyState.WAIT)
				return
			else:
				_clear_taunt_flags()
				taunt_timer = 0.0
				provoked_by_player = false
				provoked_timer = 0.0
 
	if besieging:
		var cut_by := _get_valid_commander() if turned_on_hero else null
		if cut_by == null:
			_find_default_target()
			return
		set_target(cut_by)
		if not _try_hold_hero_place(cut_by):
			change_state(Enums.EnemyState.WAIT)
		return

	# 70/30: a unit chasing the hero goes for it until the chase ends.
	if hero_mode == HeroMode.CHASE:
		var hero := _get_valid_commander()
		if hero != null:
			set_target(hero)
			if not _try_hold_hero_place(hero):
				change_state(Enums.EnemyState.WAIT)
			return

	# Bosses: a hit by the commander overrides regular rules within aggro range.
	if provoked_by_player:
		var cmd := _get_valid_commander()
		if cmd != null:
			var dist_to_cmd := global_position.distance_to(cmd.global_position)
			var max_range: float = data.aggro_range if data != null else 10.0
			if dist_to_cmd <= max_range:
				set_target(cmd)
				if not _try_hold_hero_place(cmd):
					change_state(Enums.EnemyState.WAIT)
				return
 
	if data == null or data.target_rules.is_empty():
		_find_default_target()
		return
 
	# Evaluate targets in prioritized order from data.target_rules
	for rule in data.target_rules:
		match rule:
			&"PLAYER":
				var cmd := _get_valid_commander()
				if cmd != null:
					var dist_to_cmd := global_position.distance_to(cmd.global_position)
					if dist_to_cmd <= data.aggro_range:
						set_target(cmd)
						return
 
			&"TOWER":
				var closest_tower := _find_closest_valid_tower_any()
				if closest_tower != null:
					set_target(closest_tower)
					return
 
			&"TOWER_GROUND":
				if data.is_ranged or data.is_flying:
					var closest_tower := _find_closest_valid_tower_any()
					if closest_tower != null:
						set_target(closest_tower)
						return
				else:
					var closest_tower := _find_closest_valid_tower(false)
					if closest_tower != null:
						set_target(closest_tower)
						return
 
			&"TOWER_WALL":
				if data.is_ranged or data.is_flying:
					var closest_wall_tower := _find_closest_valid_tower(true)
					if closest_wall_tower != null:
						set_target(closest_wall_tower)
						return
 
			&"FORTRESS":
				var fortress := _get_valid_fortress()
				if fortress != null:
					set_target(fortress)
					return
 
	_find_default_target()
 
func _find_default_target() -> void:
	if in_hazard_room or chase_commander_only or is_ally:
		# The room has no tower or Fortress: the commander is the only target.
		var cmd := _get_valid_commander()
		# With nobody to fight it stands where it is.
		set_target(cmd)
		return
	var fortress := _get_valid_fortress()
	if fortress != null:
		set_target(fortress)
	else:
		set_target_position(_get_fortress_fallback_position())
 
func _get_fortress_fallback_position() -> Vector3:
	var fortress_marker := get_tree().get_first_node_in_group(&"fortress_spawn") as Node3D
	if fortress_marker == null:
		var root := get_tree().current_scene
		if root != null:
			fortress_marker = root.find_child("FortressSpawn", true, false) as Node3D
	if fortress_marker != null:
		return fortress_marker.global_position
	var fortress_node := get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress_node != null:
		return fortress_node.global_position
	return Vector3(-17.5, global_position.y, 0.0)
 
func set_target(target_node: Node3D) -> void:
	if target_node != current_target:
		_release_melee_slot()
		_holds_hero_place = false
	current_target = target_node
	has_target_position = false
	if current_target != null:
		nav.target_position = _get_attack_point(current_target)
 
func set_target_position(target_pos: Vector3) -> void:
	_release_melee_slot()
	current_target = null
	current_target_position = target_pos
	has_target_position = true
	nav.target_position = target_pos
 
## Attack point: the Fortress returns the claimed slot position (or the gate center); a tower returns
## its melee slot to ground melee units only, so ranged units still measure range to its body.
## Other targets use their own position.
func _get_attack_point(t: Node3D) -> Vector3:
	if t.has_method(&"get_melee_slot_position") and (t.is_in_group(&"fortress") or _uses_melee_slot(t)):
		return t.get_melee_slot_position(self)
	return t.global_position
 
## Only ground melee units use attack slots (flying and ranged units do not take slots).
func _uses_melee_slot(t: Node3D) -> bool:
	if t == null or not is_instance_valid(t) or not t.has_method(&"claim_melee_slot"):
		return false
	# Bosses are too big for a slot: they walk straight to the target.
	if is_boss() or is_in_group(&"boss"):
		return false
	return data == null or not (data.is_ranged or data.is_flying)
 
## Returns false when the unit must WAIT: within crowd_claim_distance of the target and no slot is free.
func _try_hold_melee_slot(t: Node3D) -> bool:
	if _is_crowd_target(t):
		return _try_hold_hero_place(t)
	if not _uses_melee_slot(t) or t.has_melee_slot(self):
		return true
	if _slot_target_distance(t) > GameConfig.crowd_claim_distance:
		return true
	if t.claim_melee_slot(self):
		nav.target_position = t.get_melee_slot_position(self)
		nav.target_desired_distance = minf(nav.target_desired_distance, _slot_arrive_distance(t))
		return true
	return is_frenzied

## Distance used by crowd_claim_distance and crowd_wait_ring. The Fortress measures along the
## corridor (X axis) to the gate, since its slots are spread across the gate width; towers and
func _slot_target_distance(t: Node3D) -> float:
	var ring := _ring_radius(t)
	if ring > 0.0:
		var out := global_position - t.global_position
		return absf(Vector2(out.x, out.z).length() - ring)
	if t.is_in_group(&"fortress"):
		return absf(global_position.x - t.get_melee_slot_position(self).x)
	var d := t.global_position - global_position
	d.y = 0.0
	return d.length()

## The place to wait on the wait ring, crowd_wait_ring from the target on the unit's side.
func _wait_ring_point(t: Node3D) -> Vector3:
	if t.is_in_group(&"fortress") and _ring_radius(t) <= 0.0:
		var gate: Vector3 = t.get_melee_slot_position(self)
		var side := signf(global_position.x - gate.x)
		return Vector3(gate.x + (side if side != 0.0 else 1.0) * GameConfig.crowd_wait_ring, global_position.y, global_position.z)
	var away := global_position - t.global_position
	away.y = 0.0
	if away.length_squared() < 0.0001:
		return global_position
	var p := t.global_position + away.normalized() * (GameConfig.crowd_wait_ring + _ring_radius(t))
	p.y = global_position.y
	return p

## A unit refused a slot walks in to the wait ring and stands there, instead of stopping
## where it was refused (up to crowd_claim_distance out). Boxed in by the crowd before the ring,
## it stands where it is: that is its place in the queue. It never walks back out.
func _walk_to_wait_ring(delta: float) -> void:
	var t := current_target
	if _wait_phase == WaitPhase.STANDING or not _uses_melee_slot(t):
		return
	var arrived := _slot_target_distance(t) <= GameConfig.crowd_wait_ring + WAIT_RING_TOLERANCE
	var boxed_in := _wait_phase == WaitPhase.WALKING_IN and _stall_time >= STALL_ATTACK_TIME
	if arrived or boxed_in:
		if _wait_phase == WaitPhase.WALKING_IN:
			play_anim(&"general/Idle_B", 1.0)
		_wait_phase = WaitPhase.STANDING
		return
	if _wait_phase == WaitPhase.NOT_MOVED:
		_wait_phase = WaitPhase.WALKING_IN
		_play_locomotion_anim()
	var ring_point := _wait_ring_point(t)
	_path_timer += delta
	if _path_timer >= PATH_UPDATE_INTERVAL:
		_path_timer = 0.0
		nav.target_position = ring_point
	var dir := nav.get_next_path_position() - global_position
	dir.y = 0.0
	if dir.length_squared() <= 0.001:
		dir = ring_point - global_position
	_move_towards_direction(dir)
 
## Preserves current melee target if slot is held and valid.
func _keeps_slot_target() -> bool:
	if provoked_by_player or taunted_by_player or turned_on_hero or hero_mode == HeroMode.CHASE:
		return false
	if current_target == null or not is_instance_valid(current_target):
		return false
	return (_is_target_valid(current_target) and _uses_melee_slot(current_target)
		and current_target.has_melee_slot(self))

## Same reach as the strike check in _execute_melee_strike.
## Distance to the attack point at which the unit stops and attacks: attack_range, or less when
## the target asks units to walk onto their slot.
func _arrive_distance(t: Node3D) -> float:
	var attack_rng: float = data.attack_range if data else 1.5
	return minf(attack_rng, _slot_arrive_distance(t))


## Called each chase frame with _arrive_distance of the target. Regular units keep the stop
## distance set when the target is picked; a boss overrides it to stop where it attacks.
func _set_nav_arrive_distance(_arrive: float) -> void:
	pass


## Reach to the attack point at which a swing is started and lands; the strike check uses it too,
## so a unit never swings from where its hit cannot land. The hero is measured to the edge of its
## body; slot targets keep the slot margin.
func _melee_reach() -> float:
	var rng: float = data.attack_range if data else 1.5
	if _is_hero(current_target):
		return rng + HERO_HIT_RADIUS + _attack_lunge() + _commit_reach()
	return rng + 0.6


## How far a melee swing at the hero steps forward as it lands (GameConfig.enemy_attack_lunge).
## Swings at towers, or the Fortress stand on their slot and do not step.
func _attack_lunge() -> float:
	if data == null or data.is_ranged or not _is_hero(current_target):
		return 0.0
	return GameConfig.enemy_attack_lunge

## Targets with widely spaced slots ask units to walk onto their slot before swinging,
## so they do not stop attack_range short and block the way to the slots next to them.
func _slot_arrive_distance(t: Node3D) -> float:
	if t == null or not is_instance_valid(t) or not t.has_method(&"get_melee_arrive_distance"):
		return INF
	if not _uses_melee_slot(t) or not t.has_melee_slot(self):
		return INF
	return t.get_melee_arrive_distance()

## A slot holder knocked far from its slot frees it for the units waiting, but keeps its target.
func _release_slot_if_knocked_out() -> void:
	if current_target == null or not is_instance_valid(current_target):
		return
	if not _uses_melee_slot(current_target) or not current_target.has_melee_slot(self):
		return
	var moved := global_position - _knockback_origin
	moved.y = 0.0
	if moved.length() > KNOCKBACK_RELEASE_DISTANCE:
		_release_melee_slot()

func _release_melee_slot() -> void:
	# A unit born in the frame it goes is not ready yet.
	if nav != null:
		nav.target_desired_distance = data.attack_range if data else 1.0
	if current_target != null and is_instance_valid(current_target) and current_target.has_method(&"release_melee_slot"):
		current_target.release_melee_slot(self)
 
## Melee units holding a place around the hero, not counting this one.
func _get_active_melee_attackers_count(cmd: Node3D) -> int:
	var count: int = 0
	_update_node_cache()
	for e in _cached_enemies:
		if e == self or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		var other := e as Enemy
		if other != null and not other.is_dead and other.current_target == cmd and other._holds_hero_place:
			count += 1
			if count >= GameConfig.max_aggro_melee:
				return count
	return count


## At most max_aggro_melee regular melee units close in on the hero. True when this unit may: it
## already holds a place, takes a free one, or needs none (ranged, flying, FRENZY, boss).
func _try_hold_hero_place(cmd: Node3D) -> bool:
	# Units that chase the commander only have no limit on how many attack it, nor have allies on theirs.
	if chase_commander_only or is_ally:
		return true
	if _holds_hero_place or is_boss() or is_frenzied or data == null or data.is_ranged or data.is_flying:
		return true
	if _get_active_melee_attackers_count(cmd) >= GameConfig.max_aggro_melee:
		return false
	_holds_hero_place = true
	return true


## A waiting unit the hero hits fights back: it takes the place of the holder farthest from the
## hero, when that one is farther than this unit and not winding up a swing.
func _take_over_hero_place(cmd: Node3D) -> void:
	if not _try_hold_hero_place(cmd):
		var farthest: Enemy = null
		var best := global_position.distance_squared_to(cmd.global_position)
		for e in _cached_enemies:
			var other := e as Enemy
			if other == null or other == self or not is_instance_valid(other) or other.is_dead:
				continue
			if other.current_target != cmd or not other._holds_hero_place or other.attack_windup_timer > 0.0:
				continue
			var d := other.global_position.distance_squared_to(cmd.global_position)
			if d > best:
				best = d
				farthest = other
		if farthest == null:
			return
		farthest._holds_hero_place = false
		farthest.change_state(Enums.EnemyState.WAIT)
		_holds_hero_place = true
	change_state(Enums.EnemyState.CHASE)


## Follows the hero up to crowd_wait_ring and faces it there until a place comes free.
func _wait_near_hero(delta: float) -> void:
	var to_hero := current_target.global_position - global_position
	to_hero.y = 0.0
	if to_hero.length() > GameConfig.crowd_wait_ring + WAIT_RING_TOLERANCE:
		if _wait_phase != WaitPhase.WALKING_IN:
			_wait_phase = WaitPhase.WALKING_IN
			_play_locomotion_anim()
		_path_timer += delta
		if _path_timer >= PATH_UPDATE_INTERVAL:
			_path_timer = 0.0
			nav.target_position = current_target.global_position
		var dir := nav.get_next_path_position() - global_position
		dir.y = 0.0
		_move_towards_direction(dir if dir.length_squared() > 0.001 else to_hero)
		return
	if _wait_phase != WaitPhase.STANDING:
		_wait_phase = WaitPhase.STANDING
		play_anim(&"general/Idle_B", 1.0)
	_turn_to_attack_target()
 
## Target died, became RUINED/skipped. Choose again instead of waiting for the next retarget_interval scan. 
func _retarget_now() -> void:
	if is_frenzied:
		change_state(Enums.EnemyState.FRENZY)
		return
	change_state(Enums.EnemyState.ADVANCE)
	_find_best_target()

## Temporarily ignores full melee target so unit can pick another.
func _skip_full_target(t) -> void:
	if not is_instance_valid(t) or not _uses_melee_slot(t):
		return
	if t.is_in_group(&"fortress") or t.has_melee_slot(self):
		return
	_full_targets_until[t.get_instance_id()] = life_timer + GameConfig.crowd_full_target_ignore_time

func _is_skipped_full_target(t: Node3D) -> bool:
	var id := t.get_instance_id()
	if not _full_targets_until.has(id):
		return false
	if life_timer >= float(_full_targets_until[id]):
		_full_targets_until.erase(id)
		return false
	return true

## Walking states hand their velocity to the NavAgent and move with the safe velocity it
## returns (one physics frame later). Standing, attacking and knockback keep their own velocity.
func _apply_avoidance(delta: float) -> void:
	_rest_avoidance(delta)
	if not nav.avoidance_enabled:
		return
	if _following_charge_lane or _steers_without_avoidance():
		# Straight charges must reach the physical collider before taking a detour.
		nav.velocity = Vector3.ZERO
		_has_safe_velocity = false
		_stall_time = 0.0
		return
	var walking := (current_state == Enums.EnemyState.ADVANCE
		or current_state == Enums.EnemyState.CHASE
		or current_state == Enums.EnemyState.FRENZY
		or (current_state == Enums.EnemyState.WAIT and _wait_phase == WaitPhase.WALKING_IN))
	var desired := Vector3(velocity.x, 0.0, velocity.z) if walking else Vector3.ZERO
	if chase_commander_only and _restart_avoidance:
		# The safe velocity still held is the one from before the swing: it would jerk the unit that way.
		_has_safe_velocity = false
		_restart_avoidance = desired.length_squared() <= 0.001
	var blocked := (walking and _has_safe_velocity and desired.length() > 0.1
		and _safe_velocity.length() < desired.length() * 0.25)
	_stall_time = _stall_time + delta if blocked else 0.0
	if not blocked:
		_sidestep_sign = 0.0
		_sidestep_flip_at = 1.0
	var feed := desired
	# RVO stops when walking straight at an obstacle and never picks a side. Ask for a sideways move instead.
	var to_dest := Vector3(nav.target_position.x - global_position.x, 0.0, nav.target_position.z - global_position.z)
	if blocked and to_dest.length() > 1.5:
		var left := Vector3(-desired.z, 0.0, desired.x).normalized()
		if _sidestep_sign == 0.0:
			_sidestep_sign = _pick_sidestep(left, to_dest)
		elif _stall_time >= _sidestep_flip_at:
			_sidestep_sign = -_sidestep_sign
			_sidestep_flip_at += 1.0
		feed = (desired.normalized() * 0.35 + left * _sidestep_sign).normalized() * desired.length()
	nav.max_speed = maxf(desired.length(), 0.01)
	nav.velocity = feed
	if walking and _has_safe_velocity and desired.length_squared() > 0.001:
		velocity.x = _safe_velocity.x
		velocity.z = _safe_velocity.z


## Turns avoidance off while nothing to steer around is near, and on again in good time. Bosses keep theirs, and a
## unit whose avoidance someone else turned off is left as it is.
func _rest_avoidance(delta: float) -> void:
	if is_boss() or not (nav.avoidance_enabled or _avoidance_rests):
		return
	_avoidance_look -= delta
	if _avoidance_look > 0.0:
		return
	_avoidance_look = AVOIDANCE_LOOK_INTERVAL
	# What it may walk until it looks again, with room to turn aside.
	var reach := nav.radius + AVOIDANCE_MARGIN + _move_speed() * AVOIDANCE_LOOK_INTERVAL * 2.0
	var rests := not NearObstacles.any_near(nav.get_navigation_map(), global_position, reach)
	if rests == _avoidance_rests:
		return
	_avoidance_rests = rests
	nav.avoidance_enabled = not rests
	# The answer still held is an old one, and nothing blocks a unit in the open.
	_has_safe_velocity = false
	_stall_time = 0.0
	_sidestep_sign = 0.0
	_sidestep_flip_at = 1.0


## True while the unit walks its last metres without avoidance (see BossEnemy).
func _steers_without_avoidance() -> bool:
	return false


## +1 = step left, -1 = step right. The side the destination lies on; when it is straight ahead,
## the side with open navmesh (not a corridor wall).
func _pick_sidestep(left: Vector3, to_dest: Vector3) -> float:
	var lean := left.dot(to_dest.normalized())
	if absf(lean) > 0.3:
		return signf(lean)
	var map := nav.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return 1.0  # map not synced yet (first frames)
	var l := global_position + left * 1.2
	var r := global_position - left * 1.2
	var off_l := Vector2(NavigationServer3D.map_get_closest_point(map, l).x - l.x, NavigationServer3D.map_get_closest_point(map, l).z - l.z).length()
	var off_r := Vector2(NavigationServer3D.map_get_closest_point(map, r).x - r.x, NavigationServer3D.map_get_closest_point(map, r).z - r.z).length()
	return 1.0 if off_l <= off_r else -1.0


func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if _avoidance_rests:
		return
	_safe_velocity = safe_velocity
	_has_safe_velocity = true


func apply_commander_taunt(commander_node: Node3D, duration: float) -> void:
	if net_link != null:
		net_link.send_taunt(commander_node, duration)
		return
	if is_dead or spawn_grace or is_in_spawn_zone or is_effect_warded():
		return
	if commander_node == null or not is_instance_valid(commander_node):
		return
 
	# Bosses are immune to taunt, and a unit in FRENZY ignores it.
	if is_boss() or is_in_group(&"boss") or is_frenzied:
		return
 
	# Battle Cry pulls every regular unit, a rushing Brute too: its rush ends here.
	end_rush(false)
	taunted_by_player = true
	taunt_timer = maxf(taunt_timer, duration)
	taunted_by_decoy = not commander_node.is_in_group(&"commander")
	taunt_anchor = commander_node if taunted_by_decoy else null
 
	set_target(commander_node)
	if not _try_hold_hero_place(commander_node):
		change_state(Enums.EnemyState.WAIT)
		return
 
	if current_state == Enums.EnemyState.ADVANCE or current_state == Enums.EnemyState.WAIT or current_state == Enums.EnemyState.SPAWN:
		change_state(Enums.EnemyState.CHASE)
	elif current_state == Enums.EnemyState.CHASE:
		_retarget_timer = 0.0
 
func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if is_dead or spawn_grace or is_reviving:
		return 0
 
	var info: DamageInfo = null
	if damage_input is DamageInfo:
		info = damage_input
	elif damage_input is int:
		info = DamageInfo.new(damage_input, p_damage_type)
 
	if info == null:
		return 0
	if net_link != null:
		return net_link.send_hit(info)
	# Nothing its own side does hurts an ally.
	if is_ally and BattleSide.is_hero_side(info.source):
		return 0
	_credit_ally_hit(info)
	if info.guard_break > 0.0:
		break_guard(info.guard_break)
 
	# Burn ticks are not fresh hits: they neither turn the unit nor keep its chase going.
	if not is_ally and not info.is_dot and BattleSide.is_hero_side(info.source):
		_on_hit_by_hero()

	if DamageCalc.resolve(info, self) <= 0:
		if info.immune and info.is_from_commander():
			EventBus.damage_immune.emit(self, info)
		return 0

	if has_ward and not info.is_dot and not info.is_true:
		_spend_ward()
		if info.is_from_commander():
			EventBus.damage_immune.emit(self, info)
		return 0
 
	if info.knockback_force > 0.0:
		var kb_dir := info.hit_direction
		kb_dir.y = 0.0
		var dir_norm := kb_dir.normalized() if kb_dir.length_squared() > 0.001 else Vector3.FORWARD
		apply_knockback(dir_norm * info.knockback_force)
	if info.poise_damage > 0 and not _holds_its_siege() and not is_effect_warded() and not _take_poise_hit(info):
		_start_sword_nudge(info)
 
	var actual_damage := health.take_damage(info)
	_notify_weapon_hit(info, actual_damage)
	return actual_damage


## What an ally hits or kills counts as the commander's.
func _credit_ally_hit(info: DamageInfo) -> void:
	if not is_ally and BattleSide.is_ally(info.source):
		info.hit_by_commander = true


func _notify_weapon_hit(info: DamageInfo, actual_damage: int) -> void:
	if actual_damage > 0 and not info.is_weapon_effect and is_instance_valid(info.source):
		if info.source.has_method(&"on_weapon_hit"):
			info.source.call(&"on_weapon_hit", self, info)


## Product of the receiver's damage reduction factors (the curse card), which may depend on who
## dealt info. 1.0 = none.
func get_taken_mult(info: DamageInfo = null) -> float:
	var wound := 1.0 + wound_pct if wound_timer > 0.0 else 1.0
	if mark_timer > 0.0 and info != null and info.is_from_commander():
		wound *= 1.0 + mark_pct
	if curse == null:
		return wound
	if info != null and info.is_from_commander():
		return curse.taken_mult_commander * wound
	return curse.taken_mult_other * wound

 
## Staggers the enemy and pushes it about `distance` metres along `direction`.
## Bosses and knockback-immune units ignore it, like any knockback.
func apply_displacement(direction: Vector3, distance: float) -> void:
	if net_link != null:
		net_link.send_effect(CoopProtocol.Effect.PUSH, distance, 0.0, direction)
		return
	var stagger := GameConfig.enemy_stagger_time
	if stagger <= 0.0:
		return
	if _ignores_knockback():
		return
	# Speed falls linearly during the stagger, so the distance covered is v*t - decay*t^2/2.
	var speed := (distance + 0.5 * KNOCKBACK_DECAY * stagger * stagger) / stagger
	# The push is added to the current velocity, so drop the walking velocity to cover the full distance.
	velocity.x = 0.0
	velocity.z = 0.0
	apply_knockback(direction.normalized() * (speed / KNOCKBACK_IMPULSE_SCALE))

## A besieging unit does not let a sword stop it, until it is taunted or turns on the commander.
func _holds_its_siege() -> bool:
	return besieging and not taunted_by_player and not turned_on_hero


## Makes a besieging unit fight back.
func turn_on_hero() -> void:
	if not besieging or turned_on_hero or is_dead:
		return
	turned_on_hero = true
	_retarget_now()


func _ignores_knockback() -> bool:
	if is_dead or spawn_grace or _holds_its_siege() or is_effect_warded():
		return true
	return is_boss() or is_in_group(&"boss") or knockback_immune or knockback_immunity_timer > 0.0

## Drops provocation and taunt, and picks a new target by the normal priorities if the commander was the target.
func release_commander_aggro() -> void:
	if is_dead or net_link != null:
		return
	provoked_by_player = false
	provoked_timer = 0.0
	_clear_taunt_flags()
	taunt_timer = 0.0
	hero_mode = HeroMode.OPEN
	hero_chase_left = 0.0
	if _is_hero(current_target):
		_retarget_now()


## Regular units on the lane roll for the hero; bosses, Hazard room units, FRENZY units and
## units that ignore the hero do not.
func _uses_hero_rolls() -> bool:
	if is_boss() or in_hazard_room or is_frenzied or besieging or is_ally or data == null:
		return false
	return not data.ignores_hero


func _hero_roll(chance: float) -> bool:
	_hero_roll_ready_at = life_timer + GameConfig.player_roll_cooldown
	return hero_rng.randf() < chance


func _start_hero_chase() -> void:
	hero_mode = HeroMode.CHASE
	hero_chase_left = GameConfig.player_chase_duration
	if taunted_by_player:
		return
	_find_best_target()
	if not _is_hero(current_target):
		return
	match current_state:
		Enums.EnemyState.ADVANCE, Enums.EnemyState.SPAWN:
			change_state(Enums.EnemyState.CHASE)
		Enums.EnemyState.WAIT:
			# Queued at a structure: go now instead of standing out the queue timer.
			if _try_hold_hero_place(current_target):
				change_state(Enums.EnemyState.CHASE)
		Enums.EnemyState.ATTACK:
			# Not mid-swing and the hero is out of reach: leave the old swing rhythm at once.
			var gap := current_target.global_position - global_position
			gap.y = 0.0
			if (is_attacking_active or attack_windup_timer <= 0.0) and gap.length() > _melee_reach():
				is_attacking_active = false
				change_state(Enums.EnemyState.CHASE)


func _end_hero_chase() -> void:
	hero_mode = HeroMode.LOCKED if _hero_in_range else HeroMode.OPEN
	hero_chase_left = 0.0
	if not taunted_by_player and _is_hero(current_target):
		_retarget_now()


## Hit by the hero: a chasing unit keeps chasing (its clock starts over), any other turns on the
## hero with player_switch_on_hit_chance, LOCKED or not. Waiting for a place, it takes one.
func _on_hit_by_hero() -> void:
	if is_boss():
		if not _is_charger():
			provoked_by_player = true
			provoked_timer = GameConfig.aggro_duration
		return
	if not _uses_hero_rolls() or _is_charger() or spawn_grace:
		return
	var hero := _get_valid_commander()
	if hero == null or global_position.distance_to(hero.global_position) > _hero_chase_limit():
		return
	if hero_mode == HeroMode.CHASE:
		hero_chase_left = GameConfig.player_chase_duration
		if current_state == Enums.EnemyState.WAIT and current_target == hero:
			_take_over_hero_place(hero)
		return
	if hero_rng.randf() < GameConfig.player_switch_on_hit_chance:
		_start_hero_chase()


## How far the hero may be for this unit to go after it: leash_distance, and once the chase budget
## is used up only close enough to hit back.
func _hero_chase_limit() -> float:
	if hero_chase_spent < GameConfig.player_chase_budget:
		return GameConfig.leash_distance
	var rng: float = data.attack_range if data != null else 1.5
	return maxf(GameConfig.player_hit_back_radius, rng + HERO_HIT_RADIUS)


## Per frame: rolls when the hero walks into aggro_range, runs the chase clock and unlocks a
## LOCKED unit once the hero has left its range.
func _update_hero_rules(delta: float) -> void:
	if is_boss():
		return
	if not _uses_hero_rolls():
		if hero_mode != HeroMode.OPEN:
			hero_mode = HeroMode.OPEN
			hero_chase_left = 0.0
		return
	if spawn_grace or _is_charger():
		# Spotting starts once the unit walks the lane on foot: a hero already there then counts.
		_hero_in_range = false
		return
	var hero := _get_valid_commander()
	var was_in_range := _hero_in_range
	var dist := INF
	if hero != null:
		var d := hero.global_position - global_position
		d.y = 0.0
		dist = d.length()
	_hero_in_range = hero != null and dist <= data.aggro_range
	match hero_mode:
		HeroMode.OPEN:
			if _hero_in_range and not was_in_range and life_timer >= _hero_roll_ready_at 					and hero_chase_spent < GameConfig.player_chase_budget:
				if _hero_roll(GameConfig.player_chase_chance):
					_start_hero_chase()
		HeroMode.CHASE:
			if not taunted_by_player:
				hero_chase_left -= delta
				if current_state != Enums.EnemyState.ATTACK:
					hero_chase_spent += delta
			if hero == null or dist > _hero_chase_limit() or hero_chase_left <= 0.0:
				_end_hero_chase()
		HeroMode.LOCKED:
			if not _hero_in_range:
				hero_mode = HeroMode.OPEN

func apply_knockback(force_vector: Vector3) -> void:
	if net_link != null:
		net_link.send_effect(CoopProtocol.Effect.KNOCK, 0.0, 0.0, force_vector)
		return
	if _ignores_knockback():
		return
	var kb_dir := force_vector
	kb_dir.y = 0.0
	var force_mag := force_vector.length()
	if force_mag <= 0.001 or kb_dir.length_squared() <= 0.001:
		return
	velocity += kb_dir.normalized() * (force_mag * KNOCKBACK_IMPULSE_SCALE)
	if current_state != Enums.EnemyState.STAGGER:
		_knockback_origin = global_position
	if current_state == Enums.EnemyState.ATTACK:
		attack_windup_timer = 0.0
		is_attacking_active = false
	_previous_state = current_state if current_state != Enums.EnemyState.STAGGER else _previous_state
	change_state(Enums.EnemyState.STAGGER)
	# A blow at a frozen unit does not thaw it.
	stagger_timer = maxf(GameConfig.enemy_stagger_time, frozen_timer)
	_poise_push = false


## Poise of a regular unit; 0 for bosses and units without poise, which never break.
func max_poise() -> int:
	if data == null or is_boss():
		return 0
	return maxi(0, data.poise)


func is_poise_broken() -> bool:
	return poise_break_timer > 0.0


## A sword hit of the commander. Unbroken, it takes poise; at 0 the unit breaks for
## enemy_poise_break_time. Broken (the breaking hit included), each hit cancels the wind-up and
## pushes the unit back the hit's sword_knockback, light or not.
## Poise taken stays until the break; it does not come back alone.
func _take_poise_hit(info: DamageInfo) -> bool:
	var full := max_poise()
	if full <= 0 or is_dead:
		return false
	if not is_poise_broken():
		if poise_left < 0:
			poise_left = full
		poise_left = maxi(0, poise_left - info.poise_damage)
		if poise_left > 0:
			return false
		_begin_poise_break()
	var dir := info.hit_direction
	dir.y = 0.0
	if dir.length_squared() <= 0.001 and is_instance_valid(info.source) and info.source is Node3D:
		dir = global_position - (info.source as Node3D).global_position
		dir.y = 0.0
	var away := dir.normalized() if dir.length_squared() > 0.001 else -_facing()
	var distance := info.sword_knockback
	# Light units (those with a sword nudge) keep their clip: the break only cuts the swing and slides.
	if data != null and data.sword_nudge > 0.0:
		_poise_slide_back(away, distance)
	else:
		_poise_push_back(away, distance)
	return true


func _begin_poise_break() -> void:
	poise_left = 0
	poise_break_timer = GameConfig.enemy_poise_break_time
	if _markers != null:
		_markers.set_poise_broken(true)


## Breaks the unit's poise at once, whatever is left of it, and pushes it distance metres along direction. Refused for
## a unit without poise (a boss), a dead or warded one, and one a skill holds steady.
func break_poise(direction: Vector3, distance: float) -> bool:
	if max_poise() <= 0 or is_dead or is_reviving or spawn_grace or is_effect_warded() or _holds_its_siege():
		return false
	if net_link != null:
		return net_link.send_effect(CoopProtocol.Effect.POISE, distance, 0.0, direction)
	if not is_poise_broken():
		_begin_poise_break()
	direction.y = 0.0
	var away := direction.normalized() if direction.length_squared() > 0.001 else -_facing()
	if data.sword_nudge > 0.0:
		_poise_slide_back(away, distance)
	else:
		_poise_push_back(away, distance)
	return true


## The break push of a light unit: the swing being wound up starts over (its clip from the top) and
## the unit slides distance metres back over enemy_poise_push_stagger, without a stagger, so its
## walk or attack clip goes on.
func _poise_slide_back(direction: Vector3, distance: float) -> void:
	if is_dead or spawn_grace or is_boss():
		return
	if current_state == Enums.EnemyState.ATTACK and not is_attacking_active:
		attack_windup_timer = 0.0
		_cancel_swing_mark()
		_lunge_left = 0.0
		_lunge_started = false
		_play_attack_anim()
	if distance <= 0.0:
		return
	_start_slide(direction * distance, GameConfig.enemy_poise_push_stagger)


## A sword hit slides a light unit back along the hit by its sword_knockback times
## EnemyData.sword_nudge. It leaves the state alone (a wind-up goes on), sets no immunity and
## ignores knockback_immune. A break push replaces it.
func _start_sword_nudge(info: DamageInfo) -> void:
	if data == null or data.sword_nudge <= 0.0 or is_dead or spawn_grace or is_boss():
		return
	var dir := info.hit_direction
	dir.y = 0.0
	if dir.length_squared() <= 0.001 and is_instance_valid(info.source) and info.source is Node3D:
		dir = global_position - (info.source as Node3D).global_position
		dir.y = 0.0
	var distance := info.sword_knockback * data.sword_nudge
	if dir.length_squared() <= 0.001 or distance <= 0.0:
		return
	_start_slide(dir.normalized() * distance, GameConfig.enemy_sword_nudge_time)


## Moves the unit by offset over duration game seconds for a skill's push or pull: it slides,
## easing out, and keeps doing what it was doing (a wind-up goes on, no stagger, no immunity). A
## pull (pull true) also stops its own steps while it lasts. Refused for bosses, knockback-immune
## units and dead or spawning ones. Returns whether it slides.
func apply_skill_slide(offset: Vector3, duration: float, pull := false) -> bool:
	if net_link != null:
		return net_link.send_effect(CoopProtocol.Effect.PULL if pull else CoopProtocol.Effect.SLIDE, duration, 0.0, offset)
	if is_dead or is_reviving or spawn_grace or is_boss() or is_in_group(&"boss") or knockback_immune or is_effect_warded():
		return false
	var flat := Vector3(offset.x, 0.0, offset.z)
	if flat.length_squared() <= 0.0001:
		return false
	_start_slide(flat, duration)
	_pulled = pull
	return true


## Stuns the unit for duration game seconds (at most enemy_stun_max_time): it stops where it is and
## its wind-up is cancelled. A stun only refreshes, never adds up, and once it ends the unit cannot
## be stunned for enemy_stun_immunity_time. Refused for bosses and dead, reviving or spawning units.
func apply_stun(duration: float) -> bool:
	if net_link != null:
		return net_link.send_effect(CoopProtocol.Effect.STUN, duration, 0.0)
	if is_dead or is_reviving or spawn_grace or is_boss() or is_in_group(&"boss") or is_effect_warded() or duration <= 0.0:
		return false
	if stun_immunity_timer > 0.0:
		return false
	var time := minf(duration, GameConfig.enemy_stun_max_time)
	if current_state != Enums.EnemyState.STAGGER:
		_knockback_origin = global_position
		_previous_state = current_state
	if current_state == Enums.EnemyState.ATTACK:
		attack_windup_timer = 0.0
		is_attacking_active = false
	velocity.x = 0.0
	velocity.z = 0.0
	change_state(Enums.EnemyState.STAGGER)
	stagger_timer = maxf(stagger_timer, time)
	_show_stun_halo(time)
	# Like a poise break, the stun sets no knockback immunity when it ends.
	_poise_push = true
	stun_immunity_timer = time + GameConfig.enemy_stun_immunity_time
	return true


## A stun that may last longer than enemy_stun_max_time. Refused when a stun is.
func apply_long_stun(duration: float) -> bool:
	if not apply_stun(duration):
		return false
	if duration > stagger_timer:
		stagger_timer = duration
		_show_stun_halo(duration)
		stun_immunity_timer = duration + GameConfig.enemy_stun_immunity_time
	return true


## Throws the unit back: a stun (apply_stun, with its cap and cool-down) that also slides it by offset.
## A unit that ignores knockback is only stunned. Refused when the stun is.
func apply_stun_push(offset: Vector3, duration: float) -> bool:
	var stays := _ignores_knockback()
	if not apply_stun(duration):
		return false
	var flat := Vector3(offset.x, 0.0, offset.z)
	var distance := flat.length()
	if stays or distance <= 0.01:
		return true
	# The slide ends with the settle time of the stagger; a short one stops by itself before that.
	var time := maxf(0.05, stagger_timer - GameConfig.enemy_poise_settle_time)
	var speed := distance / time + 0.5 * KNOCKBACK_DECAY * time \
			if distance > 0.5 * KNOCKBACK_DECAY * time * time else sqrt(2.0 * KNOCKBACK_DECAY * distance)
	velocity.x = flat.x / distance * speed
	velocity.z = flat.z / distance * speed
	return true


## Freezes the unit for duration game seconds: a stun (apply_stun, with its cap and cool-down) with its
## animation paused and ice over its meshes. Refused when the stun is.
func apply_freeze(duration: float) -> bool:
	if net_link != null:
		return net_link.send_effect(CoopProtocol.Effect.FREEZE, duration, 0.0)
	if not apply_stun(duration):
		return false
	frozen_timer = maxf(frozen_timer, minf(duration, GameConfig.enemy_stun_max_time))
	_set_frozen_look(true)
	return true


## A freeze that waits for no cool-down, left by a stun, another freeze or itself. Refused where a stun is for another reason.
func apply_freeze_anew(duration: float) -> bool:
	if net_link != null:
		return net_link.send_effect(CoopProtocol.Effect.FREEZE_ANEW, duration, 0.0)
	var rest := stun_immunity_timer
	stun_immunity_timer = 0.0
	if apply_freeze(duration):
		return true
	stun_immunity_timer = rest
	return false


## Throws the unit up by height metres and stuns it for stun game seconds, or for as long as it is in the air when that
## is longer; push is how far it is flung over the ground on the way. One that is up already may be thrown again,
## else a unit that cannot be stunned yet is not thrown either. One no blow can push is only stunned. Refused where a
## stun is.
func apply_launch(height: float, stun: float, push := Vector3.ZERO) -> bool:
	if net_link != null:
		return net_link.launch(height, stun, push)
	if is_reviving:
		return false
	if is_thrown_up():
		stun_immunity_timer = 0.0
	var time := EnemyFlight.time_of(height)
	if not apply_stun(stun if knockback_immune else maxf(stun, time)):
		return false
	if knockback_immune or time <= 0.0:
		return true
	fly_up(height)
	push.y = 0.0
	if not push.is_zero_approx():
		_start_slide(push, time * 0.9)
	return true


## The flight of its model alone.
func fly_up(height: float) -> void:
	if _aloft == null:
		_aloft = EnemyFlight.new(get_node_or_null(^"Model") as Node3D)
	_aloft.throw_up(height)


## Keeps a unit that was thrown up at a height for seconds: what holds it (a whirlwind) tells it anew each tick.
func hold_aloft(height: float, seconds: float) -> void:
	if is_thrown_up():
		_aloft.hold(height, seconds)


func is_thrown_up() -> bool:
	return _aloft != null


## Metres its model is off the ground after a throw.
func thrown_height() -> float:
	return _aloft.height if _aloft != null else 0.0


## It cannot do anything before it is down, however long the stun was.
func _tick_aloft(delta: float) -> void:
	if _aloft == null:
		return
	if not _aloft.tick(delta):
		_aloft = null
	elif current_state == Enums.EnemyState.STAGGER:
		stagger_timer = maxf(stagger_timer, FLIGHT_STUN_LEFT)
		stun_immunity_timer = maxf(stun_immunity_timer, stagger_timer + GameConfig.enemy_stun_immunity_time)
		if is_instance_valid(_stun_halo):
			_stun_halo_left = maxf(_stun_halo_left, stagger_timer)
	if is_instance_valid(_stun_halo):
		_stun_halo.position.y = head_height() + STUN_HALO_GAP + thrown_height()


## Down at once: it died or lies down to revive.
func _end_aloft() -> void:
	if _aloft != null:
		_aloft.land()
	_aloft = null


## True while the unit shows the stars of a stun longer than STUN_HALO_MIN.
func is_long_stunned() -> bool:
	return _stun_halo_left > 0.0


## Shows the stars over the head for a stun of seconds, when it is longer than STUN_HALO_MIN.
func _show_stun_halo(seconds: float) -> void:
	if seconds <= STUN_HALO_MIN:
		return
	_stun_halo_left = maxf(_stun_halo_left, seconds)
	if is_instance_valid(_stun_halo):
		return
	_stun_halo = StunStars.new()
	# The stars are not the body: no hit flash, tint or ice on them.
	_stun_halo.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_child(_stun_halo)
	_stun_halo.position = Vector3.UP * (head_height() + STUN_HALO_GAP)


func _tick_stun_halo(delta: float) -> void:
	if _stun_halo_left <= 0.0:
		return
	_stun_halo_left -= delta
	if _stun_halo_left <= 0.0 or current_state != Enums.EnemyState.STAGGER:
		_hide_stun_halo()


## For what shows better than the stars that the unit cannot move (the block of ice round it).
func cover_stun_stars() -> void:
	if is_instance_valid(_stun_halo):
		_stun_halo.hide()


func _hide_stun_halo() -> void:
	_stun_halo_left = 0.0
	if is_instance_valid(_stun_halo):
		_stun_halo.queue_free()
	_stun_halo = null


## Metres from the feet to the top of the model. Measured once: a stun on a whole crowd would otherwise walk every
## model in the same frame.
func head_height() -> float:
	if _head_height < 0.0:
		_head_height = _head_top()
	return _head_height


## Height of the highest visible mesh above the unit's feet.
func _head_top() -> float:
	var top := 0.0
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null or mesh == _stun_halo or not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var box := global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		top = maxf(top, box.end.y)
	return top if top > 0.0 else 1.8


func _tick_freeze(delta: float) -> void:
	if frozen_timer <= 0.0:
		return
	frozen_timer = maxf(0.0, frozen_timer - delta)
	if frozen_timer <= 0.0 or current_state != Enums.EnemyState.STAGGER:
		frozen_timer = 0.0
		_set_frozen_look(false)


## Ends a freeze at once.
func _thaw() -> void:
	if frozen_timer > 0.0:
		frozen_timer = 0.0
		_set_frozen_look(false)


## Pauses or resumes the animation and puts the ice on or takes it off the body (UnitMarkers.lay_ice).
func _set_frozen_look(on: bool) -> void:
	_update_anim_speed()
	if on:
		_frozen_meshes.assign(HitReactionManager.body_meshes(self))
		for mesh in _frozen_meshes:
			UnitMarkers.lay_ice(mesh, FREEZE_MATERIAL)
		return
	for mesh in _frozen_meshes:
		if is_instance_valid(mesh):
			UnitMarkers.lift_ice(mesh)
	_frozen_meshes.clear()


## Slides the unit by offset over duration game seconds, easing out, without touching its state.
func _start_slide(offset: Vector3, duration: float) -> void:
	_nudge_offset = offset
	_nudge_duration = maxf(0.01, duration)
	_nudge_timer = _nudge_duration


func _tick_sword_nudge(delta: float) -> void:
	if _nudge_timer <= 0.0:
		return
	if current_state == Enums.EnemyState.STAGGER and not is_thrown_up():
		_nudge_timer = 0.0
		_pulled = false
		return
	var before := _ease_out(1.0 - _nudge_timer / _nudge_duration)
	_nudge_timer = maxf(0.0, _nudge_timer - delta)
	move_and_collide(_nudge_offset * (_ease_out(1.0 - _nudge_timer / _nudge_duration) - before))
	if _nudge_timer <= 0.0:
		_pulled = false


static func _ease_out(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


## Only the break counts down; poise taken before it does not come back with time.
func _tick_poise(delta: float) -> void:
	if poise_break_timer > 0.0:
		poise_break_timer = maxf(0.0, poise_break_timer - delta)
		if poise_break_timer <= 0.0:
			_end_poise_break()


## The poise is full again once the break ends.
func _end_poise_break() -> void:
	poise_break_timer = 0.0
	poise_left = max_poise()
	if _markers != null:
		_markers.set_poise_broken(false)


## The push of a broken unit: cancels the wind-up and slides it distance metres back in a
## short stagger, then it walks on. Knockback immunity and its timer do not stop it, and it sets no
## immunity afterwards.
func _poise_push_back(direction: Vector3, distance: float) -> void:
	if is_dead or spawn_grace or is_boss():
		return
	var stagger: float = maxf(0.01, GameConfig.enemy_poise_push_stagger)
	var speed := (distance + 0.5 * KNOCKBACK_DECAY * stagger * stagger) / stagger
	if current_state != Enums.EnemyState.STAGGER:
		_knockback_origin = global_position
		_previous_state = current_state
	if current_state == Enums.EnemyState.ATTACK:
		attack_windup_timer = 0.0
		is_attacking_active = false
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	change_state(Enums.EnemyState.STAGGER)
	stagger_timer = maxf(stagger + maxf(0.0, GameConfig.enemy_poise_settle_time), frozen_timer)
	_poise_push = true
 
func _on_health_damaged(_amount: int, info: DamageInfo) -> void:
	if health.hp > 0:
		_check_invuln_trigger()
		return
	# The hit that takes HP to 0 names the killer; true damage is scripted, not a kill.
	if info != null and not info.is_true:
		killer_source = &"HERO" if info.is_from_commander() else &"TOWER"
		last_hitter = info.source
		if info.is_from_commander() and not is_boss() and (PassiveRunner.cleanses_dead(get_tree() if is_inside_tree() else null) \
				or (is_instance_valid(info.source) and info.source.get(&"cleanses_dead") == true)):
			cleansed = true
	# A unit about to revive is not killed yet.
	if info == null or info.is_true or _will_revive():
		return
	if not is_ally:
		_last_blow = info
		EventBus.enemy_slain.emit(self, info)
	if not is_ally and is_instance_valid(info.source) and info.source.is_in_group(&"commander"):
		EventBus.commander_enemy_killed.emit(info.source, not info.is_skill)


## The end of an ally, struck down or out of time (HeroAlly): it falls and is gone, with no kill, no reward, no blast,
## no rising again and nothing of what a unit of its kind does as it dies.
func fall_as_ally() -> void:
	if is_dead:
		return
	is_dead = true
	is_reviving = false
	if _markers != null:
		_markers.refresh()
	_cancel_blast()
	_cut_moves()
	remove_from_group(BattleSide.ALLY_GROUP)
	allies.erase(self)
	collision_layer = 0
	collision_mask = 0
	if _body_shape != null:
		_body_shape.set_deferred("disabled", true)
	for hurt_shape in _hurt_shapes:
		hurt_shape.set_deferred("disabled", true)
	change_state(Enums.EnemyState.DEAD)


## False for what is built like a unit but does not walk and fight: a stake, a cocoon, a crystal.
func can_change_sides() -> bool:
	return true


## Called by HeroAlly once the unit is one: it wants nothing now but the wild units.
func join_hero_side() -> void:
	is_in_spawn_zone = false
	spawn_grace = false
	rush_active = false
	besieging = false
	breaking_through = false
	is_frenzied = false
	# Faster than its kind, or it would never catch one that walks away from it.
	speed_multiplier = wave_speed_mult * HeroAlly.HASTE
	lane_path = null
	_foe = null
	_holds_hero_place = false
	_release_melee_slot()
	if _markers != null:
		_markers.refresh()


## Its HP runs down to hp, without a hit.
func drain_to(hp: float) -> void:
	health.restore_state(hp, health.max_hp, 0.0)


## The damage of an ally's blows: its base times mult, as the wave's factor is for a wild unit. HP grows far faster than
## damage over a run, so an ally hits by the wave's HP factor (DemonHost).
func set_ally_damage(mult: float) -> void:
	wave_dmg_mult = mult
	if data != null:
		scaled_damage = data.get_scaled_damage(mult)


## True while target can still be fought; it may be gone already.
func is_foe_alive(target: Variant) -> bool:
	return is_instance_valid(target) and target is Node3D and _is_target_valid(target as Node3D)


## Looks for somebody to fight right away.
func pick_foe() -> void:
	_foe_until = 0.0
	_find_best_target()


func is_in_attack_state() -> bool:
	return current_state == Enums.EnemyState.ATTACK


## The group of the units that fight on this one's side.
func side_group() -> StringName:
	return BattleSide.ALLY_GROUP if is_ally else &"enemy"


## Ends whatever long move the unit is in the middle of. Override where a kind has such moves.
func _cut_moves() -> void:
	pass


## The commander's blade turned this unit: it counts as its kill, with the gold, the experience and the wave's
## count, the frame before it changes sides (HeroAlly.turn).
func be_counted_as_kill() -> void:
	killer_source = &"HERO"
	hit_by_commander = true
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander != null:
		EventBus.commander_enemy_killed.emit(commander, true)
	if besieging:
		_emit_died_without_reward()
	elif data != null and not in_hazard_room:
		_grant_kill_rewards()


## Drops what the fight has put on the unit so far: slows, burns, wounds, ice, stuns, the poise break, the taunt.
func shake_off_effects() -> void:
	_slows.clear()
	wound_pct = 0.0
	wound_timer = 0.0
	burn_timer = 0.0
	_thaw()
	_hide_stun_halo()
	if is_poise_broken():
		_end_poise_break()
	_clear_taunt_flags()
	taunt_timer = 0.0
	provoked_by_player = false
	provoked_timer = 0.0
	hero_mode = HeroMode.OPEN
	hero_chase_left = 0.0
	stagger_timer = 0.0


## Each kind has a death of its own (_on_died); a unit that fights for the commander just falls.
func _on_health_gone() -> void:
	if is_ally:
		fall_as_ally()
	else:
		_on_died()


func _on_died() -> void:
	if is_dead or is_reviving:
		return
	if is_poise_broken():
		_end_poise_break()
	if _will_revive():
		_start_revive()
		return
	is_dead = true
	if _markers != null:
		_markers.refresh()
	_release_melee_slot()
	remove_from_group(&"enemy")
	collision_layer = 0
	collision_mask = 0
 
	var col_shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col_shape != null:
		col_shape.set_deferred("disabled", true)
	for hurt_shape in _hurt_shapes:
		hurt_shape.set_deferred("disabled", true)
 
	# A room unit is counted by the Hazard Trial when it reaches DEAD, never by the wave.
	if besieging:
		_emit_died_without_reward()
	elif data != null and not in_hazard_room:
		_grant_kill_rewards()

	# A Captain killed still blows up where it fell; a lit Suicide Squad killed does not.
	_cancel_blast()
	if data != null and data.explode_on_death and not cleansed:
		_schedule_death_blast()
	else:
		_set_model_flag(&"set_fuse", false)

	change_state(Enums.EnemyState.DEAD)
	if _flies_off():
		CorpseFlight.start(self, _last_blow)


## True for a unit whose body is thrown by the blow that kills it. Not a boss, which falls in its own way, a thing that never
## walked, or a Captain, whose blast goes off where it fell.
func _flies_off() -> bool:
	return data != null and data.move_speed > 0.0 and not data.explode_on_death and not is_boss() and not is_in_group(&"boss")


## Pays the kill the frame the unit dies: gold with the last-hit share through gold_carry,
## prestige, XP and one Mithril draw, then sends enemy_died. A boss pays its own reward
## through boss_defeated, so its enemy_died carries 0 gold and 0 Mithril.
func _grant_kill_rewards() -> void:
	# A death with no hit on record (a script calling the death directly) is put on the last hitter.
	if killer_source == &"OTHER":
		killer_source = &"HERO" if hit_by_commander else &"TOWER"
	var source := killer_source
	var tree := get_tree() if is_inside_tree() else null
	var rs: RunState = null
	var gold_mgr: GoldManager = null
	if tree != null:
		rs = tree.get_first_node_in_group(&"run_state") as RunState
		gold_mgr = tree.get_first_node_in_group(&"gold_manager") as GoldManager
	var kill_gold: float = _get_kill_gold()
	var display_gold: int = int(round(kill_gold))
	var mithril: int = 0
	var xp: float = 0.0
	if source != &"OTHER":
		if gold_mgr != null and kill_gold > 0.0:
			var pct: float = rs.gold_pct_meta if rs != null else 0.0
			gold_mgr.add_kill_gold(kill_gold * (1.0 + pct), false, global_position)
		if display_gold > 0:
			EventBus.gold_delta.emit(display_gold)
		if rs != null:
			rs.add_prestige(_scaled_prestige())
			mithril = rs.roll_mithril(spawn_wave, _mithril_drop_chance() * reward_scale.w)
			rs.add_mithril(mithril)
		xp = _get_kill_xp(tree) * reward_scale.y * GameModeData.of_run(tree).xp_mult
	EventBus.enemy_died.emit(data.id, spawn_wave, display_gold if source != &"OTHER" else 0, xp, mithril,
			global_position, &"ALLY" if killed_by_ally else source, hit_by_commander, false)


## enemy_died for a unit gone without a kill: a self-destruct, a cull, a victory removal.
func _emit_died_without_reward() -> void:
	var at := global_position if is_inside_tree() else position
	EventBus.enemy_died.emit(data.id if data != null else &"", spawn_wave, 0, 0.0, 0, at, &"OTHER", false, false)


## Gold this unit pays on death with the last-hit share, at the wave it spawned in, before the
## gold bonus. A room unit is always killed by the commander. Bosses pay boss gold instead.
func _get_kill_gold() -> float:
	if data is BossData:
		return 0.0
	if not in_hazard_room and killer_source == &"OTHER":
		return 0.0
	var hero := in_hazard_room or killer_source == &"HERO"
	return GameConfig.wave_rewards.get_kill_gold(data.gold_reward, spawn_wave, hero) * reward_scale.x \
			* GameModeData.of_run(get_tree() if is_inside_tree() else null).gold_mult


## Prestige this unit pays on death. Bosses pay theirs through boss_defeated.
func _get_kill_prestige() -> int:
	if data is BossData:
		return 0
	return data.prestige_reward


## Prestige this kill pays after reward_scale; the fraction waits in _prestige_carry.
func _scaled_prestige() -> int:
	var base := _get_kill_prestige()
	if reward_scale.z >= 1.0:
		return base
	_prestige_carry += float(base) * reward_scale.z
	var whole: int = floori(_prestige_carry + 0.0001)
	_prestige_carry -= float(whole)
	return whole


## Chance of one Mithril on death: basic for the units their data marks basic_mithril, other for
## the rest. Bosses drop theirs through boss_defeated.
func _mithril_drop_chance() -> float:
	if data is BossData:
		return 0.0
	if data.basic_mithril:
		return GameConfig.mithril_drop_pct_basic
	return GameConfig.mithril_drop_pct_other


func _get_kill_xp(tree: SceneTree) -> float:
	var tracker: Node = tree.get_first_node_in_group(&"xp_tracker") if tree != null else null
	if tracker != null and tracker.has_method(&"get_kill_xp"):
		return float(tracker.call(&"get_kill_xp", data.id, hit_by_commander))
	var mult: float = GameConfig.xp_commander_pct if hit_by_commander else GameConfig.xp_tower_only_pct
	return float(data.xp_value) * mult * GameConfig.wave_rewards.get_xp_mult(spawn_wave)
 
func _play_death_anim() -> void:
	var death_anim: StringName = &""
	if anim_player != null:
		if anim_player.has_animation(&"general/Death_A"):
			death_anim = &"general/Death_A"
		elif anim_player.has_animation(&"general/Death_B"):
			death_anim = &"general/Death_B"
		elif anim_player.has_animation(&"Death_A"):
			death_anim = &"Death_A"
		elif anim_player.has_animation(&"Death_B"):
			death_anim = &"Death_B"
 
	var delay: float = 0.0
	if not death_anim.is_empty():
		play_anim(death_anim, 1.0)
		delay = 0.8
		if anim_player != null and anim_player.has_animation(death_anim):
			var anim: Animation = anim_player.get_animation(death_anim)
			if anim != null and anim.length > 0.0:
				delay = anim.length
	# A Captain stays until its blast went off.
	if blast_pending and data != null:
		delay = maxf(delay, data.explode_windup + 0.05)
	var tree := get_tree()
	if delay <= 0.0 or tree == null:
		queue_free()
		return
	var timer := tree.create_timer(delay)
	timer.timeout.connect(func():
		if is_instance_valid(self):
			queue_free()
	)
 
