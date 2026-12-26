class_name DialogueBalloon
extends CanvasLayer
## Conversation UI on top of Dialogue Manager, in three looks still to be chosen between:
## an oak board with a shield portrait, a parchment strip, and a bubble over the
## speaker's head.
## While it is open every key and click is its own: any of them finishes the typing, then moves on.
## With replies up, W/S or the arrows pick one and E, Space, Enter or a click on it answers. Esc
## leaves the conversation.

signal line_shown(speaker: String)
signal closed

enum Look { BOARD, PARCHMENT, BUBBLE }

## Holds every balloon with a conversation open.
const OPEN_GROUP := &"dialogue_open"
## The camera lets the pointer go for anything in this group.
const CURSOR_GROUP := &"frees_cursor"

const LOOK_NAMES: Array[String] = ["Bảng gỗ + huy hiệu chân dung", "Dải giấy da", "Bong bóng trên đầu"]
const THEME := preload("res://ui/screens/wood_theme_vi.tres")
const SERIF := preload("res://ui/theme/fonts/castle_serif_vi.tres")
const BODY := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")

const CREAM := Color("#fbf1d6")
const GOLD := Color("#e8c25a")
const INK := Color("#4a2108")
const PARCHMENT := Color("#f0d6a6")
const SHEET := Color(0.09, 0.066, 0.043, 0.94)
const SHEET_EDGE := Color(0.54, 0.41, 0.25)
const WOOD := Color("#62432e")

var look := Look.BOARD
## Returns the screen point above a speaker's head, for the bubble.
var anchor_of := Callable()
## Speaker name to the picture in the wood board's shield.
var portraits: Dictionary[String, Texture2D] = {}

var _resource: DialogueResource
## Extra places the lines look their {{names}} up in.
var _states: Array = []
var _line: DialogueLine
var _root: Control
var _box: PanelContainer
var _label: DialogueLabel
var _replies: VBoxContainer
var _more: Label
var _tail: Polygon2D
var _busy := false


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = THEME
	add_child(_root)


func is_open() -> bool:
	return _resource != null


static func any_open(tree: SceneTree) -> bool:
	return tree.get_first_node_in_group(OPEN_GROUP) != null


func start(resource: DialogueResource, title := "start", states: Array = []) -> void:
	_resource = resource
	_states = states
	add_to_group(OPEN_GROUP)
	add_to_group(CURSOR_GROUP)
	_go(title)


func close() -> void:
	if _resource == null:
		return
	_resource = null
	_line = null
	remove_from_group(OPEN_GROUP)
	remove_from_group(CURSOR_GROUP)
	_clear()
	closed.emit()


func set_look(value: Look) -> void:
	look = value
	if _line != null:
		_show_line(false)


func _go(id: String) -> void:
	_busy = true
	var next: DialogueLine = await _resource.get_next_dialogue_line(id, _states) if _resource != null else null
	_busy = false
	if _resource == null:
		return
	if next == null:
		close()
		return
	_line = next
	_show_line(true)
	line_shown.emit(_line.character)


func _clear() -> void:
	for child in _root.get_children():
		_root.remove_child(child)
		child.queue_free()
	_box = null
	_tail = null


func _show_line(typed: bool) -> void:
	var opening := _box == null
	_clear()
	match look:
		Look.BOARD:
			_build_board()
		Look.PARCHMENT:
			_build_parchment()
		Look.BUBBLE:
			_build_bubble()
	if opening:
		_box.modulate.a = 0.0
		create_tween().tween_property(_box, ^"modulate:a", 1.0, 0.18)
	_label.dialogue_line = _line
	_label.finished_typing.connect(_on_typed)
	if typed:
		_label.type_out()
	else:
		_label.visible_ratio = 1.0
		_on_typed()


func _build_board() -> void:
	var board := DialogueWoodBoard.new()
	board.speaker = _line.character
	board.portrait = portraits.get(_line.character)
	_root.add_child(board)
	_box = board
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_bottom = -30
	_box.custom_minimum_size = Vector2(1580, 272)

	var column := _column(board)
	_add_text(column, CREAM, 29)
	_add_footer(column, CREAM, Color("#2f2117"))
	_more.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END


func _build_parchment() -> void:
	var style := _style(PARCHMENT, WOOD, 6, 6, 34, 18)
	style.border_width_left = 18
	style.border_width_right = 18
	_box = _panel(style)
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_bottom = -30
	_box.custom_minimum_size = Vector2(940, 150)

	var column := _column(_box)
	column.add_child(_name_label(30, Color("#8a2f14")))
	_add_text(column, INK, 26)
	_add_footer(column, INK, Color("#e3c48c"))


func _build_bubble() -> void:
	_box = _panel(_style(PARCHMENT, INK, 3, 18, 22, 14))
	_box.custom_minimum_size = Vector2(520, 0)
	var column := _column(_box)
	column.add_child(_name_label(26, Color("#8a2f14")))
	_add_text(column, INK, 23)
	_add_footer(column, INK, Color("#e3c48c"))

	_tail = Polygon2D.new()
	_tail.polygon = PackedVector2Array([Vector2(-16, 0), Vector2(16, 0), Vector2(0, 22)])
	_tail.color = INK
	_root.add_child(_tail)
	_place_bubble()


