class_name BloodTail
extends MeshInstance3D
## The ribbon of blood something trails through the air: drawn where it really was over the last moment, turned to the
## camera, thick at the body and torn at its end. It lives in the world. Runs on arena time.

const LOOK := preload("res://art/materials/blood_tail.tres")
const MOST := 28
## Metres between two places it remembers.
const FINEST := 0.08

## Seconds a place on it lasts, and its width at the body in metres.
var life := 0.25
var width := 0.3

## [place, age] from the oldest to the newest.
var _places: Array[Array] = []
var _sheet := ImmediateMesh.new()


func _init() -> void:
	name = "Tail"
	top_level = true
	mesh = _sheet
	material_override = LOOK
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 8.0
	add_to_group(HitReactionManager.NO_FLASH_GROUP)


static func behind(body: Node3D, look: DemonFxLook, p_width: float, p_life: float) -> BloodTail:
	var tail := BloodTail.new()
	tail.width = p_width
	tail.life = p_life
	body.add_child(tail)
	look.paint(tail)
	return tail


func cut() -> void:
	_places.clear()
	_sheet.clear_surfaces()


## Tells it where the body is now.
func follow(at: Vector3, delta: float) -> void:
	for place in _places:
		place[1] += delta
	while not _places.is_empty() and _places[0][1] > life:
		_places.pop_front()
	if _places.is_empty() or (_places[-1][0] as Vector3).distance_to(at) > FINEST:
		_places.append([at, 0.0])
	if _places.size() > MOST:
		_places.pop_front()
	_draw_sheet(at)


func _draw_sheet(head: Vector3) -> void:
	_sheet.clear_surfaces()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if _places.size() < 2 or camera == null:
		return
	global_transform = Transform3D.IDENTITY
	var eye := camera.global_position
	var last := _places.size() - 1
	_sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in last + 1:
		var at: Vector3 = _places[i][0] if i < last else head
		var next: Vector3 = _places[mini(i + 1, last)][0] if i < last - 1 else head
		var before: Vector3 = _places[maxi(i - 1, 0)][0]
		var side := (next - before).cross(eye - at).normalized() * width * 0.5
		var old := clampf(float(_places[i][1]) / life, 0.0, 1.0)
		_sheet.surface_set_uv(Vector2(old, 0.0))
		_sheet.surface_add_vertex(at + side)
		_sheet.surface_set_uv(Vector2(old, 1.0))
		_sheet.surface_add_vertex(at - side)
	_sheet.surface_end()
