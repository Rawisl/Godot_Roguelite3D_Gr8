class_name AllyPortrait
extends Control
## One ally under the commander's avatar: its face in a ring of its HP, its level and the lives left on its card. Dragging
## the face to the field sends the ally there; the buttons beside it let the ally hunt all over the map (Auto) or rest in
## the fortress quarter. A fallen ally shows grey with the seconds until it is back, one without a life left stays grey and takes no more orders. It only asks (EventBus); AllySquad decides.

const FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
## Pixels the mouse moves with the button down before it counts as a drag.
const DRAG_FROM := 8.0

@export var back_color := Color("#0b0a09")
@export var track_color := Color("#3a0d12")
@export var hp_color := Color("#4fd07a")
@export var low_color := Color("#ff4a3d")
@export var rim_color := Color("#c99a3d")
@export var text_color := Color("#ffffff")
@export var ink_color := Color("#120d0a")
@export var fallen_shade := Color(0.35, 0.35, 0.4)
## The face of an ally that will not come back.
@export var lost_shade := Color(0.16, 0.16, 0.18)
@export var lives_color := Color("#b3282d")
@export var ghost_alpha := 0.7
@export var hp_width := 7.0
@export_range(0.0, 1.0) var low_share := 0.25

var slot := 0
var data: AllyData
var level := 1
var lives := 1

var _share := 1.0
var _back_at := -1.0
var _pressed_at := Vector2.INF
var _dragging := false
var _shown_seconds := -1

@onready var _face: Control = %Face
@onready var _ghost: Control = %Ghost
@onready var _auto: Button = %Auto
@onready var _rest: Button = %Rest


func _ready() -> void:
	_face.draw.connect(_draw_face)
	_face.gui_input.connect(_on_face_input)
	_ghost.draw.connect(_draw_ghost)
	EventBus.ally_hp_changed.connect(_on_hp_changed)
	EventBus.ally_fell.connect(_on_fell)
	EventBus.ally_returned.connect(_on_returned)
	EventBus.ally_upgraded.connect(_on_upgraded)
	EventBus.ally_auto_changed.connect(_on_auto_changed)
	EventBus.ally_rest_changed.connect(_on_rest_changed)
	_rest.text = tr(&"hud.ally.rest")
	_rest.tooltip_text = UiFormat.tr_fmt(&"hud.ally.rest_tip", {"pct": UiFormat.num(AllyHero.RULES.rest_heal * 100.0)})
	_rest.toggled.connect(func(on: bool) -> void: EventBus.ally_rest_requested.emit(slot, on))
	_auto.text = tr(&"hud.ally.auto")
	_auto.tooltip_text = tr(&"hud.ally.auto_tip")
	_auto.toggled.connect(func(on: bool) -> void: EventBus.ally_auto_requested.emit(slot, on))
	EventBus.ally_lives_changed.connect(_on_lives_changed)


func show_ally(p_slot: int, p_data: AllyData) -> void:
	slot = p_slot
	data = p_data
	_back_at = -1.0
	_refresh()


func is_fallen() -> bool:
	return _back_at >= 0.0 or is_lost()


## True once its last life is gone.
func is_lost() -> bool:
	return lives <= 0


func seconds_left() -> int:
	return maxi(ceili(_back_at - TimeManager.game_time - 0.001), 0) if _back_at >= 0.0 else 0


func _process(_delta: float) -> void:
	if is_fallen() and seconds_left() != _shown_seconds:
		_shown_seconds = seconds_left()
		_face.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_VISIBILITY_CHANGED:
		_stop_drag()


func _on_face_input(event: InputEvent) -> void:
	if is_lost():
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_face.accept_event()
		if button.pressed:
			_pressed_at = button.global_position
		elif _dragging:
			var over_face := _face.get_global_rect().has_point(button.global_position)
			_finish_drag()
			if over_face:
				EventBus.ally_move_cancelled.emit()
			else:
				EventBus.ally_move_requested.emit(slot, button.global_position)
		else:
			_pressed_at = Vector2.INF
	elif button != null and button.button_index == MOUSE_BUTTON_RIGHT and button.pressed and _dragging:
		_face.accept_event()
		_stop_drag()
	elif event is InputEventMouseMotion and _pressed_at.is_finite():
		var at := (event as InputEventMouseMotion).global_position
		if not _dragging and at.distance_to(_pressed_at) >= DRAG_FROM:
			_dragging = true
			_ghost.show()
		if _dragging:
			_ghost.global_position = at - _ghost.size * 0.5
			EventBus.ally_move_dragged.emit(slot, at)