func _process(_delta: float) -> void:
	if _box != null and look == Look.BUBBLE:
		_place_bubble()


func _place_bubble() -> void:
	if not anchor_of.is_valid() or _line == null:
		return
	var head: Vector2 = anchor_of.call(_line.character)
	_box.size = _box.get_combined_minimum_size()
	var view := _root.get_viewport_rect().size
	var place := head - Vector2(_box.size.x * 0.5, _box.size.y + 24)
	_box.position = place.clamp(Vector2(16, 16), view - _box.size - Vector2(16, 16))
	_tail.position = Vector2(clampf(head.x, _box.position.x + 30, _box.position.x + _box.size.x - 30),
			_box.position.y + _box.size.y - 1)


func _panel(style: StyleBox) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", style)
	_root.add_child(panel)
	return panel


func _column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(column)
	return column


func _style(fill: Color, edge: Color, border: int, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 8
	style.shadow_offset = Vector2(3, 5)
	return style


func _name_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = _line.character
	label.add_theme_font_override(&"font", SERIF)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_constant_override(&"outline_size", 0)
	return label


func _add_text(column: VBoxContainer, color: Color, font_size: int) -> void:
	_label = DialogueLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_label.skip_action = &""
	_label.add_theme_font_override(&"normal_font", BODY)
	_label.add_theme_font_size_override(&"normal_font_size", font_size)
	_label.add_theme_color_override(&"default_color", color)
	column.add_child(_label)


## The replies and the "go on" mark, both hidden until the line has been typed out.
func _add_footer(column: VBoxContainer, color: Color, plate: Color) -> void:
	_replies = VBoxContainer.new()
	_replies.add_theme_constant_override(&"separation", 6)
	_replies.visible = false
	column.add_child(_replies)
	for response in _line.responses:
		var button: Button = DialogueChoice.new() if look == Look.BOARD else Button.new()
		button.text = response.text
		button.disabled = not response.is_allowed
		button.mouse_entered.connect(button.grab_focus)
		button.pressed.connect(_go.bind(response.next_id))
		_replies.add_child(button)
		if button is DialogueChoice:
			continue
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_override(&"font", BODY)
		button.add_theme_font_size_override(&"font_size", 23)
		for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color",
				&"font_pressed_color", &"font_hover_pressed_color"]:
			button.add_theme_color_override(state, color)
		button.add_theme_constant_override(&"outline_size", 0)
		var idle := _style(plate, Color(plate, 0.0), 3, 6, 16, 5)
		var focused := _style(plate, Color("#c9502f"), 3, 6, 16, 5)
		for style in [idle, focused]:
			style.shadow_size = 0
		for state: StringName in [&"normal", &"disabled", &"pressed", &"hover"]:
			button.add_theme_stylebox_override(state, idle)
		button.add_theme_stylebox_override(&"focus", focused)

	_more = Label.new()
	_more.text = "▼"
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_more.add_theme_font_override(&"font", BODY)
	_more.add_theme_font_size_override(&"font_size", 19)
	_more.add_theme_color_override(&"font_color", Color(color, 0.7))
	_more.add_theme_constant_override(&"outline_size", 0)
	_more.modulate.a = 0.0
	column.add_child(_more)


func _on_typed() -> void:
	if _line.responses.is_empty():
		_more.modulate.a = 1.0
		return
	_more.visible = false
	_replies.visible = true
	(_replies.get_child(0) as Button).grab_focus()


func _advance() -> void:
	if _busy or _line == null:
		return
	if _label.is_typing:
		_label.skip_typing()
	elif _line.responses.is_empty():
		_go(_line.next_id)


## Presses stop here, so nothing else in the game answers them; releases go on, so nothing is left
## held down. A finger reaches this as the click made from its touch.
func _input(event: InputEvent) -> void:
	if _resource == null:
		return
	if event is InputEventScreenTouch and event.pressed:
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		_on_mouse(event)
	elif (event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction) \
			and event.is_pressed():
		_on_press(event)


func _on_mouse(click: InputEventMouseButton) -> void:
	if not click.pressed:
		return
	# A click on a reply is the reply's own.
	if _line != null and _replies.visible and _replies.get_children().any(
			func(reply: Control) -> bool: return reply.get_global_rect().has_point(click.position)):
		return
	get_viewport().set_input_as_handled()
	var wheel := click.button_index >= MOUSE_BUTTON_WHEEL_UP and click.button_index <= MOUSE_BUTTON_WHEEL_RIGHT
	if not wheel and _line != null and not _replies.visible:
		_advance()


func _on_press(event: InputEvent) -> void:
	var key := event as InputEventKey
	# The function keys belong to the window, and Alt and the system key to changing window.
	if key != null and (key.keycode >= KEY_F1 and key.keycode <= KEY_F12 or key.keycode in [KEY_ALT, KEY_META]):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
	elif _line == null:
		return
	elif not _replies.visible:
		_advance()
	else:
		# A stray key must not answer for the commander.
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused == null or focused.get_parent() != _replies:
			focused = _replies.get_child(0) as Button
		if _step_of(event) != 0:
			var count := _replies.get_child_count()
			(_replies.get_child(posmod(focused.get_index() + _step_of(event), count)) as Button).grab_focus()
		elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
			focused.pressed.emit()


func _step_of(event: InputEvent) -> int:
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		return -1
	if event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		return 1
	return 0
