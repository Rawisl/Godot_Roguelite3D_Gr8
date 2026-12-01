extends Node

## Automated test runner for the "hold E to heal" marker over a heal station:
## - shows only while a living station is within the Commander's heal_range
## - says what holding does, or why it cannot, and greys out when it cannot
## - the hold bar follows the progress, the store shows what is left
## - holding the mouse on it tells the heal channel, and lets go when it locks or hides

const HealPromptScene := preload("res://ui/hud/parts/heal_prompt.tscn")
const DummyCommander := preload("res://tests/dummy_heal_commander.gd")
const DummyChannel := preload("res://tests/dummy_heal_channel.gd")
const FakeStation := preload("res://tests/fake_heal_station.gd")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0

var _holder: Control
var _prompt: HealPrompt
var _commander: DummyCommander
var _channel: DummyChannel
var _station: FakeStation


func _ready() -> void:
	print("\n=======================================================")
	print("           AUTOMATED HEAL PROMPT RUNNER TEST           ")
	print("=======================================================")
	await get_tree().process_frame
	await _setup()

	test_range_and_visibility()
	test_status_lines()
	test_hold_bar_and_store()
	test_pointer_hold()
	test_dead_commander_and_empty_station()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _setup() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.position = Vector3(0, 6, 8)
	camera.look_at(Vector3.ZERO)
	_holder = Control.new()
	_holder.size = Vector2(1280, 720)
	add_child(_holder)
	_prompt = HealPromptScene.instantiate()
	_holder.add_child(_prompt)
	_commander = DummyCommander.new()
	_commander.add_to_group(&"commander")
	_channel = DummyChannel.new()
	_channel.name = "HealChannel"
	_commander.add_child(_channel)
	add_child(_commander)
	_station = FakeStation.new()
	_station.max_hp = 300.0
	add_child(_station)
	_station.global_position = Vector3(10, 0, 0)
	await get_tree().process_frame


func _tick() -> void:
	_prompt._process(0.1)


func _status(state: StringName, reason: StringName, progress := 0.0, rate := 10.0) -> void:
	EventBus.heal_status_updated.emit(state, reason, progress, 0.0, rate, 1, 1)
	_tick()


func test_range_and_visibility() -> void:
	print("\n[CASE] test_range_and_visibility")
	_tick()
	assert_true(not _prompt.visible, "hidden when the station is out of range")
	_station.global_position = Vector3(2, 0, 0)
	_tick()
	assert_true(_prompt.visible, "shown when the station is inside heal_range")
	_commander.heal_range = 1.5
	_tick()
	assert_true(not _prompt.visible, "heal_range stat is what counts")
	_commander.heal_range = 3.0
	_tick()
	assert_true(_prompt.visible, "back in range shows it again")
	assert_true(_prompt.get_node("%KeyLabel").text == "E", "the key cap shows the heal key")
	_channel.source = _station
	_commander.global_position = Vector3(20, 0, 0)
	_tick()
	assert_true(_prompt.visible, "the station in use keeps the marker while the channel holds it")
	_channel.source = null
	_commander.global_position = Vector3.ZERO
	_tick()


func test_status_lines() -> void:
	print("\n[CASE] test_status_lines")
	_status(&"IDLE", &"")
	assert_true(_prompt.get_node("%Status").text == tr(&"hud.heal.prompt"), "ready: says to hold to heal")
	assert_true(not _prompt.disabled and _prompt.get_node("%KeyCap").visible, "ready: button live with the key cap")
	assert_true(_prompt.get_node("%Body").modulate == Color.WHITE, "ready: not greyed")

	_status(&"IDLE", &"WAVE_STATE")
	assert_true(_prompt.get_node("%Status").text == tr(&"hud.heal.combat_only"), "outside combat: says combat only")
	assert_true(_prompt.disabled and not _prompt.get_node("%KeyCap").visible, "outside combat: button locked, key cap hidden")
	assert_true(_prompt.get_node("%Body").modulate == _prompt.locked_modulate, "outside combat: greyed")

	_status(&"IDLE", &"FULL_HP")
	assert_true(_prompt.get_node("%Status").text == tr(&"hud.heal.full_hp"), "full HP: says so")
	_status(&"IDLE", &"COMMANDER_MODE")
	assert_true(_prompt.get_node("%Status").text == tr(&"hud.heal.frontline_only"), "commander mode: needs Frontline")
	_status(&"IDLE", &"RELEASE_AND_PRESS_E")
	assert_true(_prompt.get_node("%Status").text == tr(&"hud.heal.release"), "after a cancel: release and press again")
	assert_true(_prompt.disabled, "after a cancel: locked until released")

	_status(&"HEALING", &"", 1.0, 12.0)
	assert_true(_prompt.get_node("%Status").text == UiFormat.tr_fmt(&"hud.heal.healing", {"rate": UiFormat.num(12.0)}),
		"healing: shows the rate")
	assert_true(not _prompt.disabled, "healing: stays live")
	_status(&"IDLE", &"")


func test_hold_bar_and_store() -> void:
	print("\n[CASE] test_hold_bar_and_store")
	var bar: ProgressBar = _prompt.get_node("%HoldBar")
	_status(&"IDLE", &"")
	assert_true(not bar.visible, "no hold: bar hidden")
	_status(&"HOLD", &"", 0.5)
	for i in 5:
		_tick()
	assert_true(bar.visible and is_equal_approx(bar.value, 0.5), "holding: bar follows the progress")
	_status(&"IDLE", &"")
	assert_true(not bar.visible and bar.value == 0.0, "hold ended: bar hidden and empty")
	_station.hp = 120.0
	_tick()
	var expected := UiFormat.tr_fmt(&"hud.heal.prompt_store", {"hp": UiFormat.num(120.0), "max": UiFormat.num(300.0)})
	assert_true(_prompt.get_node("%Store").text == expected, "the store line shows what is left in the station")
	_station.hp = 300.0


func test_pointer_hold() -> void:
	print("\n[CASE] test_pointer_hold")
	_status(&"IDLE", &"")
	_prompt.button_down.emit()
	assert_true(_channel.pointer_held, "mouse down tells the channel to hold")
	_prompt.button_up.emit()
	assert_true(not _channel.pointer_held, "mouse up lets go")

	_prompt.button_down.emit()
	_status(&"IDLE", &"FULL_HP")
	assert_true(not _channel.pointer_held, "locking while held lets go, so no hold stays stuck")

	_status(&"IDLE", &"")
	_prompt.button_down.emit()
	_commander.global_position = Vector3(30, 0, 0)
	_tick()
	assert_true(not _prompt.visible and not _channel.pointer_held, "leaving the range hides the marker and lets go")
	_commander.global_position = Vector3.ZERO
	_tick()


func test_dead_commander_and_empty_station() -> void:
	print("\n[CASE] test_dead_commander_and_empty_station")
	_commander.is_dead = true
	_tick()
	assert_true(not _prompt.visible, "hidden while the Commander is dead")
	_commander.is_dead = false
	_station.hp = 0.0
	_tick()
	assert_true(not _prompt.visible, "hidden when the station is empty")
	_station.hp = 300.0
	_tick()
	assert_true(_prompt.visible, "shown again with a living station")
