class_name SoulLamps
extends Node3D
## The soul lamps of the dark point and what feeds them. The commander picks up the black spots of dead demons
## (DemonRules) by walking over them and gives them to a lamp by standing at it. A lamp burns down only while a unit of
## one of its lanes is on the map; what it holds and what the commander carries last from wave to wave. In WAVE ???,
## with the whole map lit, the lamps rest. The numbers are in DarknessData.

const GROUP := &"soul_lamps"
## Game seconds between two looks at which lanes have units.
const LOOK_INTERVAL := 0.25
const CARRIED_FLAME := preload("res://systems/darkness/carried_flame.tscn")

@export var data: DarknessData

## Black spots the commander carries.
var carried := 0
var _lamps: Array[SoulLamp] = []
var _busy_lanes: Dictionary[StringName, bool] = {}
var _look_left := 0.0
var _feed_left := 0.0
var _flame: CarriedFlame


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	for child in get_children():
		var lamp := child as SoulLamp
		if lamp != null:
			lamp.setup(data)
			_lamps.append(lamp)
	_flame = CARRIED_FLAME.instantiate() as CarriedFlame
	add_child(_flame)
	EventBus.run_started.connect(_reset)


static func find(tree: SceneTree) -> SoulLamps:
	return tree.get_first_node_in_group(GROUP) as SoulLamps if tree != null else null


func lamps() -> Array[SoulLamp]:
	return _lamps


func _process(delta: float) -> void:
	var rule := DarknessRule.find(get_tree())
	if rule == null or rule.is_lit():
		_put_all_out()
		for lamp in _lamps:
			lamp.resting = true
		_flame.trail(null, delta)
		return
	delta *= TimeManager.arena_scale_for(self)
	var hero := _find_commander()
	if hero != null:
		_pick_up(hero.global_position)
		_feed(hero.global_position, delta)
	_flame.trail(hero, delta)
	for lamp in _lamps:
		lamp.resting = false
		lamp.hero_carries = hero != null and carried > 0
		lamp.hero_near = hero != null and _flat_gap(lamp.global_position, hero.global_position) <= data.feed_reach
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_INTERVAL
		_look_at_units()
	for lamp in _lamps:
		if lamp.lanes.any(func(lane: StringName) -> bool: return _busy_lanes.has(lane)):
			lamp.take_fire(delta)


## What a burst shows, for the shader warm-up: it is built in code when a lamp first bursts.
func get_warmup_nodes() -> Array[Node]:
	var look := _lamps[0].fire_look if not _lamps.is_empty() else null
	if look == null:
		return []
	var shock := MeshInstance3D.new()
	shock.mesh = AbyssShapes.shock()
	shock.material_override = AbyssShock.SOFT
	var nodes: Array[Node] = [SoulBurn.sample(), AbyssFire.bed(1, AbyssFire.SOFT, true), shock]
	for kind: AbyssSparks.Kind in [AbyssSparks.Kind.EMBER, AbyssSparks.Kind.MOTE, AbyssSparks.Kind.SMOKE]:
		var sparks := AbyssSparks.new()
		sparks._dress(kind, 1, look)
		nodes.append(sparks)
	return nodes


func _find_commander() -> Node3D:
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	var health := hero.get(&"health") as HealthComponent if hero != null else null
	return hero if health != null and health.is_alive() else null


func _pick_up(from: Vector3) -> void:
	var rules := DemonRules.find(get_tree())
	if rules == null:
		return
	while carried < data.carry_most:
		var spot := rules.nearest_spot(from, data.pick_reach)
		if spot == null or not rules.take_spot(spot):
			return
		_carry(carried + 1)


func _feed(from: Vector3, delta: float) -> void:
	_feed_left = maxf(_feed_left - delta, 0.0)
	if carried <= 0 or _feed_left > 0.0:
		return
	for lamp in _lamps:
		if _flat_gap(lamp.global_position, from) <= data.feed_reach and lamp.has_room():
			_feed_left = data.feed_interval
			_carry(carried - 1)
			lamp.add_fire(data.spot_burn)
			return


## Which lanes have a unit of theirs on the map, and the leeches that have come up to a lamp.
func _look_at_units() -> void:
	_busy_lanes.clear()
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit == null or unit.is_dead:
			continue
		if is_instance_valid(unit.lane_path):
			_busy_lanes[unit.lane_path.name] = true
		var leech := unit as ManaLeech
		if leech != null and not leech.has_drunk:
			_let_drink(leech)


func _let_drink(leech: ManaLeech) -> void:
	for lamp in _lamps:
		if lamp.is_burning() and _flat_gap(lamp.global_position, leech.global_position) <= data.leech_reach:
			lamp.take_fire(data.leech_drink)
			leech.drink_from(lamp)
			return


func _flat_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _carry(count: int) -> void:
	carried = count
	_flame.show_count(carried, data.carry_most)
	EventBus.soul_sparks_changed.emit(carried, data.carry_most)


func _put_all_out() -> void:
	for lamp in _lamps:
		lamp.hero_near = false
		lamp.take_fire(lamp.fuel)


func _reset() -> void:
	_put_all_out()
	_carry(0)
