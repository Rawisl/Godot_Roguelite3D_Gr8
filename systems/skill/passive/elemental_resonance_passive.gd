class_name ElementalResonancePassive
extends PassiveEffect
## Elemental Resonance: when an enemy is hit by a physical skill and a magic skill within `window` game seconds
## of each other, it bursts: every enemy within `radius` takes `burst_damage` percent of the skill base damage
## as magic, raised like a skill's hit. The same enemy cannot burst again for `cooldown` seconds.

const MATERIAL := preload("res://art/materials/passive_resonance.tres")

## Per enemy (instance id): {physical, magic: game time of the last hit of that type (-INF none), rest_until}.
var _marks: Dictionary[int, Dictionary] = {}
var _time := 0.0


func on_hit_landed(target: Node3D, info: DamageInfo) -> void:
	if not info.is_skill or not is_instance_valid(target):
		return
	var key := target.get_instance_id()
	var mark: Dictionary = _marks.get(key, {"physical": -INF, "magic": -INF, "rest_until": -INF})
	var mine := "magic" if info.damage_type == Enums.DamageType.MAGIC else "physical"
	var other := "physical" if mine == "magic" else "magic"
	mark[mine] = _time
	_marks[key] = mark
	if _time < float(mark.rest_until) or _time - float(mark[other]) > value(&"window"):
		return
	mark.physical = -INF
	mark.magic = -INF
	mark.rest_until = _time + value(&"cooldown")
	burst(target, info.hit_direction)


## Bursts round target now. Returns the enemies hit.
func burst(target: Node3D, direction: Vector3) -> Array[Node3D]:
	var who := caster()
	if who == null:
		return []
	var info := skill_hit_info(value(&"burst_damage"), Enums.DamageType.MAGIC, direction)
	info.is_area = true
	var centre := target.global_position
	var radius := value(&"radius")
	var hit := hit_circle(centre, radius, info)
	PassiveFx.flash(who, centre + Vector3.UP * 1.0, radius * 0.5, MATERIAL)
	PassiveFx.ring(who, centre, radius, MATERIAL)
	EventBus.sfx_requested.emit(&"enemy_explode", centre, -1)
	return hit


func on_removed() -> void:
	_marks.clear()


func _physics_process(delta: float) -> void:
	_time += delta
	# Drop marks nobody can use any more, once a second.
	if fmod(_time, 1.0) >= delta:
		return
	var stale := value(&"window") + value(&"cooldown")
	for key in _marks.keys():
		var mark: Dictionary = _marks[key]
		if _time - maxf(float(mark.physical), float(mark.magic)) > stale and _time >= float(mark.rest_until):
			_marks.erase(key)
