extends Node
## Run headless: godot --headless res://tests/test_guard_ring_runner.tscn
## The ring at the commander's feet (GuardRing): blue in peace, red with an arrow to the Fortress for a while after
## the Fortress loses HP, no arrow inside the quarter; and the HUD chip that tells the Fortress is hurt less while
## the commander is in the quarter.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const STATUS_ROW := preload("res://ui/hud/parts/status_row.tscn")

var _passed := 0
var _failed := 0


func _ready() -> void:
	await test_alarm()
	await test_no_arrow_away_from_the_arena()
	await test_guard_chip()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _commander() -> CharacterBody3D:
	var commander: CharacterBody3D = COMMANDER.instantiate()
	add_child(commander)
	commander.set_physics_process(false)
	return commander


func _fortress(at: Vector3) -> Node3D:
	var fortress := Node3D.new()
	fortress.add_to_group(&"fortress")
	add_child(fortress)
	fortress.global_position = at
	return fortress


func _color(ring: GuardRing) -> Color:
	return (ring.material_override as ShaderMaterial).get_shader_parameter(&"ring_color")


func _arrow(ring: GuardRing) -> float:
	return (ring.material_override as ShaderMaterial).get_shader_parameter(&"arrow")


func test_alarm() -> void:
	var commander := _commander()
	var fortress := _fortress(Vector3(-20, 0, 5))
	var ring := commander.get_node(^"GuardRing") as GuardRing
	ring.set_process(false)
	ring._process(0.1)
	assert_true(ring.visible and _color(ring) == ring.calm_color and _arrow(ring) == 0.0, "In peace the ring is blue, with no arrow")
	EventBus.fortress_hp_changed.emit(1000, 1000, 40)
	ring._process(0.1)
	assert_true(not ring.is_alarmed(), "A repair does not raise the alarm")
	EventBus.fortress_hp_changed.emit(960, 1000, -40)
	ring._process(ring.change_time * 0.5)
	assert_true(ring.is_pointing() and _arrow(ring) < 1.0, "A hit on the Fortress makes the arrow grow")
	ring._process(ring.change_time)
	assert_true(_color(ring).is_equal_approx(ring.alarm_color) and _arrow(ring) == 1.0, "Then the ring is red with its arrow out")
	var way := commander.global_position.direction_to(fortress.global_position)
	assert_true((-ring.global_basis.z).is_equal_approx(way), "The arrow points at the Fortress")
	commander.global_position = Vector3(-20, 0, -10)
	commander.rotation.y = 1.0
	ring._process(0.05)
	assert_true((-ring.global_basis.z).is_equal_approx(Vector3(0, 0, 1)), "It keeps pointing there as the commander moves and turns")
	EventBus.fortress_hp_changed.emit(920, 1000, -40)
	ring._process(ring.alarm_time - 0.1)
	assert_true(ring.is_alarmed(), "Every hit starts the time over")
	ring._process(0.2)
	ring._process(ring.change_time)
	assert_true(_color(ring).is_equal_approx(ring.calm_color) and _arrow(ring) == 0.0, "A while after the last hit it is blue again, the arrow gone")
	commander.is_dead = true
	ring._process(0.1)
	assert_true(not ring.visible, "No ring while the commander is down")
	commander.free()
	fortress.free()
	await get_tree().process_frame


func test_no_arrow_away_from_the_arena() -> void:
	var commander := _commander()
	var fortress := _fortress(Vector3(-20, 0, 0))
	var ring := commander.get_node(^"GuardRing") as GuardRing
	ring.set_process(false)
	commander.town_state.in_town = true
	EventBus.fortress_hp_changed.emit(960, 1000, -40)
	ring._process(1.0)
	assert_true(_color(ring).is_equal_approx(ring.alarm_color) and not ring.is_pointing(), "Inside the quarter it turns red without an arrow")
	commander.town_state.in_town = false
	ring._process(1.0)
	assert_true(ring.is_pointing(), "Outside again the arrow comes out")
	EventBus.run_started.emit()
	ring._process(1.0)
	assert_true(not ring.is_alarmed() and not ring.is_pointing(), "A new run starts in peace")
	commander.free()
	fortress.free()
	await get_tree().process_frame


func test_guard_chip() -> void:
	var row: Control = STATUS_ROW.instantiate()
	add_child(row)
	var chip := row.get_node(^"%GuardChip") as Control
	var text := (row.get_node(^"%GuardText") as Label).text
	var pct := roundi((1.0 - GameConfig.fortress_unmanned_damage_taken) * 100.0)
	assert_true(not chip.visible and text.contains("%d%%" % pct) and not text.contains("{"), "The chip is hidden and names the real share (%s)" % text)
	EventBus.town_state_changed.emit(true)
	assert_true(chip.visible, "It shows when the commander goes into the quarter")
	EventBus.town_state_changed.emit(false)
	assert_true(not chip.visible, "And goes when they leave")
	EventBus.town_state_changed.emit(true)
	EventBus.run_started.emit()
	assert_true(not chip.visible, "A new run clears it")
	row.free()
	await get_tree().process_frame
