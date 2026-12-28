## Used by path, like the rest of the map.
extends "res://levels/cave/enemies/cave_enemy.gd"
## Base of the Inferno monsters: the cave's skill machine, with clips timed by the skill and the
## sounds and effects of this map.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const Blow := preload("res://levels/inferno/enemies/blow_fx.gd")
## Metres between the thuds of a heavy walker.
const STRIDE := 1.5

## Sound of its own blow, over the swing every unit makes.
@export var attack_sfx: StringName = &""
## Sound as it dies.
@export var death_sfx: StringName = &"inf_die_small"
## Colour of what flies off it as it dies.
@export var death_color := Color(1.0, 0.45, 0.1)
## A heavy one thuds and raises dust as it walks.
@export var heavy := false

## Metres from the spot it was called to at which a unit has come, and the seconds the call lasts:
## until then Battle Cry does not take it back.
const CALLED_NEAR := 2.5
const CALL_LASTS := 4.0
## Seconds a player takes to answer a warning.
const REACTION := 0.25

var _walked := 0.0
var _called_to := Vector3.ZERO
var _called_left := 0.0
var _answering := false
## Its plain blow is aimed where a running commander is about to be. The blow reaches no further for it.
var leads := false


func _ready() -> void:
	super()
	health.died.connect(_on_slain)


func _physics_process(delta: float) -> void:
	super(delta)
	if not heavy or is_dead:
		return
	_walked += Vector2(velocity.x, velocity.z).length() * delta
	if _walked >= STRIDE:
		_walked = 0.0
		sfx(&"inf_step_heavy")
		Fx.dust(holder(), global_position, 0.9, 5)


func _update_state(delta: float) -> void:
	_called_left = maxf(0.0, _called_left - delta)
	if _answering and skill == &"":
		if _called_left <= 0.0 or not _is_free_to_act() or flat_distance(_called_to) <= CALLED_NEAR:
			_answering = false
			_find_best_target()
		else:
			walk_to(_called_to)
			keep_clip(&"walk")
			holding_ground = true
			return
	super(delta)


## Called by an elite wolf's howl: a taunt, the commander's or a decoy's, lets go of it and it comes to
## spot. False when it was not taunted.
func answer_howl(spot: Vector3) -> bool:
	if not taunted_by_player or is_dead or is_boss():
		return false
	_clear_taunt_flags()
	taunt_timer = 0.0
	provoked_by_player = false
	provoked_timer = 0.0
	hero_mode = HeroMode.OPEN
	hero_chase_left = 0.0
	_called_to = spot
	_called_left = CALL_LASTS
	_answering = true
	if skill == &"" and current_state != Enums.EnemyState.STAGGER:
		change_state(Enums.EnemyState.ADVANCE)
	return true


func apply_commander_taunt(commander_node: Node3D, duration: float) -> void:
	if _called_left <= 0.0:
		super(commander_node, duration)


func _send_swing_telegraph(windup: float) -> void:
	if leads and _is_hero(current_target):
		face(lead_hero())
	super(windup)


func _execute_melee_strike() -> void:
	var target: Node3D = current_target
	var struck := target != null and is_instance_valid(target) and _is_target_valid(target)
	var before := _health_left(target) if struck else 0
	super()
	if attack_sfx != &"":
		sfx(attack_sfx)
	if not struck or not is_instance_valid(target):
		return
	var at_hero := _is_hero(target)
	if Blow.swing(self, at_hero) and _health_left(target) < before:
		Blow.impact(self, target if at_hero else null)


## Every skill that lands on the commander sparks on it.
func strike_hero(centre: Vector3, radius: float, damage_mult: float, knockback: float) -> bool:
	var target := hero()
	var landed := super(centre, radius, damage_mult, knockback)
	if landed:
		Blow.impact(self, target)
	return landed


static func _health_left(target: Node) -> int:
	var whole := target.get(&"health") as HealthComponent
	return whole.hp if whole != null else 0


func _on_slain() -> void:
	if is_reviving:
		return
	sfx(death_sfx)
	Fx.embers(holder(), global_position + Vector3.UP * 0.8, 14, 4.0, death_color)


func holder() -> Node:
	return get_parent()


func look() -> Node3D:
	return get_node_or_null(^"Model/Look") as Node3D


