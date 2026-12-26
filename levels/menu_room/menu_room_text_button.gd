extends Button

signal emphasis_changed

const HALF_HEIGHT := 0.084
const BADGE_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
@export_group("Colours")
## Outline around the 3D caption.
@export var caption_outline := Color(0.045, 0.035, 0.025, 0.75)
## Caption tint while selected.
@export var selected_tint := Color("#ffcc55")
## The red dot of a row that has something waiting: its fill, its dark rim and the ring that rises off it.
@export var badge_fill := Color("#d9363a")
@export var badge_rim := Color("#6b201c")
@export var badge_ring := Color("#ff5a5a")
## Radius of the dot in pixels, and the seconds one blink and ring take.
@export var badge_radius := 13.0
@export var badge_period := 1.3
## Where the middle of the dot sits, from the end of the caption, in pixels.
@export var badge_offset := Vector2(20.0, -8.0)
@export_group("")

## A red dot with a white "!" beside the caption, blinking, with a ring that rises off it, for a row that
## has something waiting.
var badge := false:
	set(value):
		badge = value
		set_process(value)
		queue_redraw()

var extra_half_height := 0.0
## A locked row: the caption shows at dimmed_alpha and never takes the selected tint.
var _dimmed := false
@export var dimmed_alpha := 0.4
var _base_y: float
var _camera: Camera3D
var _half_width: float
## Half the length of the caption itself, and where it ends on the screen, from the corner of the row.
var _half_caption: float
var _caption_end := Vector2.ZERO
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
	_half_caption = advance * _caption.pixel_size * 0.5
	set_row_offset(0.0)
	mouse_entered.connect(_hover)
	mouse_exited.connect(_refresh)
	focus_entered.connect(_refresh)
	focus_exited.connect(_refresh)


func _ready() -> void:
	set_process(badge)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not badge:
		return
	var phase := fposmod(TimeManager.real_time / badge_period, 1.0)
	var centre := _caption_end + badge_offset
	var blink := 0.75 + 0.25 * cos(phase * TAU)
	draw_arc(centre, badge_radius * (1.0 + phase * 1.1), 0.0, TAU, 40, Color(badge_ring, (1.0 - phase) * 0.9), 3.0, true)
	draw_circle(centre, badge_radius + 2.0, Color(badge_rim, blink), true, -1, true)
	draw_circle(centre, badge_radius, Color(badge_fill, blink), true, -1, true)
	var mark_size := int(badge_radius * 1.4)
	var mark_width := BADGE_FONT.get_string_size("!", HORIZONTAL_ALIGNMENT_CENTER, -1, mark_size).x
	draw_string(BADGE_FONT, centre + Vector2(-mark_width * 0.5, mark_size * 0.35), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, mark_size, Color.WHITE)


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
	_caption_end = _camera.unproject_position(_caption.to_global(Vector3(_half_caption, 0, 0))) - position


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
