extends Node3D
## Ground lab of the dark point map. Run with F6. The real level with a panel to set how long the tracks of the lanes
## are and the colours of the tracks, of the trodden ground round the barrier, of the spawn zones and of the floor beyond. Everything
## changes at once; Save writes the values into the materials the game uses, Undo goes back to what was last saved.
## The wheel zooms, dragging with the right button moves the view. The buttons at the bottom put the lanes to sleep or
## wake them, and take the dark away.

const LEVEL := preload("res://levels/dark_point/dark_point_level.tscn")
const FLOOR := "res://art/materials/dark_point_floor.tres"
const ROAD := "res://art/materials/dark_point_road.tres"
const GLOW := "res://art/materials/dark_point_lane_glow.tres"
const RUNE := "res://art/materials/dark_point_lane_rune.tres"
const CLAWS := "res://art/materials/dark_point_claws.tres"
const PAVING := "res://art/materials/dark_point_paving.tres"
const DRAG := "res://art/materials/dark_point_drag.tres"
## Everything that is drawn over the ground has to know its colours.
const GROUND: Array[String] = [FLOOR, ROAD, CLAWS, PAVING, DRAG]
const CRACKED: Array[String] = [FLOOR, ROAD, CLAWS, PAVING, DRAG, GLOW]
const FLAME := "res://art/materials/dark_point_lane_flame.tres"
## Metres of a whole lane, and the radius of the trodden and of the burnt ground as a share of their size.
const LANE_LONG := 44.7
const HUB_SHARE := 0.375
const SPAWN_SHARE := 0.4
const PANEL_WIDTH := 330.0
const ZOOM := Vector2(12.0, 130.0)

## Title of a group, then its knobs: label, the parameter, the files that hold it, and a slider's range.
const KNOBS: Array[Array] = [
	["Lane track"],
	["Length (m)", &"length", [], Vector2(4.0, LANE_LONG)],
	["Gap to the barrier (m)", &"gap", [], Vector2(0.0, 25.0)],
	["Dark colour", &"track_dark", [ROAD]],
	["Light colour", &"track_light", [ROAD]],
	["Lane with enemies"],
	["Colour", &"color", [GLOW, RUNE]],
	["Flames", &"edge_color", [FLAME]],
	["Cracks", &"smoulder", [GLOW], Vector2(0.0, 1.5)],
	["Running light", &"surge", [GLOW], Vector2(0.0, 2.0)],
	["Ground centre"],
	["Radius (m)", &"radius", [], Vector2(8.0, 30.0)],
	["Dark colour", &"hub_dark", GROUND],
	["Light colour", &"hub_light", GROUND],
	["Spawn zone"],
	["Radius (m)", &"spawn_radius", [], Vector2(4.0, 14.0)],
	["Dark colour", &"spawn_dark", GROUND],
	["Light colour", &"spawn_light", GROUND],
	["Vein colour", &"spawn_vein", GROUND],
	["Ground beyond"],
	["Dark colour", &"ground_dark", GROUND],
	["Light colour", &"ground_light", GROUND],
	["Cracks"],
	["Depth (m)", &"crack_depth", CRACKED, Vector2(0.0, 0.2)],
	["Lit edges", &"relief", CRACKED, Vector2(0.0, 3.0)],
	["Dark bottom", &"crack_shade", GROUND, Vector2(0.0, 1.0)],
	["Ash and scorch"],
	["Ash", &"ash_amount", GROUND, Vector2(0.0, 1.0)],
	["Ash colour", &"ash", GROUND],
	["Scorch", &"scorch_amount", GROUND, Vector2(0.0, 1.0)],
	["Scorch colour", &"scorch", GROUND],
	["Claw marks, paving, blood"],
	["Claws deep", &"depth_share", [CLAWS], Vector2(0.0, 3.0)],
	["Paving colour", &"mark_light", [PAVING]],
	["Blood colour", &"stain", [DRAG]],
]

