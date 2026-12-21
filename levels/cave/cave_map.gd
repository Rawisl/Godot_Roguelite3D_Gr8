@tool
extends Node3D
## The underground map below the arena's cave. Looks and layout only: no run, health, towers or
## navmesh. Builds the cavern, the field and the Fortress when the scene opens (in the editor too),
## then lets the fox walk it (F6) and sends test skeletons. G sends the next wave; the blue shafts
## show where it will climb up. Tab switches between the game's camera and the whole map, the wheel
## zooms.

const Kit := preload("res://levels/cave/cave_kit.gd")
const SceneryScript := preload("res://levels/cave/cave_scenery.gd")
const ENEMY_DIR := "res://contents/assets/characters/enemy and boss/"
const GRUNT := preload(ENEMY_DIR + "grunt_model.tscn")
const BRUTE := preload(ENEMY_DIR + "brute_model.tscn")
const TEST_SPEED := 8.0
const WAVE_SIZE := 10
const SPAWN_GAP := 0.35
const BOSS_EVERY := 5
## Where the dead stop to beat on the wall, and for how long.
const WALL_FRONT := -16.6
const BEAT_SECONDS := 3.0

@onready var _scenery: Node3D = $Scenery
@onready var _camp: Node3D = $Camp
@onready var _rig: Node3D = $Rig
@onready var _camera: Camera3D = $Rig/Camera3D
@onready var _overview: Camera3D = $Overview
@onready var _player: CharacterBody3D = $PreviewPlayer

## Waves sent so far.
var wave := 0
## Test skeletons on the map: {node, path, next, wait, beat}.
var walkers: Array[Dictionary] = []

var _safe: Vector3
var _ground: PackedVector2Array


func _ready() -> void:
	# After the fox has moved, to keep it off the drop.
	process_physics_priority = 10
	_scenery.build()
	_camp.build()
	Kit.paint_glows([_scenery, _camp])
	# The preview has no run to swing the doors: leave them open.
	var doors := GateDoors.find(_camp.fortress_model)
	doors.open = 1.0
	doors.apply()
	_ground = Geometry2D.offset_polygon(PackedVector2Array(SceneryScript.OUTLINE), -1.6)[0]
	_safe = _player.position
	if not Engine.is_editor_hint():
		_announce()


## True where the fox may stand: on the rock. The wall and the props have their own colliders.
func walkable(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _ground)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var at := _player.position
	if walkable(Vector2(at.x, at.z)):
		_safe = at
		return
	# Slide along the edge: keep whichever axis still stands on rock.
	if walkable(Vector2(at.x, _safe.z)):
		_player.position = Vector3(at.x, at.y, _safe.z)
	elif walkable(Vector2(_safe.x, at.z)):
		_player.position = Vector3(_safe.x, at.y, at.z)
	else:
		_player.position = Vector3(_safe.x, at.y, _safe.z)
	_safe = _player.position


## The climb spots a wave uses; none means it comes out of the demon gate. Waves 1-3 and boss waves
## use the gate, later ones one spot, from wave 11 two. The same every time.
func spots_of(number: int) -> Array:
	if number <= 3 or number % BOSS_EVERY == 0:
		return []
	var count := SceneryScript.CLIMBS.size()
	var first := hash(number * 7919) % count
	if number <= 10:
		return [first]
	return [first, (first + 1 + hash(number * 104729) % (count - 1)) % count]


## Sends the next wave from where the shafts show.
func send_wave() -> void:
	wave += 1
	var spots := spots_of(wave)
	var boss := wave % BOSS_EVERY == 0
	for i in WAVE_SIZE:
		var path := _rift_path(i) if spots.is_empty() else _climb_path(spots[i % spots.size()], i)
		_spawn(GRUNT, path, i * SPAWN_GAP, 1.0)
	if boss:
		_spawn(BRUTE, _rift_path(1), WAVE_SIZE * SPAWN_GAP + 0.6, 1.8)
	_announce()


