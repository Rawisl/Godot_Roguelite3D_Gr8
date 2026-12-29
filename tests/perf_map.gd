extends Node
## What a map costs to draw, with nobody on it: draw calls and triangles of the picture and of the sun's shadow, at a
## few places, in both views of the game. Then which parts of the map they come from. A dev tool, not a test: it needs
## a real window.
##
##   godot --path . --rendering-driver opengl3_angle --disable-vsync res://tests/perf_map.tscn -- --map=arena
##
## --map=arena|cave|inferno|dark_point   the map
## --shots=<folder>              saves a picture of each place and view there, to lay two versions side by side
## --parts=<place number>        lists the parts of the map by what they cost at that place
## --view=top|chase              the view the parts are listed in: from above, or behind the commander
## --frames=60                   frames timed for each row; 0 times none

const MAPS := {
	"arena": "res://levels/arena/arena_level.tscn",
	"cave": "res://levels/cave/cave_level.tscn",
	"inferno": "res://levels/inferno/inferno_level.tscn",
	"dark_point": "res://levels/dark_point/dark_point_level.tscn",
}
const CHASE := preload("res://data/config/corridor_chase_camera.tres")
## Metres the look point of the third-person view stands over the ground.
const EYE := 1.6

var _map := "arena"
var _shots := ""
var _parts := -1
var _view := "top"
var _frames := 60
var _level: Node3D
var _top: Camera3D
var _chase: Camera3D
var _offset: Transform3D


func _ready() -> void:
	Engine.max_fps = 0
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		var value := pair[1] if pair.size() > 1 else ""
		match pair[0]:
			"map": _map = value
			"shots": _shots = value
			"parts": _parts = int(value)
			"view": _view = value
			"frames": _frames = int(value)
	print("MAP %s on %s, window %s" % [_map, RenderingServer.get_video_adapter_name(), get_window().size])
	_level = (load(MAPS[_map]) as PackedScene).instantiate() as Node3D
	add_child(_level)
	var rig := _level.get_node(^"CameraRig") as Node3D
	_offset = (rig.get_node(^"Camera3D") as Camera3D).transform
	_top = (rig.get_node(^"Camera3D") as Camera3D).duplicate() as Camera3D
	_chase = Camera3D.new()
	_chase.fov = CHASE.fov
	_chase.far = _top.far
	add_child(_top)
	add_child(_chase)
	rig.process_mode = PROCESS_MODE_DISABLED
	# The maps build and join their scenery over the first frames.
	for i in 40:
		await get_tree().process_frame
	_hold_still()
	var places := _places()
	for i in places.size():
		_look(places[i])
		for camera: Camera3D in [_top, _chase]:
			camera.make_current()
			await _row(i, places[i], "top" if camera == _top else "chase")
	if _parts >= 0:
		_look(places[_parts])
		(_chase if _view == "chase" else _top).make_current()
		await _list_parts()
	get_tree().quit()


## Two pictures of one place differ only by what changed on the map: nothing moves and the clock of the shaders stands.
func _hold_still() -> void:
	_level.process_mode = PROCESS_MODE_DISABLED
	Engine.time_scale = 0.0
	for emitter: Node in _level.find_children("*", "CPUParticles3D", true, false) + _level.find_children("*", "GPUParticles3D", true, false):
		(emitter as Node3D).visible = false


## Along the main lane from the wall to where the enemies come from, and one place on each side road.
func _places() -> Array[Vector3]:
	var places: Array[Vector3] = []
	var lanes := _level.get_tree().get_nodes_in_group(&"lane_curve")
	for i in lanes.size():
		var lane := lanes[i] as Path3D
		for along: float in ([0.04, 0.35, 0.65, 0.95] if i == 0 else [0.2]):
			var at := lane.to_global(lane.curve.sample_baked(lane.curve.get_baked_length() * along))
			places.append(Vector3(at.x, 0.0, at.z))
	return places


func _look(at: Vector3) -> void:
	_top.global_transform = Transform3D(_offset.basis, at + _offset.origin)
	# Behind the commander, facing the enemies' side, as the view starts.
	_chase.global_position = at + Vector3(-CHASE.distance, EYE + CHASE.distance * 0.45, 0.0)
	_chase.look_at(at + Vector3.UP * EYE)


func _info(kind: RenderingServer.ViewportRenderInfoType, what: RenderingServer.ViewportRenderInfo) -> int:
	return RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), kind, what)


## [draw calls, triangles] of the picture, then of the shadow.
func _cost() -> PackedInt32Array:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return PackedInt32Array([
		_info(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		_info(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		_info(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		_info(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])


func _row(index: int, at: Vector3, view: String) -> void:
	for i in 4:
		await get_tree().process_frame
	var cost := await _cost()
	var ms := 0.0
	if _frames > 0:
		var began := Time.get_ticks_usec()
		for i in _frames:
			await get_tree().process_frame
		ms = (Time.get_ticks_usec() - began) / 1000.0 / _frames
	print("PLACE %d (%5.1f, %5.1f) %-5s picture %4d calls %7d tris | shadow %4d calls %7d tris | %5.2f ms" % [index, at.x, at.z, view,
			cost[0], cost[1], cost[2], cost[3], ms])
	if _shots != "":
		DirAccess.make_dir_recursive_absolute(_shots)
		get_viewport().get_texture().get_image().save_png(_shots.path_join("%s_%d_%s.png" % [_map, index, view]))


## Hides one part after the other. Goes a step down into the holders that keep most of the map.
func _list_parts() -> void:
	var parts: Array[Node3D] = []
	_split(_level, parts, 0)
	var whole := await _cost()
	var rows := []
	for part in parts:
		part.visible = false
		var left := await _cost()
		part.visible = true
		var cost := PackedInt32Array()
		for i in 4:
			cost.append(whole[i] - left[i])
		if cost != PackedInt32Array([0, 0, 0, 0]):
			rows.append([cost[1] + cost[3], cost, _level.get_path_to(part)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("WHOLE picture %d calls %d tris | shadow %d calls %d tris" % [whole[0], whole[1], whole[2], whole[3]])
	for row: Array in rows.slice(0, 400):
		print("PART %4d calls %7d tris | shadow %4d calls %7d tris | %s" % [row[1][0], row[1][1], row[1][2], row[1][3], row[2]])


func _split(node: Node, parts: Array[Node3D], depth: int) -> void:
	for child in node.get_children():
		var part := child as Node3D
		if part == null:
			_split(child, parts, depth)
		elif not part.visible:
			continue
		elif part is GeometryInstance3D or depth >= 3 or part.find_children("*", "GeometryInstance3D", true, false).size() < 2:
			parts.append(part)
		else:
			_split(part, parts, depth + 1)
