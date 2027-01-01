class_name DemonHost
extends Node3D
## The units that fight for the commander while Ma Kiếm is in hand: its last blow calls some up out of the ground round
## the commander, and now and then a swing turns one of the enemy's. Each is a unit like any other with a HeroAlly on it.
## Who comes: ally_count units, elite_min to elite_max of them elites. Once a boss fell in this run, boss_chance is how
## often a boss comes instead, any kind that fell as likely as the others, with boss_units units, at most
## boss_elite_max of them elites. All of them are of kinds that were killed in this run (WaveManager): before the first
## kill nobody comes.
## The numbers are WeaponData params: those, ally_time (seconds one lasts), ally_damage_mult (its blows, over its
## kind's base damage at the wave's HP factor), and ally_blast_radius and ally_blast_mult (the blast it ends with: metres
## round it, and how many of its blows it is worth).

## Seconds between two that come up, and metres from the commander they do.
@export var one_every := 0.05
@export var ring := 2.7
## Metres ahead of the commander the boss comes up.
@export var boss_ahead := 3.4
## Who comes where no wave is running (the sword lab, a test).
## Paths, since the scene of a unit cannot be loaded while the commander's still is.
@export_file("*.tscn") var kinds_without_a_wave: Array[String] = []

var _waiting: Array[Dictionary] = []
## Those out there now, called up or turned.
var _out: Array[HeroAlly] = []
var _wait := 0.0
## The sword that called those who still wait.
var _weapon: WeaponData
var _rng := RandomNumberGenerator.new()
var _calls := 0
## What the other players of a co-op run are told of those out there.
var _shared := CoopHostShare.new()

@onready var _call := $Call as AudioStreamPlayer
@onready var _turned := $Turned as AudioStreamPlayer


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	set_physics_process(false)


## Calls them up round a place on the ground; way is the way the commander faces. False when nobody can come.
func call_up(from: Vector3, way: Vector3, weapon: WeaponData, caster: Node3D) -> bool:
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	var count := roundi(weapon.get_param(&"ally_count"))
	var strength: float = weapon.get_param(&"ally_damage_mult", 1.0) * caster.get_sword_power(weapon)
	if flat.is_zero_approx() or count <= 0 or weapon.get_param(&"ally_time") <= 0.0:
		return false
	_weapon = weapon
	_calls += 1
	var waves := _waves()
	_rng.seed = hash([waves.run_seed if waves != null else 0, "demon_host", _calls])
	var in_room: bool = caster.has_method(&"is_in_hazard_room") and caster.call(&"is_in_hazard_room")
	_waiting.clear()
	var with_boss := waves != null and waves.has_beaten_boss() and _rng.randf() < weapon.get_param(&"boss_chance")
	var boss := waves.make_beaten_boss(_rng, strength) if with_boss else null
	var elites := _rng.randi_range(roundi(weapon.get_param(&"elite_min")), roundi(weapon.get_param(&"elite_max")))
	if boss != null:
		count = roundi(weapon.get_param(&"boss_units"))
		elites = _rng.randi_range(0, roundi(weapon.get_param(&"boss_elite_max")))
		_wait_for(boss, from + flat * boss_ahead, flat, in_room)
	for i in count:
		var unit := _make_unit(waves, i < elites, strength)
		if unit == null:
			continue
		# With the boss ahead the rest stand behind it, half a ring round the commander; else a whole ring.
		var turn := TAU * (i + 0.5) / count if boss == null else PI * (0.5 + (i + 0.5) / count)
		var out := flat.rotated(Vector3.UP, turn)
		_wait_for(unit, from + out * ring, flat, in_room)
	if _waiting.is_empty():
		return false
	_wait = 0.0
	_call.play()
	set_physics_process(true)
	return true


## One of the enemy's, cut by the sword, changes sides. power is the sword's share of its damage in this run.
func turn(enemy: Enemy, weapon: WeaponData, power := 1.0) -> void:
	var ally := HeroAlly.turn(enemy, weapon.get_param(&"ally_time"), weapon.get_param(&"ally_damage_mult", 1.0) * power)
	if ally != null:
		_take_in(ally, weapon)
		set_physics_process(true)
		_turned.pitch_scale = randf_range(0.95, 1.05)
		_turned.play()


