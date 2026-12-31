extends Control
## Lab for the animation of the chest of the chest screen. Press F6: the chest stands in the middle and a
## panel on the right holds one control for every export of ChestStage, in its groups. Change a number,
## press Play, and the move runs with it. Loop plays open, rests, shuts, rests, and again, so you can watch
## while you change numbers. Copy puts the numbers you changed on the clipboard as lines of GDScript,
## ready to paste over the defaults in ui/screens/chest_stage.gd.
## Counts that build things once (the number of shafts, rays and floating lights) apply the next time the
## lab starts; every other number applies at once or at the next Play.

const TIERS: Array[String] = ["C", "B", "A", "S"]
const CHESTS: Array[StringName] = ChestScreen.CHEST_IDS
## Exports that are not tuned here.
const SKIPPED: Array[StringName] = [&"stage_size"]

var _stage: ChestStage
var _tier := 0
var _last := &"play"
var _loop := false
var _changed: Dictionary = {}
var _status: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.05, 0.05, 0.07)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	left.add_child(_build_toolbar())
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(middle)
	_stage = ChestStage.new()
	middle.add_child(_stage)
	_stage.setup(ChestData.load_chest(CHESTS[0]))
	_stage.finished.connect(_on_finished)
	_status = Label.new()
	_status.text = "Press Play."
	left.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	var params := VBoxContainer.new()
	params.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(params)
	_build_params(params)


func _build_toolbar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 8)
	for entry: Array in [["Play", _play], ["Close", _close], ["Skip", _skip], ["Reset", _reset], ["Copy changed", _copy]]:
		var button := Button.new()
		button.text = entry[0]
		button.pressed.connect(entry[1])
		bar.add_child(button)
	var tier := OptionButton.new()
	for name in TIERS:
		tier.add_item("Tier " + name)
	tier.item_selected.connect(func(index: int) -> void: _tier = index)
	bar.add_child(tier)
	var chest := OptionButton.new()
	for id in CHESTS:
		chest.add_item(String(id))
	chest.item_selected.connect(func(index: int) -> void:
		_stage.setup(ChestData.load_chest(CHESTS[index])))
	bar.add_child(chest)
	var loop := CheckButton.new()
	loop.text = "Loop"
	loop.toggled.connect(_on_loop_toggled)
	bar.add_child(loop)
	return bar


## One control per export of the stage, under the heading of its group.
func _build_params(into: VBoxContainer) -> void:
	var group := ""
	var shown_group := "?"
	for property in _stage.get_property_list():
		if property["usage"] & PROPERTY_USAGE_GROUP:
			group = String(property["name"])
			continue
		if not (property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (property["usage"] & PROPERTY_USAGE_EDITOR):
			continue
		var name := StringName(property["name"])
		if name in SKIPPED:
			continue
		# The heading of a group comes with the first control of the group.
		if group != shown_group:
			shown_group = group
			var heading := Label.new()
			heading.text = "— %s —" % (group if not group.is_empty() else "Stage")
			heading.add_theme_color_override(&"font_color", Color(0.94, 0.64, 0.23))
			into.add_child(heading)
		var value: Variant = _stage.get(name)
		match typeof(value):
			TYPE_FLOAT, TYPE_INT:
				into.add_child(_number_row(name, name, float(value), typeof(value) == TYPE_INT, func(v: float) -> Variant:
					return int(v) if typeof(value) == TYPE_INT else v))
			TYPE_VECTOR2:
				var vector: Vector2 = value
				into.add_child(_number_row(name, "%s.x" % name, vector.x, false, func(v: float) -> Variant:
					return Vector2(v, (_stage.get(name) as Vector2).y)))
				into.add_child(_number_row(name, "%s.y" % name, vector.y, false, func(v: float) -> Variant:
					return Vector2((_stage.get(name) as Vector2).x, v)))
			TYPE_COLOR:
				into.add_child(_color_row(name, value))
			TYPE_PACKED_FLOAT32_ARRAY:
				into.add_child(_list_row(name, value))


func _number_row(name: StringName, label_text: String, start: float, whole: bool, make: Callable) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(170, 0)
	row.add_child(label)
	var slider := HSlider.new()
	var top := maxf(absf(start) * 3.0, 1.0 if whole else 0.2)
	slider.min_value = -top if start < 0.0 else 0.0
	slider.max_value = top
	slider.step = 1.0 if whole else top / 400.0
	slider.value = start
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(180, 0)
	row.add_child(slider)
	var shown := Label.new()
	shown.custom_minimum_size = Vector2(70, 0)
	shown.text = _format(start)
	row.add_child(shown)
	slider.value_changed.connect(func(v: float) -> void:
		shown.text = _format(v)
		var applied: Variant = make.call(v)
		_stage.set(name, applied)
		_changed[name] = _stage.get(name))
	return row


func _color_row(name: StringName, start: Color) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = String(name)
	label.custom_minimum_size = Vector2(170, 0)
	row.add_child(label)
	var picker := ColorPickerButton.new()
	picker.color = start
	picker.custom_minimum_size = Vector2(120, 28)
	picker.color_changed.connect(func(c: Color) -> void:
		_stage.set(name, c)
		_changed[name] = c)
	row.add_child(picker)
	return row


## A list of numbers, as text: 0.45, 0.6, 0.75.
func _list_row(name: StringName, start: PackedFloat32Array) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = String(name)
	label.custom_minimum_size = Vector2(170, 0)
	row.add_child(label)
	var edit := LineEdit.new()
	edit.text = ", ".join(Array(start).map(_format))
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_submitted.connect(func(text: String) -> void:
		var list := PackedFloat32Array()
		for part in text.split(","):
			if part.strip_edges().is_valid_float():
				list.append(part.strip_edges().to_float())
		if not list.is_empty():
			_stage.set(name, list)
			_changed[name] = list)
	row.add_child(edit)
	return row


func _play() -> void:
	_stage.reset()
	_stage.play_tier(_tier, true)
	_last = &"play"
	_status.text = "Playing tier %s" % TIERS[_tier]


func _close() -> void:
	_stage.close_chest()
	_last = &"close"
	_status.text = "Closing"


func _skip() -> void:
	_stage.skip()


func _reset() -> void:
	_stage.reset()
	_status.text = "Reset"


func _on_loop_toggled(on: bool) -> void:
	_loop = on
	if on and not _stage.is_running():
		_play()


## With Loop on: after an opening the chest stays open a while, then shuts and rests, then opens again.
func _on_finished() -> void:
	if not _loop:
		return
	await get_tree().create_timer(1.2 if _last == &"play" else 0.6).timeout
	if not _loop or _stage.is_running():
		return
	if _last == &"play":
		_close()
	else:
		_play()


func _copy() -> void:
	var lines: Array[String] = []
	for name in _changed:
		lines.append("%s = %s" % [name, _literal(_changed[name])])
	var text := "\n".join(lines)
	DisplayServer.clipboard_set(text)
	print("[chest lab] changed numbers:\n", text)
	_status.text = "Copied %d changed numbers" % lines.size()


func _literal(value: Variant) -> String:
	if value is PackedFloat32Array:
		return "PackedFloat32Array([%s])" % ", ".join(Array(value).map(_format))
	if value is Color:
		var c: Color = value
		return "Color(%s, %s, %s, %s)" % [_format(c.r), _format(c.g), _format(c.b), _format(c.a)]
	if value is Vector2:
		var v: Vector2 = value
		return "Vector2(%s, %s)" % [_format(v.x), _format(v.y)]
	return _format(value) if value is float else str(value)


func _format(value: float) -> String:
	return String.num(value, 3)
