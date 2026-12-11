extends Button

signal emphasis_changed

const HALF_HEIGHT := 0.084
@export_group("Colours")
## Outline around the 3D caption.
@export var caption_outline := Color(0.045, 0.035, 0.025, 0.75)
## Caption tint while selected.
@export var selected_tint := Color("#ffcc55")
@export_group("")

var extra_half_height := 0.0
## A locked row: the caption shows at dimmed_alpha and never takes the selected tint.
var _dimmed := false
@export var dimmed_alpha := 0.4
var _base_y: float
var _camera: Camera3D
var _half_width: float
var _selected := false
var _caption := Label3D.new()
var _motion: Tween
var _keyboard := false
var _hit_area := PackedVector2Array()


func bind_to_plane(plane: Node3D, camera: Camera3D, row_height: float) -> void:
	_caption.text = text
	_caption.font = get_theme_font(&"font")
	_caption.font_size = get_theme_font_size(&"font_size")
	_caption.pixel_size = 0.0027
	_caption.outline_size = 9
	_caption.outline_modulate = caption_outline
	_base_y = row_height
	_camera = camera
	_caption.position.y = row_height
	plane.add_child(_caption)
	visibility_changed.connect(func() -> void: _caption.visible = is_visible_in_tree())
	_caption.visible = is_visible_in_tree()
	# Project each row's padded corners with the same camera that draws the lettering.
	var advance := _caption.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _caption.font_size).x
	_half_width = maxf(advance * _caption.pixel_size * 0.6 + 0.045, 0.16)
	set_row_offset(0.0)
	mouse_entered.connect(_hover)
	mouse_exited.connect(_refresh)
	focus_entered.connect(_refresh)
	focus_exited.connect(_refresh)


func set_row_offset(offset: float) -> void:
	_caption.position.y = _base_y + offset
	_hit_area.clear()
	var bounds := Rect2()
	for corner: Vector2 in [Vector2(-1,1), Vector2(1,1), Vector2(1,-1), Vector2(-1,-1)]:
		var point := _caption.to_global(Vector3(corner.x * _half_width, corner.y * HALF_HEIGHT, 0))
		var screen := _camera.unproject_position(point)
		bounds = Rect2(screen, Vector2.ZERO) if _hit_area.is_empty() else bounds.expand(screen)
		_hit_area.append(screen)
	position = bounds.position
	size = bounds.size
	for i in range(_hit_area.size()):
		_hit_area[i] -= position


func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _hit_area)


func _hover() -> void:
	_keyboard = false
	grab_focus()
	_refresh()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if not _keyboard:
			_keyboard = true
			_refresh()
	elif event is InputEventMouseMotion and _keyboard:
		_keyboard = false
		_refresh()


func _refresh() -> void:
	if not is_instance_valid(_caption) or not _caption.is_inside_tree():
		return
	var selected := has_focus() and (_keyboard or is_hovered())
	if selected == _selected:
		return
	_selected = selected
	var tint := selected_tint if selected and not _dimmed else Color.WHITE
	if _dimmed:
		tint.a = dimmed_alpha
	if _motion:
		_motion.kill()
	_motion = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion.tween_method(_set_zoom, _caption.scale.x, 1.18 if selected else 1.0, 0.12)
	_motion.tween_property(_caption, ^"modulate", tint, 0.12)

func set_dimmed(dimmed: bool) -> void:
	_dimmed = dimmed
	_selected = not _selected
	_refresh()

func _set_zoom(zoom: float) -> void:
	_caption.scale = Vector3.ONE * zoom
	extra_half_height = HALF_HEIGHT * (zoom - 1.0)
	emphasis_changed.emit()
