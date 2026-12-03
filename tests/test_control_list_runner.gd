extends Node

## Smoke test of the control list in the settings: the third-person view row shows the key the
## camera really listens to.

const ControlListScript := preload("res://ui/screens/control_list.gd")
const CameraRigScript := preload("res://systems/camera/camera_rig.gd")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	var list := ControlListScript.new() as ScrollContainer
	add_child(list)
	var rig: Node3D = CameraRigScript.new()
	var expected := OS.get_keycode_string(rig.view_toggle_key)
	rig.free()
	var shown := _binding_of(list, tr("controls.camera_view"))
	assert_true(shown == "T", "camera view row shows T (got '%s')" % shown)
	assert_true(shown == expected, "camera view row matches the camera key '%s'" % expected)
	list.queue_free()

	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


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
