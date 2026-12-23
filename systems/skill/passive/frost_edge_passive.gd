class_name FrostEdgePassive
extends PassiveEffect
## Frost Edge: each plain swing that hits an enemy adds a layer of cold to it; the layers last `layer_time` game
## seconds from the last one and do not slow it (the Frost sword does that). At `stacks` layers the enemy freezes
## for `freeze` seconds,
## loses its layers and cannot freeze again from this card for `cooldown` seconds. While the card is held the
## blade keeps a faint icy glow and each swing leaves an icy trail; an enemy shows one crystal per layer out of
## the layers it needs, and they flash together when it freezes.

## The swing's icy trail stays this long after the blade lands.
const BLADE_AFTER := 0.15
## The faint icy glow kept on the blade, and its place among the cards' lasting glows.
const AURA_STRENGTH := 0.35
const AURA_PRIORITY := 20

## Per enemy (instance id): {target, layers, left (seconds the layers stay), rest (seconds before it may freeze again)}.
var _cold: Dictionary[int, Dictionary] = {}


func on_level_changed() -> void:
	var look := fx()
	if look != null:
		look.set_aura_source(data.id, look.frost_color, AURA_STRENGTH, AURA_PRIORITY)


func on_swing_started(swing: Dictionary) -> void:
	var look := fx()
	if look != null:
		look.request_swing(look.frost_color, 0.7, 20, 0.0, float(swing.get("strike_in", 0.0)) + BLADE_AFTER)


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	for target in targets:
		if is_instance_valid(target) and target is Node3D:
			chill(target)


## Adds one layer to target. Returns true when that froze it.
func chill(target: Node3D) -> bool:
	if target.get("is_dead") == true:
		return false
	var key := target.get_instance_id()
	var entry: Dictionary = _cold.get(key, {"target": target, "layers": 0, "left": 0.0, "rest": 0.0})
	entry.left = value(&"layer_time")
	if float(entry.rest) > 0.0:
		_cold[key] = entry
		return false
	entry.layers = int(entry.layers) + 1
	_cold[key] = entry
	var look := fx()
	if int(entry.layers) < int(value(&"stacks")):
		if look != null:
			look.frost_layer(target, int(entry.layers), int(value(&"stacks")))
		return false
	entry.layers = 0
	entry.rest = value(&"cooldown")
	var frozen := target.has_method(&"apply_freeze") and bool(target.call(&"apply_freeze", value(&"freeze")))
	if look != null:
		look.frost_freeze(target)
		EventBus.sfx_requested.emit(&"sword_hit_armor", target.global_position, -1)
	return frozen


## Cold layers on target now.
func layers_of(target: Node3D) -> int:
	return int(_cold.get(target.get_instance_id(), {}).get("layers", 0))


func on_removed() -> void:
	var look := fx()
	if look != null:
		look.clear_aura_source(data.id)
		for entry: Dictionary in _cold.values():
			var target = entry.get("target")
			if is_instance_valid(target):
				look.frost_clear(target)
	_cold.clear()


func _physics_process(delta: float) -> void:
	for key in _cold.keys():
		var entry: Dictionary = _cold[key]
		entry.left = float(entry.left) - delta
		entry.rest = maxf(0.0, float(entry.rest) - delta)
		if float(entry.left) <= 0.0:
			var target = entry.get("target")
			if int(entry.layers) > 0 and fx() != null and is_instance_valid(target):
				fx().frost_clear(target)
			entry.layers = 0
			if float(entry.rest) <= 0.0:
				_cold.erase(key)