var _level: Node3D
var _camera: Camera3D
var _status: Label
## Knob -> its slider or colour button.
var _inputs: Dictionary[StringName, Control] = {}
## File -> parameter -> value, changed since the last save.
var _unsaved: Dictionary[String, Dictionary] = {}
## The same, as they were at the last save.
var _saved: Dictionary[String, Dictionary] = {}
var _filling := false


func _ready() -> void:
	_level = LEVEL.instantiate()
	add_child(_level)
	var game_camera := get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 40.0
	_camera.far = 400.0
	add_child(_camera)
	_camera.global_basis = game_camera.global_basis
	_camera.global_position = game_camera.global_basis.z * 90.0
	_camera.make_current()
	for knob in KNOBS:
		if knob.size() > 1:
			for file: String in knob[2]:
				_remember(file, knob[1])
	for file in [ROAD, GLOW]:
		_remember(file, &"track_start")
		_remember(file, &"track_end")
	for file in GROUND:
		_remember(file, &"hub_size")
		_remember(file, &"spawn_size")
	_build_panel()
	_fill()
	_wake(1.0)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := 0.9 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1
		_camera.size = clampf(_camera.size * step, ZOOM.x, ZOOM.y)
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		var metres := _camera.size / get_viewport().get_visible_rect().size.y
		var basis_now := _camera.global_basis
		_camera.global_position += (basis_now.y * motion.relative.y - basis_now.x * motion.relative.x) * metres


#region Values
func _material(file: String) -> ShaderMaterial:
	return load(file) as ShaderMaterial


func _remember(file: String, parameter: StringName) -> void:
	_saved.get_or_add(file, {})[parameter] = _material(file).get_shader_parameter(parameter)


func _put(file: String, parameter: StringName, value: Variant) -> void:
	_material(file).set_shader_parameter(parameter, value)
	_unsaved.get_or_add(file, {})[parameter] = value


## What a knob shows now, read back from the materials.
func _read(knob: Array) -> Variant:
	var from: float = _material(ROAD).get_shader_parameter(&"track_start")
	var to: float = _material(ROAD).get_shader_parameter(&"track_end")
	match knob[1]:
		&"length":
			return to - from
		&"gap":
			return LANE_LONG - to
		&"radius":
			return float(_material(FLOOR).get_shader_parameter(&"hub_size")) * HUB_SHARE
		&"spawn_radius":
			return float(_material(FLOOR).get_shader_parameter(&"spawn_size")) * SPAWN_SHARE
	return _material(knob[2][0]).get_shader_parameter(knob[1])


func _change(knob: Array, value: Variant) -> void:
	if _filling:
		return
	match knob[1]:
		&"length", &"gap":
			_set_span()
		&"radius":
			for file in GROUND:
				_put(file, &"hub_size", snappedf(float(value) / HUB_SHARE, 0.1))
		&"spawn_radius":
			for file in GROUND:
				_put(file, &"spawn_size", snappedf(float(value) / SPAWN_SHARE, 0.1))
		_:
			for file: String in knob[2]:
				_put(file, knob[1], value)
	_lay_guides()
	_status.text = "Not saved"


## The track ends short of the barrier by the gap and runs its length back from there.
func _set_span() -> void:
	var to := LANE_LONG - (_inputs[&"gap"] as HSlider).value
	var from := maxf(0.0, to - (_inputs[&"length"] as HSlider).value)
	for file in [ROAD, GLOW]:
		_put(file, &"track_start", snappedf(from, 0.1))
		_put(file, &"track_end", snappedf(to, 0.1))


func _lay_guides() -> void:
	for lane in get_tree().get_nodes_in_group(&"lane_curve"):
		(lane.get_node(^"Guide") as LaneGuide).rebuild()


## Writes only the changed lines, so the rest of each file stays as it is.
func _save() -> void:
	for file in _unsaved:
		var text := FileAccess.get_file_as_string(file)
		for parameter: StringName in _unsaved[file]:
			text = with_value(text, parameter, _unsaved[file][parameter])
			_saved[file][parameter] = _unsaved[file][parameter]
		var out := FileAccess.open(file, FileAccess.WRITE)
		if out == null:
			_status.text = "Could not write %s" % file
			return
		out.store_string(text)
		out.close()
	_unsaved.clear()
	_status.text = "Saved"


