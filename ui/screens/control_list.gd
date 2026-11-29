extends "res://ui/screens/drag_scroll.gd"

# Actions use the project's actual input map. F5 is handled directly by CameraRig.
const GROUPS := {
	"Lối chơi": [["Vào thử thách tại cổng", "hazard_enter"]],
	"Camera": [["Đổi góc nhìn", "F5"], ["Đưa camera về tâm", "camera_recenter"]],
	"Nhân vật": [
		["Di chuyển", "move_up", "move_left", "move_down", "move_right"],
		["Tấn công thường", "attack"], ["Lướt né", "dodge"], ["Khiêu khích", "battle_cry"],
		["Kỹ năng 1", "skill_1"], ["Kỹ năng 2", "skill_2"], ["Kỹ năng 3", "skill_3"],
		["Bảng nhân vật", "character_status"], ["Đổi chế độ chỉ huy", "mode_switch"],
		["Hồi máu tại trạm (giữ)", "heal_channel"]],
	"Công trình": [["Mở bảng xây trụ", "build_toggle"], ["Sửa thành khẩn cấp", "emergency_repair"],
		["Hiện tầm hoạt động (giữ)", "show_ranges"]],
	"Khác": [["Tạm dừng", "pause"], ["Ẩn / hiện HUD", "toggle_hud"]]
}

func _ready() -> void:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	add_child(list)
	for group: String in GROUPS:
		var heading := Label.new()
		heading.text = group
		heading.theme_type_variation = &"WoodTitle"
		heading.add_theme_font_size_override("font_size", 34)
		list.add_child(heading)
		list.add_child(HSeparator.new())
		for entry: Array in GROUPS[group]:
			var row := HBoxContainer.new()
			list.add_child(row)
			var label := Label.new()
			label.text = entry[0]
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			var button := Button.new()
			var keys := PackedStringArray()
			for action: String in entry.slice(1):
				keys.append(_binding(action))
			button.text = " / ".join(keys)
			button.custom_minimum_size.x = 260
			button.tooltip_text = "WIP - Rebind control"
			row.add_child(button)

func _binding(action: String) -> String:
	if action == "F5":
		return action
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode)
		if event is InputEventMouseButton:
			return "MB%d" % event.button_index
	return "—"
