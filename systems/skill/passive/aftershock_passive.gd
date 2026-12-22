class_name AftershockPassive
extends PassiveEffect
## Aftershock: a plain swing that hits `min_targets` enemies or more shakes the ground where it cut, at the
## middle of the enemies it hit: every enemy within `radius` of that point takes `burst_damage` percent of a
## sword hit and is pushed `push` metres away from it. Then it rests for `cooldown` game seconds.

const MATERIAL := preload("res://art/materials/passive_burst.tres")

var _rest := 0.0


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	if _rest > 0.0 or targets.size() < int(value(&"min_targets")):
		return
	blast(slash_point(targets))


## The middle of the enemies a swing hit, on the commander's ground height: where the blade cut.
func slash_point(targets: Array) -> Vector3:
	var who := caster()
	var sum := Vector3.ZERO
	var count := 0
	for target in targets:
		if is_instance_valid(target) and target is Node3D:
			sum += (target as Node3D).global_position
			count += 1
	if who == null:
		return sum / maxi(count, 1)
	if count == 0:
		return who.global_position
	var point := sum / count
	point.y = who.global_position.y
	return point


## Shakes the ground round centre now. Returns the enemies hit.
func blast(centre: Vector3) -> Array[Node3D]:
	var who := caster()
	if who == null:
		return []
	_rest = value(&"cooldown")
	var info := sword_hit_info(value(&"burst_damage"), Vector3.ZERO)
	info.is_area = true
	var radius := value(&"radius")
	var hit := hit_circle(centre, radius, info)
	var push := value(&"push")
	for enemy in hit:
		var away := enemy.global_position - centre
		away.y = 0.0
		if is_instance_valid(enemy) and enemy.has_method(&"apply_displacement") and not away.is_zero_approx():
			enemy.call(&"apply_displacement", away.normalized(), push)
	PassiveFx.ring(who, centre, radius, MATERIAL)
	EventBus.sfx_requested.emit(&"plank_impact", centre, -1)
	return hit


func _physics_process(delta: float) -> void:
	_rest = maxf(0.0, _rest - delta)
