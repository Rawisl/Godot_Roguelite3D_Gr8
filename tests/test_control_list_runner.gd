extends Node

## Smoke test of the control list in the settings: the third-person view row shows the key the
## camera really listens to, and the build rows show their current keys.

const ControlListScript := preload("res://ui/screens/control_list.gd")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	test_build_key_rows()

	var list := ControlListScript.new() as ScrollContainer
	add_child(list)
	var shown := _binding_of(list, tr("controls.camera_view"))
	assert_true(shown == "T", "camera view row shows T (got '%s')" % shown)
	list.free()

	var rig := CameraRig.new()
	rig.view_toggle_key = KEY_F6
	add_child(rig)
	list = ControlListScript.new() as ScrollContainer
	add_child(list)
	shown = _binding_of(list, tr("controls.camera_view"))
	assert_true(shown == OS.get_keycode_string(rig.view_toggle_key), "camera view row uses the active rig's override (got '%s')" % shown)
	list.queue_free()
	rig.queue_free()

	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func test_build_key_rows() -> void:
	var list := ControlListScript.new() as ScrollContainer
	add_child(list)
	var wheel := _binding_of(list, tr("controls.slot_wheel"))
	assert_true(wheel == "B", "slot wheel row shows B (got '%s')" % wheel)
	var highlight := _binding_of(list, tr("controls.slot_highlight_toggle"))
	assert_true(highlight == "G", "slot highlight row shows G (got '%s')" % highlight)
	assert_true(_binding_of(list, tr("controls.heal_channel")) == "", "there is no heal key row")
	list.free()


## Text of the key button standing next to the label, "" when there is no such row.
func _binding_of(root: Node, label_text: String) -> String:
	for label: Label in root.find_children("*", "Label", true, false):
		if label.text != label_text:
			continue
		for sibling in label.get_parent().get_children():
			if sibling is Button:
				return (sibling as Button).text
	return ""


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		print("  [FAIL] %s" % test_name)
