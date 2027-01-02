class_name FrostEdgePassive
extends PassiveEffect
## Frost Circle, the answer to units that throw themselves at the commander. Each plain swing adds a layer of cold to
## every enemy it hits (kept `layer_time` seconds from the last one); at `stacks` layers the enemy freezes `freeze`
## seconds and takes `wound` more damage meanwhile, once every `cooldown` seconds. `shards` pieces of ice turn round the
## commander: an enemy that charges, pounces, leaps or blows itself up within `guard_radius` is struck by one, frozen
## in the middle of its lunge, which is lost. A shard grows back after `shard_time` seconds.
## Looks: the shards sail round the commander and point at who comes in, a thin ring of frost lies on the floor at that radius, a crystal
## turns round an enemy per layer and ice stands up round the feet of a frozen one (PassiveShards).

const BLADE_AFTER := 0.15
const AURA_STRENGTH := 0.35
const AURA_PRIORITY := 20
const RING := preload("res://art/materials/passive_frost_ring.tres")
## Seconds between two looks for lunges.
const LOOK_INTERVAL := 0.1

## Per enemy (instance id): {target, layers, left (seconds the layers stay), rest (seconds before it may freeze again)}.
var _cold: Dictionary[int, Dictionary] = {}
var shards := 0
var _grow_left := 0.0
var _look_left := 0.0


func pack_state() -> Array[int]:
	return [shards]


func follow_state(state: Array) -> void:
	shards = state[0]
	_show()


func on_copy_hit(unit: Node3D) -> void:
	chill(unit)


func on_level_changed() -> void:
	shards = int(value(&"shards"))
	var look := fx()
	if look != null:
		look.set_aura_source(data.id, look.frost_color, AURA_STRENGTH, AURA_PRIORITY)
		look.props.floor_ring(data.id, value(&"guard_radius"), RING)
	_show()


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
	_cold[key] = entry
	if float(entry.rest) > 0.0:
		return false
	var stacks := int(value(&"stacks"))
	entry.layers = int(entry.layers) + 1
	# A copy stops short of the last layer: it freezes when the owner's card says so.
	if is_copy():
		entry.layers = mini(int(entry.layers), stacks - 1)
	if int(entry.layers) < stacks:
		if fx() != null:
			fx().frost_layer(target, int(entry.layers))
		return false
	var holds := target.has_method(&"apply_freeze") and bool(target.call(&"apply_freeze", value(&"freeze")))
	freeze(target, holds)
	return holds


## The cold on target closes into ice, its layers used up. holds: the freeze took hold of it, which only the owner's card knows.
func freeze(target: Node3D, holds: bool) -> void:
	tell(&"freeze", [target, holds])
	if target == null:
		return
	var key := target.get_instance_id()
	var entry: Dictionary = _cold.get(key, {"target": target, "layers": 0, "left": value(&"layer_time"), "rest": 0.0})
	_cold[key] = entry
	entry.layers = 0
	entry.rest = value(&"cooldown")
	if holds:
		_weaken(target)
	var look := fx()
	if look != null:
		look.frost_freeze(target, value(&"freeze") if holds else 0.0)
		sound(&"sword_hit_armor", target.global_position)


## A stronger wound already on it stays.
func _weaken(target: Node3D) -> void:
	var enemy := target as Enemy
	if enemy != null and (enemy.wound_timer <= 0.0 or enemy.wound_pct <= value(&"wound")):
		enemy.apply_wound(value(&"wound"), value(&"freeze"))


## Cold layers on target now.
func layers_of(target: Node3D) -> int:
	return int(_cold.get(target.get_instance_id(), {}).get("layers", 0))


## Stops every lunge that came within reach, a shard each.
func guard() -> void:
	if shards <= 0:
		return
	var near := foes_near(value(&"guard_radius"))
	if fx() != null:
		fx().props.shards.watch(near[0].global_position if not near.is_empty() else Vector3.INF)
	for enemy in near:
		if not enemy.seems_lunging():
			continue
		if shards <= 0:
			return
		if enemy.break_lunge(value(&"freeze")):
			strike_lunge(enemy)


## A shard flies at enemy, whose lunge is lost.
func strike_lunge(enemy: Enemy) -> void:
	tell(&"strike_lunge", [enemy])
	if enemy == null:
		return
	if shards >= int(value(&"shards")):
		_grow_left = value(&"shard_time")
	shards = maxi(shards - 1, 0)
	_weaken(enemy)
	var look := fx()
	if look != null:
		look.frost_guard(enemy, value(&"freeze"))
	counter_foe(enemy)
	sound(&"sword_hit_armor", enemy.global_position)
	_show()


func on_removed() -> void:
	super()
	var look := fx()
	if look != null:
		for entry: Dictionary in _cold.values():
			var target = entry.get("target")
			if is_instance_valid(target):
				look.frost_clear(target)
	_cold.clear()


func _show() -> void:
	var look := fx()
	if look == null:
		return
	look.props.shards.hold(shards)
	look.tell_steps(data.id, shards, int(value(&"shards")), -1.0, look.frost_color)


func _physics_process(delta: float) -> void:
	if caster() == null or data == null:
		return
	# A copy has as many shards as the owner says.
	if not is_copy():
		if shards < int(value(&"shards")):
			_grow_left -= delta
			if _grow_left <= 0.0:
				shards += 1
				_grow_left = value(&"shard_time")
				_show()
		_look_left -= delta
		if _look_left <= 0.0:
			_look_left = LOOK_INTERVAL
			guard()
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