func sfx(id: StringName, at := Vector3.INF) -> void:
	EventBus.sfx_requested.emit(id, at if at.is_finite() else global_position, -1)


## Plays clip from its start, to take seconds (0: at its own pace).
func play_timed(clip: StringName, seconds := 0.0) -> void:
	if anim_player == null or not anim_player.has_animation(clip):
		return
	var speed := 1.0
	if seconds > 0.0:
		speed = anim_player.get_animation(clip).length / seconds
	play_anim(clip, speed)
	anim_player.seek(0.0, true)


## A point metres ahead and height up.
func ahead(metres: float, height := 0.0) -> Vector3:
	return global_position + Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * metres + Vector3.UP * height


func hero() -> Node3D:
	return _get_valid_commander()


## Where the commander will have walked to before a warning given now can be answered. A blow locked there, wider than
## they can walk in the time it leaves, is escaped only by a dash.
func lead_hero() -> Vector3:
	var prey := hero() as CharacterBody3D
	if prey == null:
		return ahead(4.0)
	var walk: float = prey.call(&"get_move_speed") if prey.has_method(&"get_move_speed") else 6.0
	return prey.global_position + Vector3(prey.velocity.x, 0.0, prey.velocity.z).limit_length(walk) * REACTION


func fortress() -> Node3D:
	return get_tree().get_first_node_in_group(&"fortress") as Node3D


## An ordinary unit of this one's kind beside an elite, of the running wave and counted for it, fighting
## at once; its own skill waits rest seconds. It pays nothing, or the elite would be a mine of gold. In
## the tree from the end of the frame: an elite may call it as it dies.
func call_up(at: Vector3, rest: float) -> Enemy:
	var other := (load(scene_file_path) as PackedScene).instantiate() as Enemy
	other.reward_scale = Vector4.ZERO
	other.lane_path = lane_path
	other.in_hazard_room = in_hazard_room
	other.rotation.y = rotation.y
	var spot := at
	if _has_navmesh():
		spot = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, at)
	other.position = Vector3(spot.x, global_position.y, spot.z)
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	if in_hazard_room:
		waves = null
	if waves != null:
		waves.apply_wave_scale_to(other, maxi(1, spawn_wave))
	else:
		# With no spawner to ask, an elite's own scale less what made it an elite.
		var cfg := scale_config if scale_config != null else DEFAULT_SCALE_CONFIG
		other.apply_wave_scale(wave_hp_mult / cfg.elite_hp_mult, wave_dmg_mult / cfg.elite_damage_mult, wave_speed_mult,
				spawn_wave, scale_config)
	other.spawn_grace = false
	other.is_in_spawn_zone = false
	other.skill_cooldown = rest
	other.change_state(Enums.EnemyState.ADVANCE)
	if waves != null:
		waves.register_wave_unit(other)
		EventBus.enemy_count_changed.emit(waves.enemies_alive, waves.spawn_queue.size(), waves.total_wave_enemies)
	other.ready.connect(func() -> void: EventBus.enemy_spawned.emit(other), CONNECT_ONE_SHOT)
	holder().add_child.call_deferred(other)
	Fx.dust(holder(), other.position + Vector3.UP * 0.5, 1.4, 14, Fx.ASH)
	return other


## How far along way, up to reach, before something that stands is in the way, and what it is. From this
## unit, or from start.
func clear_run(way: Vector3, reach: float, start := Vector3.INF) -> Array:
	var from := (start if start.is_finite() else global_position) + Vector3.UP * 0.7
	var query := PhysicsRayQueryParameters3D.create(from, from + way * reach, collision_mask)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return [reach, null]
	return [from.distance_to(hit.position), hit.collider]


## Living enemies of this map within radius, not this one.
func others_within(radius: float) -> Array[Enemy]:
	var found: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var other := node as Enemy
		if other != null and other != self and not other.is_dead and other.in_hazard_room == in_hazard_room \
				and flat_distance(other.global_position) <= radius:
			found.append(other)
	return found


## Hurts the commander for damage_mult of this unit's blow, wherever it stands. False on a miss.
func hurt_hero(damage_mult: float, knockback := 0.0) -> bool:
	var target := hero()
	if target == null:
		return false
	return strike_hero(target.global_position, 1.0, damage_mult, knockback)