func _stop_drag() -> void:
	if _dragging:
		_finish_drag()
		EventBus.ally_move_cancelled.emit()
	_pressed_at = Vector2.INF


func _finish_drag() -> void:
	_dragging = false
	_pressed_at = Vector2.INF
	_ghost.hide()


func _on_hp_changed(p_slot: int, hp: int, max_hp: int) -> void:
	if p_slot == slot:
		_share = clampf(float(hp) / maxf(max_hp, 1.0), 0.0, 1.0)
		_face.queue_redraw()


func _on_fell(p_slot: int, seconds: float) -> void:
	if p_slot == slot:
		_back_at = TimeManager.game_time + seconds if seconds >= 0.0 else -1.0
		_refresh()


func _on_lives_changed(p_slot: int, p_lives: int) -> void:
	if p_slot == slot:
		lives = p_lives
		if is_lost():
			_stop_drag()
		_refresh()


func _on_returned(p_slot: int) -> void:
	if p_slot == slot:
		_back_at = -1.0
		_refresh()


func _on_upgraded(p_slot: int, p_level: int, _next_cost: int) -> void:
	if p_slot == slot:
		level = p_level
		_refresh()


func _on_rest_changed(p_slot: int, on: bool) -> void:
	if p_slot == slot:
		_rest.set_pressed_no_signal(on)


func _on_auto_changed(p_slot: int, on: bool) -> void:
	if p_slot == slot:
		_auto.set_pressed_no_signal(on)


func _refresh() -> void:
	if data == null:
		return
	_face.tooltip_text = UiFormat.tr_fmt(&"hud.ally.lost_tip" if is_lost() else &"hud.ally.tip",
			{"name": tr(data.name_key), "level": level, "lives": lives})
	_auto.disabled = is_lost()
	_rest.disabled = is_fallen()
	_face.queue_redraw()


func _draw_face() -> void:
	if data == null:
		return
	var centre := _face.size * 0.5
	var radius := _face.size.x * 0.5
	_face.draw_circle(centre, radius, back_color, true, -1.0, true)
	_draw_picture(_face, radius - hp_width - 3.0, lost_shade if is_lost() else fallen_shade if is_fallen() else Color.WHITE)
	var ring := radius - hp_width * 0.5 - 2.0
	_face.draw_arc(centre, ring, 0.0, TAU, 64, track_color, hp_width, true)
	if _share > 0.0 and not is_fallen():
		_face.draw_arc(centre, ring, -PI * 0.5, -PI * 0.5 + TAU * _share, 64,
				low_color if _share <= low_share else hp_color, hp_width, true)
	_face.draw_arc(centre, radius - 1.0, 0.0, TAU, 64, rim_color, 2.0, true)
	if _back_at >= 0.0:
		_write(str(seconds_left()), centre, 30)
	_draw_badge(centre + Vector2.from_angle(PI * 0.75) * (radius - 6.0), str(level), ink_color)
	_draw_badge(centre + Vector2.from_angle(PI * 0.25) * (radius - 6.0), str(lives), lives_color if lives > 0 else ink_color)


func _draw_badge(at: Vector2, text: String, fill: Color) -> void:
	_face.draw_circle(at, 13.0, fill, true, -1.0, true)
	_face.draw_arc(at, 13.0, 0.0, TAU, 32, rim_color, 2.0, true)
	_write(text, at, 15)


func _draw_ghost() -> void:
	if data != null:
		_draw_picture(_ghost, _ghost.size.x * 0.5, Color(1.0, 1.0, 1.0, ghost_alpha))


## The avatar cut to a disc, as the commander's.
func _draw_picture(on: Control, radius: float, tint: Color) -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var way := Vector2.from_angle(TAU * i / 48.0)
		points.append(on.size * 0.5 + way * radius)
		uvs.append(Vector2(0.5, 0.5) + way * 0.5)
	on.draw_colored_polygon(points, tint, uvs, data.avatar)


func _write(text: String, centre: Vector2, font_size: int) -> void:
	var box := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := centre + Vector2(-box.x * 0.5, FONT.get_ascent(font_size) * 0.5 - FONT.get_descent(font_size) * 0.5)
	_face.draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, ink_color)
	_face.draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)
