class_name AbyssTrail
extends MeshInstance3D
## What a sword leaves in the air where it really went: a sheet between its point and the middle of its blade, drawn from
## where the steel was over the last moment. It hangs on nothing and lives in the world. Runs on arena time.

const LOOK := preload("res://art/materials/abyss_trail.tres")
const SOFT := preload("res://art/materials/abyss_soft_trail.tres")
## Seconds a place on it lasts, and the most of them.
const LIFE := 0.2
const MOST := 40
## Radians between two edges of the sheet: more is filled in along the arc.
const FINEST := 0.12

## [hilt end, point end, age] from the oldest to the newest.
var _places: Array[Array] = []
var _drawing := false
var _sheet := ImmediateMesh.new()


func _init() -> void:
	name = "Trail"
	top_level = true
	mesh = _sheet
	material_override = LOOK
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 12.0


func wear(look: DemonFxLook) -> void:
	material_override = SOFT if look.soft else LOOK
	look.paint(self)


func draw(on: bool) -> void:
	if on and not _drawing:
		_places.clear()
	_drawing = on


## Tells it where the sword is now.
func follow(hilt: Vector3, point: Vector3, delta: float) -> void:
	for place in _places:
		place[2] += delta
	while not _places.is_empty() and _places[0][2] > LIFE:
		_places.pop_front()
	if _drawing:
		_add(hilt, point)
	_draw_sheet()


func _add(hilt: Vector3, point: Vector3) -> void:
	_places.append([hilt, point, 0.0])
	while _places.size() > MOST:
		_places.pop_front()


## A smooth line through the few places a fast sword was seen at.
func _draw_sheet() -> void:
	_sheet.clear_surfaces()
	visible = _places.size() > 1
	if not visible:
		return
	global_transform = Transform3D.IDENTITY
	var last := _places.size() - 1
	_sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in last:
		var before := _places[maxi(i - 1, 0)]
		var from := _places[i]
		var to := _places[i + 1]
		var after := _places[mini(i + 2, last)]
		var turned := ((from[1] - from[0]) as Vector3).angle_to(to[1] - to[0])
		var steps := clampi(ceili(turned / FINEST), 1, 10)
		for k in steps + int(i == last - 1):
			var share := float(k) / steps
			var hilt := (from[0] as Vector3).cubic_interpolate(to[0], before[0], after[0], share)
			var point := (from[1] as Vector3).cubic_interpolate(to[1], before[1], after[1], share)
			# As long as the sword is: the line between two far places cuts the corner.
			var length := lerpf(((from[1] - from[0]) as Vector3).length(), ((to[1] - to[0]) as Vector3).length(), share)
			var old := clampf(lerpf(from[2], to[2], share) / LIFE, 0.0, 1.0)
			_place_edge(hilt, hilt + (point - hilt).normalized() * length, old)
	_sheet.surface_end()


func _place_edge(hilt: Vector3, point: Vector3, old: float) -> void:
	_sheet.surface_set_uv(Vector2(old, 0.0))
	_sheet.surface_add_vertex(point)
	# It narrows to its edge as it ages.
	_sheet.surface_set_uv(Vector2(old, 1.0))
	_sheet.surface_add_vertex(hilt.lerp(point, old * 0.6))
