class_name ThunderBolts
extends Node3D
## The bolts the lightning sword's last blow calls down round the commander: they strike on a wide ring, spread
## evenly, and each of them turns aside to an enemy that stands near its place. As they land, every enemy whose
## hurt box a bolt touches takes one hit, however many bolts touch it. The hits do not push, stagger or start a
## chain. The looks are ThunderStrike.
## The numbers are WeaponData params: bolt_count, bolt_area (metres from the commander the bolts strike within),
## bolt_radius (metres round its foot a bolt hurts) and bolt_damage_pct (share of the sword's base damage).

## Seconds from the blow to the hits: the bolts are on the ground by then (thunder_sword_column.gdshader).
const LAND_TIME := 0.06
## Share of bolt_area the ring lies at, so a bolt may turn aside outward too.
const RING := 0.78
## Furthest a bolt turns aside to an enemy, in metres.
const PULL := 1.5

## Metres above the ground an enemy may be touched.
@export var hit_height := 2.0

var _due: Array[Volley] = []
var _circle := CylinderShape3D.new()
var _query: HitboxQuery


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_query = SkillGeometry.make_query(_circle, &"thunder_bolts")
	set_physics_process(false)


## Calls the bolts down round a point, the first of them straight along way, and returns where they strike.
func call_down(from: Vector3, way: Vector3, weapon: WeaponData, raw: float, dealt_mult: float,
		damage_type: Enums.DamageType) -> PackedVector3Array:
	var volley := Volley.new()
	var area := weapon.get_param(&"bolt_area")
	volley.feet = _aim(from, way, roundi(weapon.get_param(&"bolt_count")), area)
	volley.radius = weapon.get_param(&"bolt_radius")
	volley.raw = raw * weapon.get_param(&"bolt_damage_pct")
	volley.dealt_mult = dealt_mult
	volley.damage_type = damage_type
	if volley.raw > 0.0 and volley.radius > 0.0:
		_due.append(volley)
		set_physics_process(true)
	return volley.feet


## Places on the ring, each moved to the nearest enemy within PULL that no other bolt has taken.
func _aim(from: Vector3, way: Vector3, count: int, area: float) -> PackedVector3Array:
	var feet := PackedVector3Array()
	var ahead := Vector3(way.x, 0.0, way.z).normalized()
	if ahead.is_zero_approx():
		ahead = Vector3.FORWARD
	var near := _within(from, area)
	for i in count:
		var foot := from + ahead.rotated(Vector3.UP, TAU * i / count) * area * RING
		var pick: Node3D = null
		var best := PULL
		for enemy in near:
			var off := Vector2(enemy.global_position.x - foot.x, enemy.global_position.z - foot.z).length()
			if off < best:
				best = off
				pick = enemy
		if pick != null:
			near.erase(pick)
			foot = Vector3(pick.global_position.x, from.y, pick.global_position.z)
		feet.append(foot)
	return feet


func _within(at: Vector3, radius: float) -> Array[Node3D]:
	var world := get_world_3d()
	if world == null or radius <= 0.0:
		return []
	_circle.radius = radius
	_circle.height = hit_height
	var found := _query.hit(world.direct_space_state, Transform3D(Basis.IDENTITY, at + Vector3.UP * hit_height * 0.5))
	return SkillGeometry.damageable(found)


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	for volley in _due:
		volley.age += delta
		if volley.age >= LAND_TIME:
			_land(volley)
	_due = _due.filter(func(volley: Volley) -> bool: return volley.age < LAND_TIME)
	if _due.is_empty():
		set_physics_process(false)


func _land(volley: Volley) -> void:
	var struck: Dictionary[Node3D, bool] = {}
	for foot in volley.feet:
		for enemy in _within(foot, volley.radius):
			if struck.has(enemy):
				continue
			struck[enemy] = true
			var info := DamageInfo.outgoing(volley.raw, volley.dealt_mult, volley.damage_type, get_parent())
			info.is_weapon_effect = true
			info.is_area = true
			enemy.call(&"take_damage", info)


class Volley:
	var feet := PackedVector3Array()
	var radius := 0.0
	var raw := 0.0
	var dealt_mult := 1.0
	var damage_type := Enums.DamageType.MAGIC
	var age := 0.0
