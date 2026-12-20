class_name ChestDropManager
extends Node
## Throws the chests a boss drops (EventBus.boss_chests_dropped) as ChestPickup nodes, adds each one the
## commander picks up to the run (RunState.add_chest), and picks up what is left on the ground when the
## run ends. Child of the WaveManager.

## Metres from the boss within which the chests land.
@export var scatter_min := 2.0
@export var scatter_max := 5.0
## Chests picked up this run are kept by the RunState.
var _pickups: Array[ChestPickup] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"chest_drops")
	_rng.randomize()
	EventBus.boss_chests_dropped.connect(_on_boss_chests_dropped)


func _exit_tree() -> void:
	if EventBus.boss_chests_dropped.is_connected(_on_boss_chests_dropped):
		EventBus.boss_chests_dropped.disconnect(_on_boss_chests_dropped)


## Chests that are still on the ground.
func chests_on_ground() -> int:
	_prune()
	return _pickups.size()


## The run is over: every chest on the ground goes into the run without the flight.
func collect_all() -> void:
	_prune()
	for pickup in _pickups.duplicate():
		pickup.collect()


func _on_boss_chests_dropped(from: Vector3, chest_id: StringName, count: int) -> void:
	var chest := ChestData.load_chest(chest_id)
	if chest == null or count <= 0:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var turn := _rng.randf() * TAU
	for i in count:
		var pickup := ChestPickup.new()
		scene.add_child(pickup)
		pickup.collected.connect(_on_collected.bind(pickup))
		# The chests of one drop spread evenly round the boss from a random start.
		var angle := turn + TAU * float(i) / float(count)
		var distance := _rng.randf_range(scatter_min, scatter_max)
		var landing := from + Vector3(cos(angle), 0.0, sin(angle)) * distance
		pickup.launch(chest, from, _on_navmesh(landing))
		_pickups.append(pickup)


func _on_collected(chest_id: StringName, pickup: ChestPickup) -> void:
	_pickups.erase(pickup)
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state != null:
		run_state.add_chest(chest_id)


## The landing spot kept on the walkable ground when the arena has a navigation mesh near it.
func _on_navmesh(point: Vector3) -> Vector3:
	var map := get_tree().root.world_3d.navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3(point.x, 0.0, point.z)
	var closest := NavigationServer3D.map_get_closest_point(map, point)
	return closest if closest.distance_to(point) < scatter_max else Vector3(point.x, 0.0, point.z)


func _prune() -> void:
	for i in range(_pickups.size() - 1, -1, -1):
		if not is_instance_valid(_pickups[i]):
			_pickups.remove_at(i)
