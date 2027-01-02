class_name LaneWarning
extends Node
## Lights the summoning circle of the lane the next wave comes in through. Listens to
## EventBus.wave_lane_chosen(wave_index, lane), lane being the name of a spawn zone node
## (SpawnMain, SpawnNorth, SpawnSouth): that zone's SpawnCircle wakes and stays awake until the
## last unit of that wave has spawned. Each spawned unit carries its wave label (spawn_wave); once
## the wave manager has no unit of that label left in its queue, that wave's lane goes out, even
## while a wave started early still fills the shared queue. Without a label or a wave manager it
## falls back to EventBus.enemy_count_changed reporting an empty queue after the wave has put at
## least one unit in the zone. Pauses between spawn groups never put it out. A lane chosen again
## for the next wave stays lit.
##
## On a co-op client none of this is listened to: the server says in the state of the run which lanes
## are lit (follow).

const GROUP := &"lane_warning"

## Lane name -> the latest wave announced for it.
var _announced: Dictionary = {}
## Lane name -> the announced wave that has started spawning there.
var _started: Dictionary = {}
## Lanes whose started wave has put a unit in the zone.
var _spawned: Dictionary = {}


func _ready() -> void:
	add_to_group(GROUP)
	if CoopMode.is_client():
		return
	EventBus.wave_lane_chosen.connect(_on_wave_lane_chosen)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.enemy_count_changed.connect(_on_enemy_count_changed)


## Co-op client: rows of [wave, zone name] still lit on the server. Their circles wake, all others sleep.
func follow(lanes: Array) -> void:
	var lit := lanes.map(func(row: Array) -> String: return String(row[1]))
	for zone in get_tree().get_nodes_in_group(&"spawn_zone"):
		var circle := zone.get_node_or_null(^"Circle") as SpawnCircle
		if circle != null and circle.awake != lit.has(String(zone.name)):
			circle.warn(lit.has(String(zone.name)))


func _on_wave_lane_chosen(wave_index: int, lane: StringName) -> void:
	var circle := _circle(lane)
	if circle == null:
		push_warning("LaneWarning: no spawn zone '%s' with a circle" % lane)
		return
	_announced[lane] = maxi(wave_index, _announced.get(lane, 0))
	circle.warn(true)


func _on_wave_started(wave_index: int, _is_boss: bool) -> void:
	for lane: StringName in _announced:
		if _announced[lane] == wave_index:
			_started[lane] = wave_index
			_spawned.erase(lane)


func _on_enemy_spawned(enemy: Node) -> void:
	var unit := enemy as Node3D
	if unit == null or not is_instance_valid(unit):
		return
	var label: Variant = unit.get(&"spawn_wave")
	for lane: StringName in _started:
		if (label is int and _started[lane] == label) or _inside(lane, unit.global_position):
			_spawned[lane] = true
	if label is int and _wave_done_spawning(label):
		for lane: StringName in _started.keys():
			if _started[lane] == label:
				_finish(lane)


func _on_enemy_count_changed(_alive: int, queued: int, _total: int) -> void:
	if queued > 0:
		return
	for lane: StringName in _spawned.keys():
		_finish(lane)


## False while the wave manager still queues a unit of `wave`; false too without a wave manager,
## so the empty-queue fallback decides.
func _wave_done_spawning(wave: int) -> bool:
	var manager := get_tree().get_first_node_in_group(&"wave_manager") if is_inside_tree() else null
	if manager == null or not manager.has_method(&"has_queued_units"):
		return false
	return not bool(manager.call(&"has_queued_units", wave))


## The started wave of `lane` has spawned its last unit: the circle goes out unless a later wave
## was announced for the same lane meanwhile.
func _finish(lane: StringName) -> void:
	_spawned.erase(lane)
	if not _started.has(lane):
		return
	var wave: int = _started[lane]
	_started.erase(lane)
	if _announced.get(lane, 0) > wave:
		return
	_announced.erase(lane)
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
