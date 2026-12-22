class_name AftershockPassive
extends PassiveEffect
## Aftershock: a plain swing that hits `min_targets` enemies or more shakes the ground round the commander:
## every enemy within `radius` takes `burst_damage` percent of a sword hit and is pushed `push` metres away.
## Then it rests for `cooldown` game seconds.

const MATERIAL := preload("res://art/materials/passive_burst.tres")

var _rest := 0.0


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	if _rest > 0.0 or targets.size() < int(value(&"min_targets")):
		return
	blast()


## Shakes the ground round the commander now. Returns the enemies hit.
func blast() -> Array[Node3D]:
	var who := caster()
	if who == null:
		return []
	_rest = value(&"cooldown")
	var info := sword_hit_info(value(&"burst_damage"), Vector3.ZERO)
	info.is_area = true
	var radius := value(&"radius")
	var hit := hit_circle(who.global_position, radius, info)
	var push := value(&"push")
	for enemy in hit:
		var away := enemy.global_position - who.global_position
		away.y = 0.0
		if is_instance_valid(enemy) and enemy.has_method(&"apply_displacement") and not away.is_zero_approx():
			enemy.call(&"apply_displacement", away.normalized(), push)
	PassiveFx.ring(who, who.global_position, radius, MATERIAL)
	EventBus.sfx_requested.emit(&"plank_impact", who.global_position, -1)
	return hit


func _physics_process(delta: float) -> void:
	_rest = maxf(0.0, _rest - delta)
