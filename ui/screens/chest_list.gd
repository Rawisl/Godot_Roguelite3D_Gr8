class_name ChestList
extends Control
## The list of cards of the chest screen, drawn on a board of the room that is seen from the side: Face holds
## the real list, flat, and this draws its picture between four corners of the screen (chest_list.gdshader).
## Presses, drags and the wheel over the board go to the list, and the names of the cards come as tooltips.

const SHADER := preload("res://ui/screens/chest_list.gdshader")

## The picture is this many times finer than the screen, so the words stay sharp on the slanted board.
@export var sharpness := 1.35

## The board on the screen: upper left, upper right, lower right, lower left. Fewer than four: not in sight.
var corners := PackedVector2Array()
var _to_list := Basis()
var _material := ShaderMaterial.new()

@onready var _face: SubViewport = %Face
@onready var _scroll: ScrollContainer = %Scroll
@onready var _tiles: GridContainer = %Tiles


func _ready() -> void:
	_material.shader = SHADER
	_material.set_shader_parameter(&"list", _face.get_texture())
	material = _material


## The size of the flat list, in pixels of the screen.
func set_list_size(list_size: Vector2) -> void:
	var scale_to := get_viewport().get_screen_transform().get_scale().x * sharpness
	_face.size_2d_override = Vector2i(list_size)
	_face.size_2d_override_stretch = true
	_face.size = Vector2i(list_size * maxf(scale_to, 0.5))


## Where the board is on the screen now.
func lie_on(new_corners: PackedVector2Array) -> void:
	if new_corners == corners:
		return
	corners = new_corners
	if corners.size() == 4:
		_to_list = _square_to(corners).inverse()
		_material.set_shader_parameter(&"to_list", _to_list)
	queue_redraw()


## The box round the board on the screen.
func bounds() -> Rect2:
	var box := Rect2(corners[0], Vector2.ZERO) if corners.size() == 4 else Rect2()
	for corner in corners:
		box = box.expand(corner)
	return box


## The point of the flat list that is seen at a point of the screen.
func to_list(at: Vector2) -> Vector2:
	var on_list := _to_list * Vector3(at.x, at.y, 1.0)
	return Vector2(on_list.x, on_list.y) / on_list.z * Vector2(_face.size_2d_override)


func _draw() -> void:
	if corners.size() == 4:
		draw_colored_polygon(corners, Color.WHITE)


func _has_point(at: Vector2) -> bool:
	return corners.size() == 4 and Geometry2D.is_point_in_polygon(at, corners)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask == 0:
		return
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		var at: Vector2 = event.position
		var inside := event.duplicate() as InputEvent
		inside.position = to_list(at)
		if event is InputEventMouse:
			inside.global_position = inside.position
		if event is InputEventMouseMotion or event is InputEventScreenDrag:
			inside.relative = inside.position - to_list(at - event.relative)
		if event is InputEventMouseButton and event.pressed:
			# The list has not seen the pointer come: tell it what is under it before the press.
			var here := InputEventMouseMotion.new()
			here.position = inside.position
			here.global_position = inside.position
			_face.push_input(here, true)
		_face.push_input(inside, true)
		accept_event()


func _get_tooltip(at: Vector2) -> String:
	var on_list := to_list(at)
	if _scroll.get_global_rect().has_point(on_list):
		for tile: Control in _tiles.get_children():
			if tile.get_global_rect().has_point(on_list):
				return tile.tooltip_text
	return ""


## The perspective that lays the square from 0 to 1 on four corners.
static func _square_to(to: PackedVector2Array) -> Basis:
	var one := to[1] - to[2]
	var two := to[3] - to[2]
	var rest := to[0] - to[1] + to[2] - to[3]
	var area := one.x * two.y - two.x * one.y
	var g := (rest.x * two.y - two.x * rest.y) / area
	var h := (one.x * rest.y - rest.x * one.y) / area
	var across := to[1] - to[0] + g * to[1]
	var down := to[3] - to[0] + h * to[3]
	return Basis(Vector3(across.x, across.y, g), Vector3(down.x, down.y, h), Vector3(to[0].x, to[0].y, 1.0))
