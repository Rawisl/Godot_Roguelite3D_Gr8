extends Node3D
## Frontline slot focus: which slots light up around the commander, which one the wheel would
## open, and the key marker over it. Headless: checks and quits.

const SLOT := preload("res://systems/build/slot.tscn")
const PROMPT := preload("res://ui/hud/parts/slot_wheel_prompt.tscn")

class FakeCommander extends Node3D:
	var is_dead := false
	var is_stunned := false

## The fake service only answers panel calls; the wheel also needs real slot lookup.
class LookupService extends FakeBuildService:
	func find_slot(id: StringName) -> Slot:
		for node in get_tree().get_nodes_in_group(&"slot"):
			if (node as Slot).slot_id == id:
				return node
		return null

var _pass := 0
var _fail := 0
var _commander: FakeCommander
var _selection: SelectionController
var _wheel: SlotWheel
var _prompt: SlotWheelPrompt
var _left: Slot
var _right: Slot
var _far: Slot


func _ready() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, 10, 10)
	camera.rotation.x = -PI * 0.25
	camera.current = true
	add_child(camera)
	add_child(LookupService.new())
	_commander = FakeCommander.new()
	_commander.add_to_group(&"commander")
	add_child(_commander)
	# Added in reverse id order, so a tie cannot pass by scene order.
	_far = _slot(&"G3", 20.0)
	_right = _slot(&"G2", 1.0)
	_left = _slot(&"G1", -1.0)
	_selection = SelectionController.new()
	add_child(_selection)
	_wheel = SlotWheel.new()
	add_child(_wheel)
	_prompt = PROMPT.instantiate()
	add_child(_prompt)
	await get_tree().process_frame
	# Driven by hand below, so nothing depends on the frame rate.
	for node: Node in [_selection, _wheel, _prompt]:
		node.set_process(false)

	_test_near_and_focus()
	_test_tie_and_built_slot()
	_test_prompt_and_press()
	_test_no_focus_states()
	await _test_remote_phone_tap()

	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _test_near_and_focus() -> void:
	_stand(-0.4)
	_check("both slots in reach are near", _param(_left, &"near") == 1.0 and _param(_right, &"near") == 1.0)
	_check("a slot out of reach is not", _param(_far, &"near") == 0.0 and not _far.marker.visible)
	_check("only the closer slot has the focus", _param(_left, &"focused") == 1.0 and _param(_right, &"focused") == 0.0)
	_stand(0.4)
	_check("the focus moves with the commander", _param(_left, &"focused") == 0.0 and _param(_right, &"focused") == 1.0)


func _test_tie_and_built_slot() -> void:
	_stand(0.0)
	_check("a tie goes to the smaller slot id", _wheel.focus_slot() == _left and _param(_left, &"focused") == 1.0)
	_left.set_state(Enums.SlotState.OCCUPIED)
	_stand(-0.4)
	_check("a built slot is still near and focused",
		_left.marker.visible and _param(_left, &"near") == 1.0 and _param(_left, &"focused") == 1.0)
	_left.set_state(Enums.SlotState.EMPTY)


func _test_prompt_and_press() -> void:
	_stand(0.4)
	_check("the marker stands over the focused slot", _prompt.visible and _prompt.get_slot() == _right)
	_check("the key cap reads B", (_prompt.get_node("%KeyLabel") as Label).text == "B")
	_check("the hint is translated", (_prompt.get_node("%Hint") as Label).text == UiFormat.tr_fmt(&"wheel.prompt_hint", {"key": "B"}))
	# No chase camera here, so this is the top-down view: one press picks the slot for the dock panel.
	_wheel.press_key()
	_prompt._process(0.0)
	_check("top-down: one press selects the slot and no wheel", _selection.selected_slot == _right.slot_id and not _wheel.is_open())
	_check("the marker hides while the panel is open", not _prompt.visible)
	_commander.position.x = 10.0
	_wheel._watch_dock()
	_check("walking out of reach closes the panel", _selection.selected_slot == &"")
	_stand(0.4)
	_wheel.open(_right.slot_id)
	_commander.position.x = -0.4
	_wheel._update_focus()
	_check("an open wheel keeps the focus on its slot",
		_wheel.focus_slot() == _right and _param(_right, &"focused") == 1.0)
	_wheel.press_key()
	_check("a second press closes the wheel", not _wheel.is_open())


func _test_remote_phone_tap() -> void:
	PhoneInput.enabled = true
	_selection.rings_toggled = true
	_selection._sync_rings()
	_commander.position.x = 25.0
	_left.position.y = 3.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	for slot: Slot in [_left, _right]:
		_tap_slot(slot)
		_wheel._watch_dock()
		_check("one remote tap selects and keeps " + String(slot.slot_id), _selection.selected_slot == slot.slot_id)
		_selection.clear_selection()
	_selection.toggle_rings()
	_stand(0.4)
	_tap_slot(_right)
	_check("hidden empty slot ignores taps and nearby build shortcut",
		not _right.marker.visible and _selection.selected_slot == &"" and _wheel.nearest_slot() == null)
	_right.set_state(Enums.SlotState.OCCUPIED)
	_tap_slot(_right)
	_check("built slot stays visible and selectable with grid hidden",
		_right.marker.visible and _selection.selected_slot == _right.slot_id)
	_selection.clear_selection()
	_right.set_state(Enums.SlotState.EMPTY)
	_selection.toggle_rings()
	_tap_slot(_right)
	_check("restored empty slot accepts taps", _selection.selected_slot == _right.slot_id)
	PhoneInput.enabled = false


func _tap_slot(slot: Slot) -> void:
	var event := InputEventScreenTouch.new()
	event.position = get_viewport().get_camera_3d().unproject_position(slot.global_position)
	event.pressed = true
	get_viewport().push_input(event, true)
	event.pressed = false
	get_viewport().push_input(event, true)


func _test_no_focus_states() -> void:
	TimeManager.request_pause(TimeManager.REASON_USER)
	_stand(0.4)
	_check_unfocused("pause")
	TimeManager.release_pause(TimeManager.REASON_USER)
	var wave := GameState.wave_state
	GameState.wave_state = &"HAZARD_TRIAL"
	_stand(0.4)
	_check_unfocused("hazard trial")
	GameState.wave_state = wave
	_stand(10.0)
	_check_unfocused("out of reach")
	_stand(0.4)
	_check("focus returns afterwards", _prompt.visible and _param(_right, &"focused") == 1.0)


func _check_unfocused(label: String) -> void:
	_check(label + ": no focus and no marker",
		_wheel.focus_slot() == null and _param(_right, &"focused") == 0.0 and not _prompt.visible)


## Puts the commander on the line between the slots and runs one update of the three nodes.
func _stand(x: float) -> void:
	_commander.position.x = x
	_selection._update_near_slots()
	_wheel._update_focus()
	_prompt._process(0.0)


func _slot(id: StringName, x: float) -> Slot:
	var slot: Slot = SLOT.instantiate()
	slot.name = id
	slot.slot_id = id
	slot.position.x = x
	add_child(slot)
	return slot


func _param(slot: Slot, param: StringName) -> float:
	var value: Variant = ShaderParams.get_param(slot.marker, param)
	return 0.0 if value == null else float(value)


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("OK   ", label)
	else:
		_fail += 1
		print("FAIL ", label)
