class_name AllyPortrait
extends Control
## One ally under the commander's plate, on a small plate of the same make: its face with its level, its HP, the lives left
## on its card, and the buttons that let it hunt all over the map (Auto) or rest in the fortress quarter. Dragging the face
## to the field sends the ally there. While it is down the time until it is back takes the place of the buttons; without a
## life left the plate goes dim and takes no more orders. It only asks (EventBus); AllySquad decides.

const FONT := preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
## Pixels the mouse moves with the button down before it counts as a drag.
const DRAG_FROM := 8.0

@export_group("Plate")
@export var fill_color := Color8(63, 52, 44, 235)
@export var rim_color := Color8(247, 228, 191)
@export var rim_width := 3.0
@export var corner_cut := 12.0
@export_group("Face")
@export var back_color := Color("#0b0a09")
@export var fallen_shade := Color(0.35, 0.35, 0.4)
@export var ghost_alpha := 0.7
## Half the width of the level's diamond.
@export var gem := 13.0
@export var gem_color := Color("#e2b56a")
@export var ink_color := Color("#12111a")
@export var level_color := Color("#fff3c4")
@export_group("HP and lives")
@export var hp_rect := Rect2(80, 12, 122, 15)
@export var track_color := Color("#0b2816")
@export var hp_color := Color("#4fd07a")
@export var low_color := Color("#ff4a3d")
@export_range(0.0, 1.0) var low_share := 0.25
@export var heart_at := Vector2(219, 19.5)
@export var heart_half := 10.0
@export var heart_color := Color("#ff5a5a")
@export var no_heart_color := Color("#77706a")
@export_group("")
## The whole plate of an ally that will not come back.
@export var lost_shade := Color(0.62, 0.6, 0.6, 0.85)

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
@onready var _lives_label: Label = %Lives
@onready var _away: Label = %Away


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
		_show_away()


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
		queue_redraw()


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
	_auto.visible = not is_fallen()
	_rest.visible = not is_fallen()
	_lives_label.text = str(lives)
	modulate = lost_shade if is_lost() else Color.WHITE
	_show_away()
	_face.queue_redraw()
	queue_redraw()


## What stands in the place of the buttons while the ally is down.
func _show_away() -> void:
	_shown_seconds = seconds_left()
	_away.visible = is_fallen()
	_away.text = tr(&"hud.allies.lost") if is_lost() else UiFormat.tr_fmt(&"hud.ally.back_in", {"seconds": _shown_seconds})


## The plate, square where it meets the screen's edge as the commander's is, with the HP and the heart.
func _draw() -> void:
	var mesh := WoodMesh.new(get_canvas_item())
	var a := Vector2.ONE * rim_width * 0.5
	var b := size - a
	var plate := PackedVector2Array([a, Vector2(b.x - corner_cut, a.y), Vector2(b.x, a.y + corner_cut),
			Vector2(b.x, b.y - corner_cut), Vector2(b.x - corner_cut, b.y), Vector2(a.x, b.y)])
	mesh.fill(plate, fill_color)
	mesh.path(plate, rim_width, rim_color, true)
	mesh.fill(PlateHpBar._round(hp_rect.grow(2.0), 6.0), ink_color)
	mesh.fill(PlateHpBar._round(hp_rect, 4.5), track_color)
	if _share > 0.0 and not is_fallen():
		var color := low_color if _share <= low_share else hp_color
		var full := Rect2(hp_rect.position, Vector2(maxf(hp_rect.size.x * _share, 6.0), hp_rect.size.y))
		mesh.shaded(PlateHpBar._round(full, 4.5), color.lightened(0.25), color.darkened(0.2))
	HeartGlyph.paint(mesh, heart_at, heart_half, heart_color if lives > 0 else no_heart_color, ink_color)
	mesh.flush()

func _draw_face() -> void:
	if data == null:
		return
	var centre := _face.size * 0.5
	var radius := _face.size.x * 0.5
	_face.draw_circle(centre, radius, rim_color, true, -1.0, true)
	_face.draw_circle(centre, radius - 3.0, back_color, true, -1.0, true)
	_draw_picture(_face, radius - 4.0, fallen_shade if is_fallen() else Color.WHITE)
	var at := Vector2(centre.x, _face.size.y - gem * 0.55)
	_face.draw_colored_polygon(PlateLevel._gem(at, gem + 2.0), ink_color)
	_face.draw_colored_polygon(PlateLevel._gem(at, gem), gem_color)
	_face.draw_colored_polygon(PlateLevel._gem(at, gem - 3.0), ink_color)
	_write(str(level), at, 14)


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
	_face.draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, ink_color)
	_face.draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, level_color)
