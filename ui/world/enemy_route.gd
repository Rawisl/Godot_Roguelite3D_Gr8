class_name EnemyRoute
extends MeshInstance3D
## For a few seconds after a wave starts, the ways it walks to the Fortress, drawn on the ground as
## dashes that crawl toward the gate. There is one route for each spawn zone the wave uses: the
## navigation path from that zone to the Fortress gate, worked out again whenever a tower goes up or
## comes down while the routes show.

const MATERIAL := preload("res://art/materials/range_ring.tres")

## Palette `enemy_route`.
@export var color := Color("#B07FE0", 0.8)
@export var width := 0.45
@export var dash := 1.1
@export var gap := 0.7
## Metres a second the dashes crawl toward the Fortress; 0 under Reduced motion.
@export var crawl_speed := 1.4
@export var lift := 0.08
## Seconds (real, held while paused) the routes show after the wave starts.
@export var show_time := 5.0

## One entry per route: its path points, and the distance along it at each point.
var _routes: Array[PackedVector3Array] = []
var _route_lengths: Array[PackedFloat32Array] = []
var _points := PackedVector3Array()
var _lengths := PackedFloat32Array()
var _offset := 0.0
var _reduced_motion := false
## The wave whose routes show, and when (TimeManager.pausable_real_time) they go.
var _wave := 0
var _show_until := -1.0


func _ready() -> void:
	mesh = ImmediateMesh.new()
	var mat := MATERIAL.duplicate() as StandardMaterial3D
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	visible = false
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduced_motion":
			_reduced_motion = value == true)
	EventBus.wave_started.connect(_on_wave_started.unbind(1))
	EventBus.tower_built.connect(_refresh_later.unbind(2))
	EventBus.tower_destroyed.connect(_refresh_later.unbind(1))
	EventBus.slot_state_changed.connect(_refresh_later.unbind(2))
	EventBus.run_started.connect(hide_routes)


func _on_wave_started(wave_index: int) -> void:
	_wave = wave_index
	_show_until = TimeManager.pausable_real_time + show_time
	_refresh_later()


## True while the last started wave's routes are within their show time.
func is_showing() -> bool:
	return _wave > 0 and TimeManager.pausable_real_time < _show_until


func hide_routes() -> void:
	_show_until = -1.0
	_routes.clear()
	_route_lengths.clear()
	_points.clear()
	_lengths.clear()
	(mesh as ImmediateMesh).clear_surfaces()
	visible = false


## Number of routes drawn now, one per spawn zone of the wave.
func route_count() -> int:
	return _routes.size() if visible else 0


## The navigation map takes a couple of physics frames to pick up a new tower.
func _refresh_later() -> void:
	if not is_inside_tree() or not is_showing():
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	refresh()


## Works the routes out again: one from each spawn zone of the wave. Hidden past the show time or
## when no zone has a way through.
func refresh() -> void:
	_routes.clear()
	_route_lengths.clear()
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	if waves == null or fortress == null or not is_showing():
		hide_routes()
		return
	var map := get_world_3d().navigation_map
	# The map is not ready on the first frames of a run: try again a little later.
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		get_tree().create_timer(0.25).timeout.connect(_refresh_later)
		return
	# A node that holds no slot gets the middle of the gate.
	var to := fortress.get_melee_slot_position(fortress)
	var starts: Array[Vector3] = []
	for zone in waves.get_wave_zones(_wave):
		starts.append(zone.global_position)
	if starts.is_empty():
		starts.append(waves.spawn_point)
	for from in starts:
		var points := NavigationServer3D.map_get_path(map, NavigationServer3D.map_get_closest_point(map, from), to, true)
		if points.size() < 2:
			continue
		var lengths := PackedFloat32Array([0.0])
		var total := 0.0
		for i in range(1, points.size()):
			total += points[i - 1].distance_to(points[i])
			lengths.append(total)
		if total < dash:
			continue
		_routes.append(points)
		_route_lengths.append(lengths)
	visible = not _routes.is_empty()
	_draw_dashes()


func _process(delta: float) -> void:
	if not visible:
		return
	if not is_showing():
		hide_routes()
		return
	if not _reduced_motion:
		_offset = fmod(_offset + crawl_speed * delta, dash + gap)
		_draw_dashes()


## Flat quads along every route, dash on and gap off, shifted by the crawl.
func _draw_dashes() -> void:
	var im := mesh as ImmediateMesh
	im.clear_surfaces()
	if _routes.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in _routes.size():
		_points = _routes[r]
		_lengths = _route_lengths[r]
		var total := _lengths[_lengths.size() - 1]
		var start := _offset - (dash + gap)
		while start < total:
			var a := maxf(start, 0.0)
			var b := minf(start + dash, total)
			if b > a:
				_strip(im, a, b)
			start += dash + gap
	im.surface_end()


## One dash from distance a to b along the path, bending at its corners.
func _strip(im: ImmediateMesh, a: float, b: float) -> void:
	var cuts: Array[float] = [a]
	for i in range(1, _lengths.size() - 1):
		if _lengths[i] > a and _lengths[i] < b:
			cuts.append(_lengths[i])
	cuts.append(b)
	for i in range(cuts.size() - 1):
		var p := _at(cuts[i])
		var q := _at(cuts[i + 1])
		var along := Vector3(q.x - p.x, 0.0, q.z - p.z)
		if along.length_squared() < 0.0001:
			continue
		var side := along.normalized().cross(Vector3.UP) * width * 0.5
		var up := Vector3.UP * lift
		for v in [p - side, p + side, q + side, p - side, q + side, q - side]:
			im.surface_add_vertex(v + up)


func _at(distance: float) -> Vector3:
	for i in range(1, _lengths.size()):
		if distance <= _lengths[i]:
			var span := _lengths[i] - _lengths[i - 1]
			var t := 0.0 if span <= 0.0 else (distance - _lengths[i - 1]) / span
			return _points[i - 1].lerp(_points[i], t)
	return _points[_points.size() - 1]
