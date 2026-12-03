class_name LaneWarning
extends Node
## Lights the summoning circle of the lane the next wave comes in through. Listens to
## EventBus.wave_lane_chosen(wave_index, lane), lane being the name of a spawn zone node
## (SpawnMain, SpawnNorth, SpawnSouth): that zone's SpawnCircle wakes and stays awake until the
## wave has finished spawning there, which is when quiet_time of game time passes after the wave
## started with no unit spawning in the zone. A lane chosen again before then stays lit.

## Game seconds without a unit spawning in the zone, once its wave has started, before the circle
## goes back to sleep.
@export var quiet_time := 3.0

## Lane name -> the latest wave announced for it.
var _announced: Dictionary = {}
## Lane name -> the announced wave that has started spawning there.
var _started: Dictionary = {}
## Lane name -> game seconds since its wave started or a unit last spawned in it, while spawning.
var _spawning: Dictionary = {}


func _ready() -> void:
	EventBus.wave_lane_chosen.connect(_on_wave_lane_chosen)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.enemy_spawned.connect(_on_enemy_spawned)


func _on_wave_lane_chosen(wave_index: int, lane: StringName) -> void:
	var circle := _circle(lane)
	if circle == null:
		push_warning("LaneWarning: no spawn zone '%s' with a circle" % lane)
		return
	_announced[lane] = maxi(wave_index, _announced.get(lane, 0))
	circle.warn(true)


func _on_wave_started(wave_index: int) -> void:
	for lane: StringName in _announced:
		if _announced[lane] == wave_index:
			_started[lane] = wave_index
			_spawning[lane] = 0.0


func _on_enemy_spawned(enemy: Node) -> void:
	var unit := enemy as Node3D
	if unit == null or not is_instance_valid(unit):
		return
	for lane: StringName in _spawning:
		if _inside(lane, unit.global_position):
			_spawning[lane] = 0.0


func _process(delta: float) -> void:
	for lane: StringName in _spawning.keys():
		_spawning[lane] += delta
		if _spawning[lane] < quiet_time:
			continue
		_spawning.erase(lane)
		# A later wave was announced for this lane meanwhile: it stays lit for that one.
		if _announced.get(lane, 0) > _started.get(lane, 0):
			continue
		_announced.erase(lane)
		_started.erase(lane)
		var circle := _circle(lane)
		if circle != null:
			circle.warn(false)


func _zone(lane: StringName) -> Area3D:
	var level := get_parent()
	return level.get_node_or_null(NodePath(String(lane))) as Area3D if level != null else null


func _circle(lane: StringName) -> SpawnCircle:
	var zone := _zone(lane)
	return zone.get_node_or_null(^"Circle") as SpawnCircle if zone != null else null


func _inside(lane: StringName, point: Vector3) -> bool:
	var zone := _zone(lane)
	if zone == null:
		return false
	var shape := zone.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if shape == null or not shape.shape is BoxShape3D:
		return false
	var local := shape.global_transform.affine_inverse() * point
	var half := (shape.shape as BoxShape3D).size * 0.5
	return absf(local.x) <= half.x and absf(local.z) <= half.z