## The text of a material with one shader parameter set.
static func with_value(text: String, parameter: StringName, value: Variant) -> String:
	var shown := String.num(value, 3) if value is float else var_to_str(value)
	if value is Color:
		shown = "Color(%s, %s, %s, 1)" % [snappedf(value.r, 0.001), snappedf(value.g, 0.001), snappedf(value.b, 0.001)]
	var line := "shader_parameter/%s = %s" % [parameter, shown]
	var old := RegEx.create_from_string("(?m)^shader_parameter/%s = .*$" % parameter)
	if old.search(text) != null:
		return old.sub(text, line)
	return text.rstrip("\n") + "\n" + line + "\n"


func _undo() -> void:
	for file in _saved:
		for parameter: StringName in _saved[file]:
			_material(file).set_shader_parameter(parameter, _saved[file][parameter])
	_unsaved.clear()
	_fill()
	_lay_guides()
	_status.text = "Back to the last save"
#endregion


#region Panel
func _build_panel() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.custom_minimum_size.x = PANEL_WIDTH
	layer.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for knob in KNOBS:
		if knob.size() == 1:
			rows.add_child(HSeparator.new())
			rows.add_child(_label(knob[0], 20))
		else:
			rows.add_child(_knob_row(knob))
	rows.add_child(HSeparator.new())
	rows.add_child(_label("View", 20))
	rows.add_child(_button_row({"Asleep": _wake.bind(false), "Enemies": _wake.bind(true)}))
	rows.add_child(_button_row({"Dark on / off": _toggle_dark}))
	rows.add_child(HSeparator.new())
	rows.add_child(_button_row({"Save": _save, "Undo": _undo}))
	_status = _label("", 16)
	rows.add_child(_status)


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", size)
	return label


func _knob_row(knob: Array) -> Control:
	var row := HBoxContainer.new()
	var title := _label(knob[0], 15)
	title.custom_minimum_size.x = 150.0
	row.add_child(title)
	if knob.size() == 3:
		var picker := ColorPickerButton.new()
		picker.edit_alpha = false
		picker.custom_minimum_size = Vector2(120.0, 28.0)
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.color_changed.connect(func(color: Color) -> void: _change(knob, color))
		row.add_child(picker)
		_inputs[knob[1]] = picker
		return row
	var slider := HSlider.new()
	slider.min_value = knob[3].x
	slider.max_value = knob[3].y
	slider.step = 0.01 if knob[3].y <= 3.0 else 0.1
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number := _label(str(slider.value), 15)
	number.custom_minimum_size.x = 44.0
	slider.value_changed.connect(func(value: float) -> void:
		number.text = str(snappedf(value, slider.step))
		_change(knob, value))
	row.add_child(slider)
	row.add_child(number)
	_inputs[knob[1]] = slider
	return row


func _button_row(buttons: Dictionary) -> Control:
	var row := HBoxContainer.new()
	for text: String in buttons:
		var button := Button.new()
		button.text = text
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(buttons[text])
		row.add_child(button)
	return row


## Shows the materials' values on the panel without changing them.
func _fill() -> void:
	_filling = true
	for knob in KNOBS:
		if knob.size() == 1:
			continue
		var input := _inputs[knob[1]]
		if input is ColorPickerButton:
			(input as ColorPickerButton).color = _read(knob)
		else:
			(input as HSlider).value = _read(knob)
	_filling = false
#endregion


#region View
func _wake(awake: bool) -> void:
	for lane in get_tree().get_nodes_in_group(&"lane_curve"):
		var guide := lane.get_node(^"Guide") as LaneGuide
		guide.go_out()
		if awake:
			guide.light_up()


func _toggle_dark() -> void:
	var overlay := DarknessRule.find(get_tree()).overlay
	overlay.layers = 0 if overlay.layers != 0 else 1
#endregion
