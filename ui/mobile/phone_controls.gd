extends Control
## Phone-only hit regions. SkillBar and WeaponSwapCell keep drawing their live run data.

const STRIKE := preload("res://art/icons/frontline_mode_icon.png")
const WALK := [&"move_left", &"move_right", &"move_up", &"move_down"]
const SKILLS := [&"skill_1", &"skill_2", &"skill_3"]
const RIM := Color("#e5c381")
const PLATE := Color(0.09, 0.075, 0.065, 0.68)
const TOOLS := [&"mode_switch", &"slot_wheel", &"battle_cry", &"character_status", &"emergency_repair",
	&"slot_highlight_toggle", &"show_ranges", &"camera_recenter"]

var _stick := Vector2.ZERO
var _attack := Vector2.ZERO
var _dash := Vector2.ZERO
var _drawer := ScrollContainer.new()
@onready var _dock: VBoxContainer = $"../DrawerMotion/Dock"
var _dash_seconds := 0
var _pause := Vector2.ZERO
var _more := Vector2.ZERO
var _tools := GridContainer.new()
var _range_button: Button
var _status_layout: Dictionary[Control, Transform2D] = {}
var _axis := Vector2.ZERO
var _factor := 1.0
var _fingers: Dictionary[int, StringName] = {}
var _swap_origin := Vector2.ZERO
var _swap_delta := Vector2.ZERO
var _swap: WeaponSwap
@onready var _skills: Control = $"../SkillBar/ActiveRow"
@onready var _weapon: Control = $"../WeaponSwapCell"
@onready var _wheel: WeaponWheel = $"../WeaponWheel"
@onready var _toasts: Control = $"../AlertLayer/ToastColumn"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for slot: SkillCell in _skills.get_children():
		slot.set_key("")
	_weapon.get_node("KeyCap").hide()
	_weapon.get_node("Divider").hide()
	var motion := _dock.get_parent()
	motion.add_child(_drawer)
	_dock.reparent(_drawer, false)
	_dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dock.alignment = BoxContainer.ALIGNMENT_BEGIN
	for panel in _dock.get_children():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.visibility_changed.connect(_refresh_drawer)
	_refresh_drawer()
	_wheel.pointer = _wheel_point
	for part in ["StatusPlate", "FortressBar", "CommanderStatus", "XpBar", "ModeIndicator", "ResourceRow", "EmergencyRepair", "StatusRow"]:
		var control := get_parent().get_node(part) as Control
		_status_layout[control] = control.get_transform()
	_tools.columns = 2
	_tools.hide()
	add_child(_tools)
	for action: StringName in TOOLS:
		var button := Button.new()
		button.text = "phone." + String(action)
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(310, 108)
		button.add_theme_font_size_override("font_size", 38)
		button.pressed.connect(_tool_pressed.bind(action))
		if action == &"show_ranges":
			button.toggle_mode = true
			_range_button = button
		_tools.add_child(button)
	resized.connect(_layout)
	visibility_changed.connect(_reset)
	EventBus.pause_changed.connect(_reset.unbind(1))
	EventBus.state_changed.connect(_reset.unbind(2))
	EventBus.commander_mode_changed.connect(_reset.unbind(1))
	EventBus.skill_cooldown_changed.connect(_cooldown_changed)
	ScreenManager.dialog_context_changed.connect(_reset)
	_layout()