func _exit_tree() -> void:
	for one in _waiting:
		(one["unit"] as Enemy).free()
	_waiting.clear()


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time.
func tick(delta: float) -> void:
	if _is_commander_gone():
		_melt_all()
		return
	_wait -= delta
	while _wait <= 0.0 and not _waiting.is_empty():
		_wait += one_every
		var one: Dictionary = _waiting.pop_front()
		var ally := HeroAlly.call_up(one["unit"], _field(), one["at"], one["yaw"], _weapon.get_param(&"ally_time"))
		_take_in(ally, _weapon)
		if CoopMode.is_client():
			_shared.came(ally)
	var many := _out.size()
	_out = _out.filter(_is_out)
	if _out.size() != many:
		_tell()
	if CoopMode.is_client():
		_shared.tick(delta)
	if _waiting.is_empty() and _out.is_empty():
		set_physics_process(false)


func _take_in(ally: HeroAlly, weapon: WeaponData) -> void:
	ally.arm(weapon.get_param(&"ally_blast_radius"), weapon.get_param(&"ally_blast_mult"))
	_out.append(ally)
	_tell()


## In a co-op run its units go with a commander that falls or goes into the quarter. Alone they stay.
func _is_commander_gone() -> bool:
	if not CoopMode.is_client():
		return false
	var commander := get_parent()
	return commander.get(&"is_dead") == true or (commander.has_method(&"is_in_town") and commander.call(&"is_in_town") == true)


## Those out there melt, those that have not come up yet never do.
func _melt_all() -> void:
	for ally: Variant in _out:
		if _is_out(ally):
			(ally as HeroAlly).melt()
	_out.clear()
	for one in _waiting:
		(one["unit"] as Enemy).free()
	_waiting.clear()
	set_physics_process(false)
	_tell()


static func _is_out(ally: Variant) -> bool:
	return is_instance_valid(ally) and not (ally as HeroAlly).is_queued_for_deletion() and is_instance_valid(ally.unit) and not ally.unit.is_dead


## Says how many there are and how long the last of them stays.
func _tell() -> void:
	var seconds := 0.0
	var total := 0.0
	var count := 0
	for ally: Variant in _out:
		if _is_out(ally):
			count += 1
			seconds = maxf(seconds, ally.left)
			total = maxf(total, ally.seconds)
	EventBus.sword_call_changed.emit(&"ALLIES", &"OUT" if count > 0 else &"GONE", seconds, total, count)


func _wait_for(unit: Enemy, at: Vector3, way: Vector3, in_room: bool) -> void:
	unit.in_hazard_room = in_room
	_waiting.append({"unit": unit, "at": _on_floor(at, unit), "yaw": atan2(way.x, way.z)})


func _make_unit(waves: WaveManager, elite: bool, strength: float) -> Enemy:
	if waves != null:
		return waves.make_ally_unit(_rng, elite, strength)
	if kinds_without_a_wave.is_empty():
		return null
	var kind := load(kinds_without_a_wave[_rng.randi_range(0, kinds_without_a_wave.size() - 1)]) as PackedScene
	var unit := kind.instantiate() as Enemy
	unit.is_ally = true
	unit.set_ally_damage(strength)
	if elite:
		unit.make_elite(1.5)
	return unit


func _waves() -> WaveManager:
	return get_tree().get_first_node_in_group(&"wave_manager") as WaveManager


## Where units stand: beside the enemy's.
func _field() -> Node:
	var field := get_tree().get_first_node_in_group(&"enemy_container")
	if field != null:
		return field
	var waves := _waves()
	if waves != null and is_instance_valid(waves.enemy_container):
		return waves.enemy_container
	return get_parent().get_parent()


## The nearest ground one can walk on, at the commander's height; the spot itself where no map says.
func _on_floor(at: Vector3, unit: Enemy) -> Vector3:
	var map := get_world_3d().navigation_map
	if unit.in_hazard_room or NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_regions(map).is_empty():
		return at
	var near := NavigationServer3D.map_get_closest_point(map, at)
	return near if near.distance_to(at) < ring * 2.0 else at
