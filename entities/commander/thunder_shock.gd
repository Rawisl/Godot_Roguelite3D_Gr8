class_name ThunderShock
extends Node3D
## The shock wave a blow of the lightning sword sends out (ThunderDragon, DragonSwings): a ring that runs outward over the
## ground from the commander. Every enemy within it takes one
## hit as the front comes past, bosses the same. From the ones furthest out it passes, a chain of lightning leaps on to
## the enemies beside them, like the one a swing of the sword opens. The hits do not push or stagger.
## The numbers are WeaponData params, those of a swing named shock_, of a blow brought down on the ground slam_ and of the
## greatsword's last heaven_, or twin_ for each of the two dragons of one: shock_radius (metres it runs out) and shock_damage_pct (its damage as a share of the Attack); and
## for all of them shock_chains (how many chains each wave opens).
## ThunderShockLook draws it.

## Seconds the front of a swing's takes to run out; a wider one goes as fast.
@export var run_time := 0.42
## Metres above the ground an enemy may be touched.
@export var hit_height := 3.0

var _age := 0.0
var _radius := 0.0
var _time := 0.42
var _raw := 0.0
var _weapon: WeaponData
var _caster: Node3D
## Enemies the front has not reached yet, the nearest first.
var _ahead: Array[Reached] = []
var _circle := CylinderShape3D.new()
var _query: HitboxQuery

@onready var _look := $Look as ThunderShockLook
@onready var _audio := $Sound as AudioStreamPlayer


class Reached:
	var enemy: Enemy
	var far := 0.0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_query = SkillGeometry.make_query(_circle, &"thunder_shock")
	set_physics_process(false)


## Sends one out from a place on the ground, for caster, whose sword is weapon; kind is that of its numbers.
func send(at: Vector3, weapon: WeaponData, caster: Node3D, kind := &"shock") -> void:
	# What the last one had not reached yet is hit now.
	_run_to(INF)
	_age = 0.0
	_radius = weapon.get_param(StringName(kind + "_radius"))
	_time = run_time * maxf(1.0, _radius / maxf(weapon.get_param(&"shock_radius"), 0.1))
	_raw = caster.get_sword_attack(weapon) * weapon.get_param(StringName(kind + "_damage_pct"))
	_weapon = weapon
	_caster = caster
	_find(at)
	set_physics_process(true)
	_look.send(at, _radius, _time)
	_audio.pitch_scale = float(_audio.get_meta(&"pitch", 1.0)) * randf_range(0.94, 1.06)
	if SkillActor.is_heard(caster):
		_audio.play()


## Share of the way the front has come after a share of its time: fast at first.
static func front_share(time: float) -> float:
	return 1.0 - pow(1.0 - clampf(time, 0.0, 1.0), 2.0)


## Seconds until the front of the wave sent last is far metres out.
func arrives(far: float) -> float:
	return _time * (1.0 - sqrt(1.0 - clampf(far / maxf(_radius, 0.1), 0.0, 1.0)))


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	_age += delta
	_run_to(front_share(_age / _time) * _radius)
	if _age >= _time:
		set_physics_process(false)


func _find(at: Vector3) -> void:
	var world := get_world_3d()
	# Another player's wave, shown here, reaches nobody.
	if world == null or _radius <= 0.0 or _raw <= 0.0 or SkillActor.is_shown_only(_caster):
		return
	_circle.radius = _radius
	_circle.height = hit_height
	for unit in SkillGeometry.damageable(_query.hit(world.direct_space_state, SkillGeometry.standing_transform(at, hit_height))):
		var enemy := unit as Enemy
		if enemy == null or not ThunderBolts.is_prey(enemy, _caster):
			continue
		var reached := Reached.new()
		reached.enemy = enemy
		reached.far = minf(sqrt(enemy.flat_hit_distance_sq(at)), _radius)
		_ahead.append(reached)
	_ahead.sort_custom(func(a: Reached, b: Reached) -> bool: return a.far < b.far)


func _run_to(front: float) -> void:
	while not _ahead.is_empty() and _ahead[0].far <= front:
		var enemy: Variant = _ahead.pop_front().enemy
		if not ThunderBolts.is_prey(enemy, _caster):
			continue
		var type := _weapon.damage_type
		var info := DamageInfo.outgoing(_raw, _caster.get_sword_dealt_mult(), type, _caster)
		info.is_weapon_effect = true
		info.is_area = true
		enemy.take_damage(info)
		if _ahead.size() < roundi(_weapon.get_param(&"shock_chains")) and is_instance_valid(enemy):
			_caster.open_chain(enemy, type, _weapon)
