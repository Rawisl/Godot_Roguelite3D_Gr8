class_name FrostNova
extends Node3D
## The cold the ice sword's last blow sends out round the commander. It runs outward as the crystals come up
## (FrostBurst), and every enemy whose hurt box it reaches is frozen for the weapon's freeze_duration seconds
## (Enemy.apply_freeze: bosses and units still under their stun cool-down are not) and stands in a block of ice
## until it thaws or dies. It does no damage; the blow itself hits what it always did.
## The numbers are WeaponData params: freeze_radius and freeze_duration.

const BLOCK := preload("res://art/vfx/frost_sword/ice_block.tscn")
## Seconds the cold takes to its rim at the plain attack speed.
const SPREAD_TIME := 0.45
## Blocks of ice at once; more frozen enemies than that only wear the ice over their body.
const MAX_BLOCKS := 24

## Metres above the ground an enemy may be touched.
@export var hit_height := 2.0

var _waves: Array[Wave] = []
var _blocks: Array[IceBlock] = []
var _circle := CylinderShape3D.new()
var _query: HitboxQuery


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_query = SkillGeometry.make_query(_circle, &"frost_nova")
	set_physics_process(false)


## Sends the cold out from a point. rate is the attack speed against the plain one.
func spread(from: Vector3, weapon: WeaponData, rate := 1.0) -> void:
	var wave := Wave.new()
	wave.middle = from
	wave.radius = weapon.get_param(&"freeze_radius")
	wave.freeze = weapon.get_param(&"freeze_duration")
	wave.time = SPREAD_TIME / maxf(rate, 0.1)
	if wave.radius <= 0.0 or wave.freeze <= 0.0:
		return
	_waves.append(wave)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	for wave in _waves:
		wave.age += delta
		_freeze(wave)
	_waves = _waves.filter(func(wave: Wave) -> bool: return wave.age < wave.time)
	if _waves.is_empty():
		set_physics_process(false)


func _freeze(wave: Wave) -> void:
	var world := get_world_3d()
	if world == null:
		return
	_circle.radius = maxf(wave.radius * minf(wave.age / wave.time, 1.0), 0.05)
	_circle.height = hit_height
	var found := _query.hit(world.direct_space_state, Transform3D(Basis.IDENTITY, wave.middle + Vector3.UP * hit_height * 0.5))
	for unit in SkillGeometry.damageable(found):
		var enemy := unit as Enemy
		if enemy == null or wave.reached.has(enemy.get_instance_id()):
			continue
		wave.reached[enemy.get_instance_id()] = true
		if enemy.apply_freeze(wave.freeze):
			_wrap(enemy)


func _wrap(enemy: Enemy) -> void:
	var block: IceBlock = null
	for each in _blocks:
		if each.holds(enemy):
			return
		if block == null and each.is_free():
			block = each
	if block == null:
		if _blocks.size() >= MAX_BLOCKS:
			return
		block = BLOCK.instantiate() as IceBlock
		add_child(block)
		_blocks.append(block)
	block.wrap(enemy)


## Enemies that stand in a block of ice now.
func block_count() -> int:
	return _blocks.filter(func(block: IceBlock) -> bool: return block.is_whole()).size()


class Wave:
	var middle: Vector3
	var radius := 0.0
	var freeze := 0.0
	var time := SPREAD_TIME
	var age := 0.0
	## Instance ids of the enemies it has passed.
	var reached: Dictionary[int, bool] = {}