func _layout() -> void:
	_reset()
	var area := Rect2(Vector2.ZERO, size)
	if not OS.has_feature("web"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		safe.position -= Vector2(DisplayServer.window_get_position())
		var native_to_ui := size / Vector2(DisplayServer.window_get_size()).max(Vector2.ONE)
		var clipped := area.intersection(Rect2(safe.position * native_to_ui, safe.size * native_to_ui))
		if clipped.has_area():
			area = clipped
	var portrait := area.size.y > area.size.x
	var unit := minf(area.size.x * 0.14, area.size.y * 0.135)
	_factor = unit / 140.0
	var at := func(x: float, y: float) -> Vector2: return area.position + area.size * Vector2(x, y)
	_stick = at.call(0.16, 0.78 if not portrait else 0.87)
	_attack = at.call(0.915 if not portrait else 0.86, 0.795 if not portrait else 0.875)
	_dash = at.call(0.956 if not portrait else 0.921, 0.46)
	var angles := [182.0, 224.0, 267.0]
	for i in SKILLS.size():
		_place(_skills.get_child(i), _attack + Vector2.RIGHT.rotated(deg_to_rad(angles[i])) * 1.65 * unit, 0.96 * unit)
	_place(_weapon, _attack + Vector2(-2.75, 0.60) * unit, 0.89 * unit)
	_pause = at.call(0.967 if not portrait else 0.923, 0.082 if not portrait else 0.043)
	_more = _pause - Vector2(1.02 * unit, 0)
	_place($"../SpeedButtons", _more - Vector2(1.02 * unit, 0), 0.68 * unit)
	_place($"../HazardHud", _pause + Vector2(0, unit), 0.82 * unit)
	var status_ratio := area.size.x * (0.49 if portrait else 0.215) / 529.0
	for part: Control in _status_layout:
		var original := _status_layout[part]
		part.scale = original.get_scale() * status_ratio
		part.position = area.position + original.origin * status_ratio
	var wave_center: Vector2 = at.call(0.50, 0.14 if portrait else 0.082)
	_place($"../WaveCounter", wave_center, area.size.x * (0.30 if portrait else 0.15))
	_place($"../StartWaveButton", at.call(0.74 if portrait else 0.62, 0.14 if portrait else 0.082), 0.84 * unit)
	_place($"../WaveDeckSlot", at.call(0.10 if portrait else 0.057, 0.70 if portrait else 0.91), 0.84 * unit)
	var hint: Control = $"../TutorialHint"
	hint.scale = Vector2.ONE * minf(area.size.x * (0.73 if portrait else 0.24), area.size.y * 0.53) / maxf(hint.size.x, 1)
	hint.position = at.call(0.012, 0.23 if portrait else maxf(0.34, status_ratio * 245 / area.size.y))
	_layout_drawer(area, portrait)
	_tools.scale = Vector2.ONE * unit / 132.0
	_tools.reset_size()
	_tools.position = Vector2(area.end.x - 0.12 * unit - _tools.size.x * _tools.scale.x, _pause.y + 0.52 * unit)
	_toasts.global_position = Vector2(area.position.x + area.size.x * 0.51 - _toasts.size.x * 0.5, area.position.y + area.size.y * (0.54 if portrait else 0.36) - _toasts.size.y)
	queue_redraw()

func _layout_drawer(area: Rect2, portrait: bool) -> void:
	var width := area.size.x * (0.91 if portrait else 0.42)
	var height := area.size.y * 0.82
	var zoom := width / 460.0
	_drawer.scale = Vector2.ONE * zoom
	_drawer.size = Vector2(width, height) / zoom
	_drawer.position = area.end - Vector2(width + area.size.x * 0.025, height + area.size.y * 0.035)

func _refresh_drawer() -> void:
	_drawer.visible = _dock.get_children().any(func(p: Node) -> bool: return p.visible)
	_drawer.scroll_vertical = 0

func _place(cell: Control, center: Vector2, diameter: float) -> void:
	cell.scale = Vector2.ONE * diameter / cell.size.x
	cell.global_position = center - cell.size * cell.scale * 0.5

func _draw() -> void:
	draw_circle(_stick, 135 * _factor, PLATE, true, -1, true)
	draw_arc(_stick, 135 * _factor, 0, TAU, 64, Color(RIM, 0.52), 3 * _factor, true)
	var knob := _stick + _axis * 72 * _factor
	draw_circle(knob, 56 * _factor, Color("#665541d4"), true, -1, true)
	draw_arc(knob, 56 * _factor, 0, TAU, 48, RIM, 3 * _factor, true)
	var radius := 103 * _factor
	draw_circle(_attack, radius, PLATE.lightened(0.25) if _fingers.values().has(&"attack") else PLATE, true, -1, true)
	draw_arc(_attack, radius, 0, TAU, 64, RIM, 5 * _factor, true)
	var icon_size := Vector2.ONE * radius * 1.45
	draw_texture_rect(STRIKE, Rect2(_attack - icon_size * 0.5, icon_size), false)
	_disc(_dash, 69, &"dodge")
	var font := get_theme_default_font()
	var px := maxi(1, roundi(42 * _factor))
	draw_string(font, _dash + Vector2(-69 * _factor, (font.get_ascent(px) - font.get_descent(px)) * 0.5),
		str(_dash_seconds) if _dash_seconds > 0 else tr("phone.dodge"), HORIZONTAL_ALIGNMENT_CENTER, 138 * _factor, px, RIM)
	_disc(_pause, 47, &"pause")
	for x in [-15, 5]:
		draw_rect(Rect2(_pause + Vector2(x, -18) * _factor, Vector2(10, 36) * _factor), RIM)
	_disc(_more, 47, &"tools")
	for x in [-20, 0, 20]:
		draw_circle(_more + Vector2(x, 0) * _factor, 5.5 * _factor, RIM, true, -1, true)

func _cooldown_changed(id: StringName, remaining: float, _total: float) -> void:
	if id == &"dodge":
		_dash_seconds = ceili(remaining)
		queue_redraw()

func _disc(center: Vector2, radius: float, action: StringName) -> void:
	var lit := _fingers.values().has(action) or (action == &"tools" and _tools.visible)
	draw_circle(center, radius * _factor, PLATE.lightened(0.24) if lit else PLATE, true, -1, true)
	draw_arc(center, radius * _factor, 0, TAU, 48, RIM, 3 * _factor, true)

func _region(point: Vector2) -> StringName:
	if point.distance_to(_pause) <= 61 * _factor:
		return &"pause"
	if point.distance_to(_more) <= 61 * _factor:
		return &"tools"
	if point.distance_to(_dash) <= 70 * _factor:
		return &"dodge"
	if point.distance_to(_stick) <= 138 * _factor:
		return &"walk"
	if point.distance_to(_attack) <= 105 * _factor:
		return &"attack"
	for i in SKILLS.size():
		var cell := _skills.get_child(i) as Control
		if cell.is_visible_in_tree() and _inside_cell(cell, point):
			return SKILLS[i]
	if _weapon.is_visible_in_tree() and _inside_cell(_weapon, point):
		return &"weapon_swap"
	return &""

func _inside_cell(cell: Control, point: Vector2) -> bool:
	var rect := cell.get_global_rect()
	return (get_global_transform() * point).distance_to(rect.get_center()) <= rect.size.x * 0.5

func _has_point(point: Vector2) -> bool:
	return is_node_ready() and not _region(point).is_empty()

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventScreenTouch or not event.pressed or event.canceled:
		return
	var action := _region(event.position)
	if action.is_empty() or _fingers.values().has(action) or TimeManager.is_paused or ScreenManager.has_dialog():
		return
	accept_event()
	_fingers[event.index] = action
	match action:
		&"pause":
			GameState.open_pause()
		&"tools":
			_tools.visible = not _tools.visible
		&"walk":
			_move(event.position)
		&"weapon_swap":
			_swap_origin = event.position
			_swap_delta = Vector2.ZERO
			var commander := get_tree().get_first_node_in_group(&"commander")
			_swap = commander.get_node_or_null("WeaponSwap") as WeaponSwap if commander != null else null
			if _swap != null:
				_swap.press()
		_:
			_press_action(action)
	queue_redraw()

func _tool_pressed(action: StringName) -> void:
	_tools.hide()
	queue_redraw()
	if TimeManager.is_paused or ScreenManager.has_dialog():
		return
	match action:
		&"show_ranges":
			if _range_button.button_pressed:
				Input.action_press(action)
			else:
				Input.action_release(action)
		_:
			_press_action(action)

func _press_action(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)

## Track the original finger even after it leaves the circular hit region.
func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenDrag or event is InputEventScreenTouch):
		return
	var action: StringName = _fingers.get(event.index, &"")
	if action.is_empty():
		return
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if action == &"weapon_swap":
		_swap_delta = (point - _swap_origin) / _factor
		if _wheel.visible:
			_wheel.hover_at(_wheel_point())
	if event is InputEventScreenDrag:
		if action == &"walk":
			_move(point)
	elif not event.pressed or event.canceled:
		_fingers.erase(event.index)
		if action == &"walk":
			_set_axis(Vector2.ZERO)
		elif action == &"weapon_swap" and is_instance_valid(_swap):
			if event.canceled:
				_swap.cancel()
			else:
				_swap.release()
		queue_redraw()
	get_viewport().set_input_as_handled()

func _wheel_point() -> Vector2:
	return _wheel.size * 0.5 + (_swap_delta * 2.0).limit_length(_wheel.outer_radius - 1.0)

func _move(point: Vector2) -> void:
	var axis := ((point - _stick) / (95 * _factor)).limit_length(1)
	_set_axis(axis if axis.length() >= 0.12 else Vector2.ZERO)

func _set_axis(axis: Vector2) -> void:
	_axis = axis
	var strengths := [-axis.x, axis.x, -axis.y, axis.y]
	for i in WALK.size():
		if strengths[i] > 0:
			Input.action_press(WALK[i], strengths[i])
		else:
			Input.action_release(WALK[i])
	queue_redraw()

func _reset() -> void:
	_tools.hide()
	if is_instance_valid(_range_button) and _range_button.button_pressed:
		_range_button.set_pressed_no_signal(false)
		Input.action_release(&"show_ranges")
	if _fingers.values().has(&"walk"):
		_set_axis(Vector2.ZERO)
	if is_instance_valid(_swap):
		_swap.cancel()
	_fingers.clear()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		_reset()
