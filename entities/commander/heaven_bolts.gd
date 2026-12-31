class_name HeavenBolts
extends ThunderBolts
## The great bolts that fall out of the storm after the lightning greatsword's second last blow within one of its times
## (DragonSwings), one after another. Each goes for the enemy that the fewest of them fell on yet, the nearest first, and hurts
## everybody round its foot; when there is nobody within reach it strikes the open ground. An enemy that several of them reach is
## hurt by each.
## The numbers are WeaponData params: storm_bolts (how many), storm_bolt_radius (metres round its foot one hurts),
## storm_bolt_damage_pct (its damage as a share of the Attack), and heaven_radius (metres from the blow they fall in).

## Seconds from the blow to the first, and between two of them.
@export var first_after := 0.14
@export var every := 0.09
## Metres beside the enemy it is meant for one strikes at the most, so those for the same one do not fall into each other.
@export var astray := 1.3

var _middle := Vector3.ZERO
var _weapon: WeaponData
var _caster: Node3D
var _left := 0
var _fallen := 0
var _next := 0.0
## Instance id of an enemy -> how many were meant for it.
var _meant := {}


## They fall round that place on the ground, for caster, whose sword is weapon.
func rain(middle: Vector3, weapon: WeaponData, caster: Node3D) -> void:
	_middle = middle
	_weapon = weapon
	_caster = caster
	_left = roundi(weapon.get_param(&"storm_bolts"))
	_fallen = 0
	_next = first_after
	_meant = {}
	set_physics_process(_left > 0)


## Seconds from the blow until the last one falls.
func lasts(weapon: WeaponData) -> float:
	return first_after + every * maxf(weapon.get_param(&"storm_bolts") - 1.0, 0.0)


func tick(delta: float) -> void:
	_next -= delta
	while _left > 0 and _next <= 0.0 and is_instance_valid(_caster):
		_left -= 1
		_next += every
		call_down(_aim(), _weapon.get_param(&"storm_bolt_radius"), _caster.get_sword_attack(_weapon) * _weapon.get_param(&"storm_bolt_damage_pct"),
				_caster.get_sword_dealt_mult(), _weapon.damage_type, _caster)
		_fallen += 1
	super(delta)
	if _left > 0 and is_instance_valid(_caster):
		set_physics_process(true)


## The place on the ground the next one strikes.
func _aim() -> Vector3:
	var reach := _weapon.get_param(&"heaven_radius")
	var best: Enemy = null
	var best_rank := Vector2(INF, INF)
	for node in get_tree().get_nodes_in_group(&"enemy"):
		if not is_prey(node, _caster):
			continue
		var enemy := node as Enemy
		var rank := Vector2(_meant.get(enemy.get_instance_id(), 0), sqrt(enemy.flat_hit_distance_sq(_middle)))
		if rank.y <= reach and rank < best_rank:
			best = enemy
			best_rank = rank
	# Round and round, further out each time.
	var way := Vector3.BACK.rotated(Vector3.UP, _fallen * 2.39996)
	if best == null:
		return _middle + way * reach * 0.75 * sqrt((_fallen + 0.5) / maxf(_weapon.get_param(&"storm_bolts"), 1.0))
	_meant[best.get_instance_id()] = int(best_rank.x) + 1
	var at := best.global_position
	if best.is_boss():
		at = best.get_flat_hit_point(_middle)
		at.y = best.global_position.y
	return at + way * astray * minf(best_rank.x, 1.0)
