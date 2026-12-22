class_name FrostEdgePassive
extends PassiveEffect
## Frost Edge: each plain swing that hits an enemy adds a layer of cold to it (`slow` slower per layer, for
## `slow_time` game seconds from the last layer). At `stacks` layers the enemy freezes for `freeze` seconds,
## loses its layers and cannot freeze again from this card for `cooldown` seconds.

const MATERIAL := preload("res://art/materials/passive_frost.tres")
const FLASH_RADIUS := 1.1

## Per enemy (instance id): {layers, left (seconds the layers stay), rest (seconds before it may freeze again)}.
var _cold: Dictionary[int, Dictionary] = {}


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	for target in targets:
		if is_instance_valid(target) and target is Node3D:
			chill(target)


## Adds one layer to target. Returns true when that froze it.
func chill(target: Node3D) -> bool:
	if target.get("is_dead") == true:
		return false
	var key := target.get_instance_id()
	var entry: Dictionary = _cold.get(key, {"layers": 0, "left": 0.0, "rest": 0.0})
	entry.left = value(&"slow_time")
	if float(entry.rest) > 0.0:
		_cold[key] = entry
		return false
	entry.layers = int(entry.layers) + 1
	_cold[key] = entry
	if int(entry.layers) < int(value(&"stacks")):
		if target.has_method(&"apply_slow"):
			target.call(&"apply_slow", value(&"slow") * int(entry.layers), value(&"slow_time"), -1, data.id)
		return false
	entry.layers = 0
	entry.rest = value(&"cooldown")
	var frozen := target.has_method(&"apply_freeze") and bool(target.call(&"apply_freeze", value(&"freeze")))
	PassiveFx.flash(caster(), target.global_position + Vector3.UP * 1.0, FLASH_RADIUS, MATERIAL)
	return frozen


## Cold layers on target now.
func layers_of(target: Node3D) -> int:
	return int(_cold.get(target.get_instance_id(), {}).get("layers", 0))


func on_removed() -> void:
	_cold.clear()


func _physics_process(delta: float) -> void:
	for key in _cold.keys():
		var entry: Dictionary = _cold[key]
		entry.left = float(entry.left) - delta
		entry.rest = maxf(0.0, float(entry.rest) - delta)
		if float(entry.left) <= 0.0:
			entry.layers = 0
			if float(entry.rest) <= 0.0:
				_cold.erase(key)
