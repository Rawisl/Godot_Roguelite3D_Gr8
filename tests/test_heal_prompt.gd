extends Node

## Automated test runner for the marker over a heal station:
## - shows only while a living station is within the Commander's heal_range
## - says that standing close heals, or why it does not, with the wait left after a hit
## - there is no key cap or hold bar, the store shows what is left
## - the marker ignores mouse input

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
	test_no_key_and_store()
	test_passive_marker()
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


func _status(state: StringName, reason: StringName, remaining := 0.0, rate := 10.0) -> void:
	EventBus.heal_status_updated.emit(state, reason, 0.0, remaining, rate, 1, 1)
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
	_channel.source = _station
	_commander.global_position = Vector3(20, 0, 0)
	_tick()
	assert_true(_prompt.visible, "the station in use keeps the marker while the channel drains it")
	_channel.source = null
	_commander.global_position = Vector3.ZERO
	_tick()


func test_status_lines() -> void:
	print("\n[CASE] test_status_lines")
	_status(&"IDLE", &"")
	assert_true(_prompt.get_node("%Status").text == tr(&"hud.heal.prompt"), "ready: says standing close heals")

	_status(&"IDLE", &"WAVE_STATE")
	assert_true(_prompt.get_node("%Status").text == tr(&"hud.heal.combat_only"), "outside combat: says combat only")
	_status(&"IDLE", &"FULL_HP")
	assert_true(_prompt.get_node("%Status").text == tr(&"hud.heal.full_hp"), "full HP: says so")
	_status(&"IDLE", &"COMMANDER_MODE")
	assert_true(_prompt.get_node("%Status").text == tr(&"hud.heal.frontline_only"), "commander mode: needs Frontline")
	_status(&"IDLE", &"UNDER_ATTACK", 2.44)
	var waiting := UiFormat.tr_fmt(&"hud.heal.under_attack", {"seconds": UiFormat.num(2.5)})
	assert_true(_prompt.get_node("%Status").text == waiting, "under attack: shows the wait rounded up to a tenth")
	assert_true(waiting.contains("2.5"), "under attack: the text carries the seconds")

	_status(&"HEALING", &"", 0.0, 12.0)
	assert_true(_prompt.get_node("%Status").text == UiFormat.tr_fmt(&"hud.heal.healing", {"rate": UiFormat.num(12.0)}),
		"healing: shows the rate")
	_status(&"IDLE", &"")


func test_no_key_and_store() -> void:
	print("\n[CASE] test_no_key_and_store")
	assert_true(_prompt.find_child("KeyCap", true, false) == null, "no key cap")
	assert_true(_prompt.find_child("HoldBar", true, false) == null, "no hold bar")
	_station.hp = 120.0
	_tick()
	var expected := UiFormat.tr_fmt(&"hud.heal.prompt_store", {"hp": UiFormat.num(120.0), "max": UiFormat.num(300.0)})
	assert_true(_prompt.get_node("%Store").text == expected, "the store line shows what is left in the station")
	_station.hp = 300.0


func test_passive_marker() -> void:
	assert_true(_prompt.get_class() == "Control", "billboard is a passive control")
	assert_true(_prompt.mouse_filter == Control.MOUSE_FILTER_IGNORE, "billboard passes through mouse input")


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
