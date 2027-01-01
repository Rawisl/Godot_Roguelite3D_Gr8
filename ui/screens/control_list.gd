extends "res://ui/screens/drag_scroll.gd"

# InputMap supplies action bindings. CameraRig handles the view toggle directly.
# Group and row names are translation keys under controls.
const CAMERA_VIEW_KEY := "camera_view_key"
const GROUPS := {
	"controls.group.play": [["controls.interact", "interact"]],
	"controls.group.camera": [["controls.camera_view", CAMERA_VIEW_KEY]],
	"controls.group.character": [
		["controls.move", "move_up", "move_left", "move_down", "move_right"],
		["controls.attack", "attack"], ["controls.dodge", "dodge"], ["controls.battle_cry", "battle_cry"],
		["controls.skill_1", "skill_1"], ["controls.skill_2", "skill_2"], ["controls.skill_3", "skill_3"],
		["controls.character_status", "character_status"],
		["controls.weapon_swap", "weapon_swap"],
		["controls.ally_1", "ally_1"], ["controls.ally_2", "ally_2"],
		["controls.use_potion", "use_potion"], ["controls.use_scroll", "use_scroll"]],
	"controls.group.build": [["controls.slot_highlight_toggle", "slot_highlight_toggle"], ["controls.emergency_repair", "emergency_repair"],
		["controls.show_ranges", "show_ranges"]],
	"controls.group.other": [["controls.pause", "pause"], ["controls.toggle_hud", "toggle_hud"]]
}

## Extra space above each group heading after the first, on top of the list separation.
const HEADING_GAP := 18.0
## The choices of how a skill picks its target by itself, in SkillAim.TARGET_MODES order.
const TARGET_KEYS: Array[StringName] = [&"settings.auto_target.nearest", &"settings.auto_target.lowest_hp",
	&"settings.auto_target.lowest_hp_share"]

func _ready() -> void:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	add_child(list)
	_add_auto_target(list)
	var buttons: Array[Button] = []
	for group: String in GROUPS:
		if list.get_child_count() > 0:
			var gap := Control.new()
			gap.custom_minimum_size.y = HEADING_GAP
			list.add_child(gap)
		var heading := Label.new()
		heading.text = tr(group)
		heading.theme_type_variation = &"WoodTitle"
		heading.add_theme_font_size_override("font_size", 34)
		list.add_child(heading)
		list.add_child(HSeparator.new())
		for entry: Array in GROUPS[group]:
			if entry.has("use_scroll") and not GameConfig.recall_scroll_enabled:
				continue
			var row := HBoxContainer.new()
			list.add_child(row)
			var label := Label.new()
			label.text = tr(entry[0])
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			var button := Button.new()
			var keys := PackedStringArray()
			for action: String in entry.slice(1):
				keys.append(_binding(action))
			button.text = " / ".join(keys)
			button.custom_minimum_size.x = 260
			button.tooltip_text = tr(&"controls.rebind_wip")
			row.add_child(button)
			buttons.append(button)
	# Every key plank takes the width of the widest one, so a long binding like W / A / S / D
	# does not stick out of the column.
	var widest := 0.0
	for button in buttons:
		widest = maxf(widest, button.get_combined_minimum_size().x)
	for button in buttons:
		button.custom_minimum_size.x = widest

## The skill aim group: which enemy a skill picks by itself (a phone tap, a PC key let go in place).
## Each change goes out on EventBus.settings_changed at once; settings.cfg is written on leaving.
func _add_auto_target(list: VBoxContainer) -> void:
	var heading := Label.new()
	heading.text = tr(&"controls.group.skill_aim")
	heading.theme_type_variation = &"WoodTitle"
	heading.add_theme_font_size_override("font_size", 34)
	list.add_child(heading)
	list.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	list.add_child(row)
	var label := Label.new()
	label.text = tr(&"controls.auto_target")
	label.tooltip_text = tr(&"controls.auto_target_tip")
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var choice := OptionButton.new()
	choice.custom_minimum_size = Vector2(360, 0)
	for key in TARGET_KEYS:
		choice.add_item(tr(key))
	var mode := StringName(str(GameState.get_setting(SkillAim.TARGET_SETTING, SkillAim.TARGET_NEAREST)))
	choice.select(maxi(SkillAim.TARGET_MODES.find(mode), 0))
	choice.item_selected.connect(func(index: int) -> void:
		EventBus.settings_changed.emit(&"settings", SkillAim.TARGET_SETTING, SkillAim.TARGET_MODES[index]))
	row.add_child(choice)
	_add_sensitivity(list)
	var gap := Control.new()
	gap.custom_minimum_size.y = HEADING_GAP
	list.add_child(gap)


## How far a push of the phone's skill stick aims, as a share of the normal (SkillAim.sensitivity).
func _add_sensitivity(list: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 24)
	list.add_child(row)
	var label := Label.new()
	label.text = tr(&"controls.aim_sensitivity")
	label.tooltip_text = tr(&"controls.aim_sensitivity_tip")
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(256, 0)
	slider.min_value = SkillAim.SENSITIVITY_MIN * 100.0
	slider.max_value = SkillAim.SENSITIVITY_MAX * 100.0
	slider.step = 10
	slider.value = roundf(SkillAim.sensitivity() * 100.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value := Label.new()
	value.custom_minimum_size = Vector2(80, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.text = UiFormat.tr_fmt(&"settings.audio.percent", {"value": int(slider.value)})
	row.add_child(value)
	slider.value_changed.connect(func(v: float) -> void:
		value.text = UiFormat.tr_fmt(&"settings.audio.percent", {"value": int(v)})
		EventBus.settings_changed.emit(&"settings", SkillAim.SENSITIVITY_SETTING, v / 100.0))


func _binding(action: String) -> String:
	if action == CAMERA_VIEW_KEY:
		var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
		var key := rig.view_toggle_key if rig != null else CameraRig.DEFAULT_VIEW_TOGGLE_KEY
		return OS.get_keycode_string(key)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode)
		if event is InputEventMouseButton:
			return "MB%d" % event.button_index
	return "—"
