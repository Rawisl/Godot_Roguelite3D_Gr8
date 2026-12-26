class_name PassiveRibbon
extends MeshInstance3D
## The trail behind what a passive card sends out: a strip through where its anchor has been in the last `life` game seconds, turned to
## the camera, or lying flat on the floor. When the anchor is gone it runs out by itself and is freed. Time is game time.

## Metres the anchor moves before the strip gets another point, and the most points it keeps.
const STEP := 0.12
const MOST := 40

var life := 0.25
var width := 0.4
var flat := false
## Untyped: the anchor is freed before its trail has run out.
var _anchor = null
var _offset := Vector3.ZERO
## Points from the oldest to the newest: {at, age}.
var _points: Array[Dictionary] = []
var _strip := ImmediateMesh.new()
var _time := 0.0
var _was_anchored := false


## Lays a trail of material behind anchor, as a child of holder. offset is where on the anchor it starts, in the anchor's own space.
static func follow(holder: Node, anchor: Node3D, material: Material, p_width: float, p_life: float, offset := Vector3.ZERO,
		p_flat := false) -> PassiveRibbon:
	var ribbon := PassiveRibbon.new()
	ribbon.material_override = material
	ribbon.width = p_width
	ribbon.life = p_life
	ribbon.flat = p_flat
	ribbon._anchor = anchor
	ribbon._offset = offset
	holder.add_child(ribbon)
	return ribbon


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(HitReactionManager.NO_FLASH_GROUP)


func _process(delta: float) -> void:
	_time += delta
	for point in _points:
		point.age = float(point.age) + delta
	while not _points.is_empty() and float(_points[0].age) >= life:
		_points.pop_front()
	var head := Vector3.INF
	if is_instance_valid(_anchor) and _anchor.is_inside_tree() and not _anchor.is_queued_for_deletion():
		_was_anchored = true
		head = _anchor.global_transform * _offset
		if _points.is_empty() or (_points[-1].at as Vector3).distance_to(head) >= STEP:
			_points.append({"at": head, "age": 0.0})
			if _points.size() > MOST:
				_points.pop_front()
	elif _was_anchored and _points.is_empty():
		queue_free()
		return
	ShaderParams.set_param(self, &"game_time", _time)
	_draw_strip(head)


func _draw_strip(head: Vector3) -> void:
	_strip.clear_surfaces()
	var line := PackedVector3Array()
	var ages := PackedFloat32Array()
	if head.is_finite():
		line.append(head)
		ages.append(0.0)
	for i in range(_points.size() - 1, -1, -1):
		var at: Vector3 = _points[i].at
		if line.is_empty() or line[-1].distance_to(at) > 0.01:
			line.append(at)
			ages.append(float(_points[i].age) / life)
	if line.size() < 2:
		return
	var camera := get_viewport().get_camera_3d()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in line.size():
		var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var look := Vector3.UP if flat or camera == null else (camera.global_position - line[i]).normalized()
		var side := way.cross(look)
		side = side.normalized() if side.length_squared() > 0.0001 else Vector3.RIGHT
		var share := clampf(ages[i], 0.0, 1.0)
		var half := width * 0.5 * (1.0 - share * 0.75)
		for edge: float in [-1.0, 1.0]:
			_strip.surface_set_color(Color(1.0, 1.0, 1.0, 1.0 - share))
			_strip.surface_set_uv(Vector2(share, edge * 0.5 + 0.5))
			_strip.surface_add_vertex(line[i] + side * half * edge)
	_strip.surface_end()