func _rift_path(i: int) -> PackedVector3Array:
	var lane := (i % 5 - 2) * 1.5
	return PackedVector3Array([Vector3(SceneryScript.RIFT.x - 1.0, 0.0, lane * 0.6),
			Vector3(WALL_FRONT + (i % 3) * 0.7, 0.0, lane * 2.6)])


## Up the cliff, over the lip, then to the wall.
func _climb_path(spot: int, i: int) -> PackedVector3Array:
	var climb: Vector2 = SceneryScript.CLIMBS[spot]
	var out := signf(climb.y)
	var x := climb.x + (i % 5 - 2) * 1.2
	var front := clampf(climb.y * 0.55 + (i % 5 - 2) * 1.6, -21.0, 21.0)
	return PackedVector3Array([Vector3(x, -4.5, climb.y + out * 1.6), Vector3(x, 0.0, climb.y - out * 0.8),
			Vector3(WALL_FRONT + (i % 3) * 0.7, 0.0, front)])


func _spawn(model: PackedScene, path: PackedVector3Array, wait: float, size: float) -> void:
	var node := model.instantiate() as Node3D
	node.scale = Vector3.ONE * size
	node.position = path[0]
	node.visible = false
	add_child(node)
	_play(node, "move/Running_A")
	walkers.append({"node": node, "path": path, "next": 1, "wait": wait, "beat": -1.0})


func _play(node: Node3D, clip: String) -> void:
	for player: AnimationPlayer in node.find_children("*", "AnimationPlayer", true, false):
		var id := StringName(clip)
		if not player.has_animation(id):
			for other in player.get_animation_list():
				if other.begins_with("melee/") and other.contains("Attack"):
					id = other
					break
		if player.has_animation(id):
			player.get_animation(id).loop_mode = Animation.LOOP_LINEAR
			player.play(id)


func _walk(delta: float) -> void:
	for i in range(walkers.size() - 1, -1, -1):
		var walker := walkers[i]
		walker.wait = float(walker.wait) - delta
		if walker.wait > 0.0:
			continue
		var node: Node3D = walker.node
		var path: PackedVector3Array = walker.path
		node.visible = true
		if walker.next >= path.size():
			walker.beat = float(walker.beat) - delta
			if walker.beat <= 0.0:
				node.queue_free()
				walkers.remove_at(i)
			continue
		var left := TEST_SPEED * delta
		while left > 0.0 and walker.next < path.size():
			var to: Vector3 = path[walker.next] - node.position
			var step := minf(left, to.length())
			if to.length() > 0.001:
				node.position += to.normalized() * step
				node.rotation.y = atan2(to.x, to.z)
			left -= step
			if node.position.distance_to(path[walker.next]) < 0.01:
				walker.next += 1
		if walker.next >= path.size():
			node.rotation.y = -PI / 2.0
			walker.beat = BEAT_SECONDS
			_play(node, "melee/attack")


## Lights the next wave's climb spots and writes the preview's only readout.
func _announce() -> void:
	var spots := spots_of(wave + 1)
	_scenery.warn(spots)
	var names := ["north west", "north east", "south west", "south east"]
	var from := "demon gate" if spots.is_empty() else " + ".join(spots.map(func(i: int) -> String: return names[i]))
	DisplayServer.window_set_title("Cave preview | waves sent: %d | next: wave %d%s from %s | G wave  Tab map"
			% [wave, wave + 1, " (boss)" if (wave + 1) % BOSS_EVERY == 0 else "", from])


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_walk(delta)
	_rig.position = Vector3(_player.position.x, 0.0, _player.position.z)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.physical_keycode:
			KEY_G:
				send_wave()
			KEY_TAB:
				if _overview.current:
					_camera.make_current()
				else:
					_overview.make_current()
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed:
		var active := _overview if _overview.current else _camera
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			active.size = maxf(active.size - 2.0, 8.0)
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			active.size = minf(active.size + 2.0, 110.0)
