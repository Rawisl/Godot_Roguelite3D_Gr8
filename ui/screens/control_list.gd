extends "res://ui/screens/drag_scroll.gd"

# InputMap supplies action bindings. CameraRig handles the view toggle directly.
# Group and row names are translation keys under controls.
const CAMERA_VIEW_KEY := "camera_view_key"
const GROUPS := {
	"controls.group.play": [["controls.hazard_enter", "hazard_enter"], ["controls.interact", "interact"]],
	"controls.group.camera": [["controls.camera_view", CAMERA_VIEW_KEY], ["controls.camera_recenter", "camera_recenter"]],
	"controls.group.character": [
		["controls.move", "move_up", "move_left", "move_down", "move_right"],
		["controls.attack", "attack"], ["controls.dodge", "dodge"], ["controls.battle_cry", "battle_cry"],
		["controls.skill_1", "skill_1"], ["controls.skill_2", "skill_2"], ["controls.skill_3", "skill_3"],
		["controls.character_status", "character_status"], ["controls.mode_switch", "mode_switch"],
		["controls.weapon_swap", "weapon_swap"],
		["controls.use_potion", "use_potion"], ["controls.use_scroll", "use_scroll"]],
	"controls.group.build": [["controls.slot_wheel", "slot_wheel"],
		["controls.slot_highlight_toggle", "slot_highlight_toggle"], ["controls.emergency_repair", "emergency_repair"],
		["controls.show_ranges", "show_ranges"]],
	"controls.group.other": [["controls.pause", "pause"], ["controls.toggle_hud", "toggle_hud"]]
}

## Extra space above each group heading after the first, on top of the list separation.
const HEADING_GAP := 18.0

func _ready() -> void:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	add_child(list)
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
