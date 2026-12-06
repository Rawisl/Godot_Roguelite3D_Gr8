extends Node3D

var passes := 0
var fails := 0

func _ready() -> void:
	test_finder_pure()
	assert_true(not InputMap.has_action(&"mode_switch"), "no switch binding")
	for phone: bool in [false, true]:
		PhoneInput.enabled = phone
		var arena := (load("res://main.tscn") as PackedScene).instantiate()
		add_child(arena)
		EventBus.run_started.emit()
		await get_tree().physics_frame
		await get_tree().physics_frame
		var fox := get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
		var marker := arena.find_child("DeployPoint", true, false) as Node3D
		assert_true(fox.global_position.distance_to(marker.global_position) < 0.5, "frontline spawn (phone=%s)" % phone)
		assert_true(not fox.has_node("ModeSwitch"), "recall and deploy removed")
		assert_true(arena.find_child("ModeIndicator", true, false) == null, "no mode HUD")
		arena.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	print("%d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails else 0)

func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func test_finder_pure() -> void:
	print("\n[GROUP 1] Deploy point search")
	var accept_all := func(candidate: Vector3) -> Variant: return candidate
	var origin := Vector3.ZERO
	var toward := Vector3(10.0, 0.0, 0.0)

	var free: Variant = DeployPointFinder.find(origin, toward, PackedVector3Array(), 0.8, 4.0, accept_all)
	assert_true(free == origin, "free deploy point is used as is")

	var crowd := PackedVector3Array([origin])
	var first: Variant = DeployPointFinder.find(origin, toward, crowd, 0.8, 4.0, accept_all)
	assert_true(first != null and (first as Vector3).is_equal_approx(Vector3(1.0, 0.0, 0.0)),
		"first candidate is one metre toward the fortress")

	crowd.append(Vector3(1.0, 0.0, 0.0))
	var second: Variant = DeployPointFinder.find(origin, toward, crowd, 0.5, 4.0, accept_all)
	var expected := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, -TAU / 8.0)
	assert_true(second != null and (second as Vector3).is_equal_approx(expected), "next candidate turns clockwise")
	assert_true(expected.z > 0.0, "clockwise from above moves toward +Z when facing +X")

	var ring_one_blocked := func(candidate: Vector3) -> Variant:
		return null if candidate.length() < 1.5 else candidate
	var ring_two: Variant = DeployPointFinder.find(origin, toward, crowd, 0.8, 4.0, ring_one_blocked)
	assert_true(ring_two != null and (ring_two as Vector3).is_equal_approx(Vector3(2.0, 0.0, 0.0)),
		"a blocked inner ring falls through to the next ring")

	var all_blocked := func(_candidate: Vector3) -> Variant: return null
	var none: Variant = DeployPointFinder.find(origin, toward, crowd, 0.8, 4.0, all_blocked)
	assert_true(none == null, "no valid candidate gives null")

	var only_outer := func(candidate: Vector3) -> Variant:
		return null if candidate.length() < 3.5 else candidate
	var outer: Variant = DeployPointFinder.find(origin, toward, crowd, 0.8, 4.0, only_outer)
	assert_true(outer != null and absf((outer as Vector3).length() - 4.0) < 0.01, "rings out to the search radius are tried")

	var again: Variant = DeployPointFinder.find(origin, toward, crowd, 0.5, 4.0, accept_all)
	assert_true(again == second, "same input gives the same point")
