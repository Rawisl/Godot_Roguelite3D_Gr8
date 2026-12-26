class_name FrostNova
extends Node3D
## The cold the ice sword's last blow sends out round the commander. It runs outward as the crystals come up
## (FrostBurst), and every enemy whose hurt box it reaches is frozen for the weapon's freeze_duration seconds
## (Enemy.apply_freeze_from: bosses are not, nor units this cold froze a moment ago; the cool-down of any other freeze or
## stun does not count) and stands in a block of ice
## until it thaws or dies. The ground it ran over stays iced for floor_duration seconds more and slows whatever stands
## on it, a boss too, the way a hit of the sword does. It does no damage; the blow itself hits what it always did.
## The numbers are WeaponData params: freeze_radius, freeze_duration, floor_duration, and the sword's frost_slow_pct and
## frost_duration.

## Seconds the cold takes to its rim at the plain attack speed.
const SPREAD_TIME := 0.45
## Seconds from one time the ice slows what is on it to the next.
const BEAT := 0.25
## Its name for the freeze cool-down of an enemy.
const FREEZE_SOURCE := &"frost_nova"

## Metres above the ground an enemy may be touched.
@export var hit_height := 2.0

var _waves: Array[Wave] = []
var _blocks := IceBlocks.new()
var _circle := CylinderShape3D.new()
var _query: HitboxQuery


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_query = SkillGeometry.make_query(_circle, &"frost_nova")
	add_child(_blocks)
	set_physics_process(false)


## Sends the cold out from a point. rate is the attack speed against the plain one; damage_type is what the sword's hits
## are, which an enemy may resist (Enums.DamageType).
func spread(from: Vector3, weapon: WeaponData, rate := 1.0, damage_type := -1) -> void:
	var wave := Wave.new()
	wave.middle = from
	wave.radius = weapon.get_param(&"freeze_radius")
	wave.freeze = weapon.get_param(&"freeze_duration")
	wave.time = SPREAD_TIME / maxf(rate, 0.1)
	wave.stays = weapon.get_param(&"floor_duration")
	wave.slow = weapon.get_param(&"frost_slow_pct")
	wave.slow_time = weapon.get_param(&"frost_duration")
	wave.damage_type = damage_type
	if wave.radius <= 0.0 or wave.freeze <= 0.0:
		return
	_waves.append(wave)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	for wave in _waves:
		var spreads := wave.age < wave.time
		wave.age += delta
		wave.beat_left -= delta
		var slows := wave.beat_left <= 0.0
		if slows:
			wave.beat_left += BEAT
		if spreads or slows:
			_chill(wave, spreads, slows)
	_waves = _waves.filter(func(wave: Wave) -> bool: return wave.age < wave.time + wave.stays)
	if _waves.is_empty():
		set_physics_process(false)


## Freezes what the cold has only now reached, slows what is on the ice.
func _chill(wave: Wave, freezes: bool, slows: bool) -> void:
	var world := get_world_3d()
	if world == null:
		return
	_circle.radius = maxf(wave.radius * minf(wave.age / wave.time, 1.0), 0.05)
	_circle.height = hit_height
	var found := _query.hit(world.direct_space_state, Transform3D(Basis.IDENTITY, wave.middle + Vector3.UP * hit_height * 0.5))
	for unit in SkillGeometry.damageable(found):
		var enemy := unit as Enemy
		if enemy == null:
			continue
		if slows:
			enemy.apply_slow(wave.slow, wave.slow_time, wave.damage_type, &"frost_sword")
		if not freezes or wave.reached.has(enemy.get_instance_id()):
			continue
		wave.reached[enemy.get_instance_id()] = true
		if enemy.apply_freeze_from(FREEZE_SOURCE, wave.freeze):
			_blocks.wrap(enemy)


## Patches of iced ground there are now.
func floor_count() -> int:
	return _waves.size()


## Enemies that stand in a block of ice now.
func block_count() -> int:
	return _blocks.count()


class Wave:
	var middle: Vector3
	var radius := 0.0
	var freeze := 0.0
	var time := SPREAD_TIME
	var age := 0.0
	## Seconds the ice stays once it has reached its rim, and until it next slows what is on it.
	var stays := 0.0
	var beat_left := 0.0
	var slow := 0.0
	var slow_time := 0.0
	var damage_type := -1
	## Instance ids of the enemies it has passed.
	var reached: Dictionary[int, bool] = {}
