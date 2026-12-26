extends Node3D
## Acceptance runner for the fox's added body movement (FoxBodySway) and its soft turning: the bounce of a run,
## the tail, breathing, leans, the look, what must stay untouched, and how the model turns.
## Prints PASS/FAIL then quits.

const FOX := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const COMMANDER := preload("res://entities/commander/commander.tscn")
const RUN := &"move/Running_A"
const IDLE := &"general/Idle_A"
const SWING := &"melee/Melee_1H_Attack_Chop"
const TICK := 1.0 / 60.0

var passes: int = 0
var fails: int = 0
var _fox: Node3D
var _sway: FoxBodySway
var _player: AnimationPlayer
var _skeleton: Skeleton3D
## Bone poses in the model after the added movement, filled every time the skeleton is posed.
var _posed: Dictionary[StringName, Transform3D] = {}


func _ready() -> void:
	print("\n================ FOX BODY SWAY ================")
	_fox = FOX.instantiate()
	add_child(_fox)
	_sway = _fox.find_child("FoxBodySway", true, false)
	_player = _fox.get_node("Fox/FoxAnimationPlayer")
	_skeleton = _sway.get_skeleton()
	_skeleton.skeleton_updated.connect(_read_pose)
	# Every step is driven by hand, so the numbers do not hang on the frame rate.
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_sway.set_process(false)
	_sway.set_physics_process(false)
	await test_run()
	await test_idle()
	await test_untouched()
	await test_turns()
	_fox.free()
	await test_commander()
	print("FOX SWAY TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _read_pose() -> void:
	for bone in _skeleton.get_bone_count():
		_posed[StringName(_skeleton.get_bone_name(bone))] = _skeleton.get_bone_global_pose(bone)


## Plays ticks of a clip while the fox moves at speed and turns; returns the poses of every tick.
func _play(clip: StringName, ticks: int, speed := 0.0, turning := 0.0) -> Array[Dictionary]:
	var poses: Array[Dictionary] = []
	if _player.current_animation != clip:
		_player.play(clip)
	for i in ticks:
		_fox.rotation.y += turning * TICK
		_fox.position += _fox.basis.z * speed * TICK
		_player.advance(TICK)
		_sway._physics_process(TICK)
		_sway._process(TICK)
		await get_tree().process_frame
		poses.append(_posed.duplicate())
	return poses


func _span(poses: Array[Dictionary], value: Callable) -> Vector2:
	var span := Vector2(INF, -INF)
	for pose in poses:
		var at: float = value.call(pose)
		span = Vector2(minf(span.x, at), maxf(span.y, at))
	return span


func _low_foot(pose: Dictionary) -> float:
	return minf(pose[&"foot.L"].origin.y, pose[&"foot.R"].origin.y)


func _tail_side(pose: Dictionary) -> float:
	return pose[&"tail.2"].origin.x


func _yaw(pose: Dictionary, bone: StringName) -> float:
	var front: Vector3 = pose[bone].basis.z
	return rad_to_deg(atan2(front.x, front.z))


func _reset() -> void:
	_sway.look_dir = Vector3.ZERO
	_fox.transform = Transform3D(Basis.IDENTITY, Vector3(100.0, 0.0, 0.0) if _fox.position.x < 50.0 else Vector3.ZERO)
	_player.stop()
	await _play(IDLE, 90)


func test_run() -> void:
	print("\n[GROUP 1] Running")
	_sway.active = false
	await _reset()
	await _play(RUN, 10, 6.0)
	var plain := await _play(RUN, 50, 6.0)
	_sway.active = true
	await _reset()
	await _play(RUN, 60, 6.0)
	var lively := await _play(RUN, 50, 6.0)
	var head := func(pose: Dictionary) -> float: return pose[&"head"].origin.y
	var before := _span(plain, head)
	var after := _span(lively, head)
	assert_true(after.y - after.x > (before.y - before.x) * 1.5, "the head bobs clearly more than in the clip (%.3f m, was %.3f m)" % [after.y - after.x, before.y - before.x])
	assert_true(_span(lively, _low_foot).x > _span(plain, _low_foot).x - 0.01, "the feet never go lower than in the clip")
	assert_true(_span(lively, _low_foot).y > _span(plain, _low_foot).y + 0.02, "both feet leave the ground between two steps")
	var still := _span(plain, _tail_side)
	var wag := _span(lively, _tail_side)
	assert_true(still.y - still.x < 0.02 and wag.y - wag.x > 0.05 and wag.x < 0.0 and wag.y > 0.0, "the tail swings to both sides (%.2f m)" % (wag.y - wag.x))
	var chest := _span(lively, func(pose: Dictionary) -> float: return _yaw(pose, &"spine"))
	var hips := _span(lively, func(pose: Dictionary) -> float: return _yaw(pose, &"hips"))
	var eyes := _span(lively, func(pose: Dictionary) -> float: return _yaw(pose, &"head"))
	assert_true(chest.y > 4.0 and chest.x < -4.0 and hips.y > 6.0 and hips.x < -6.0, "chest and hips turn to both sides")
	assert_true(eyes.y - eyes.x < 5.0, "the head keeps looking ahead (%.1f degrees)" % (eyes.y - eyes.x))
	var against := 0.0
	for pose in lively:
		against += _yaw(pose, &"spine") * _yaw(pose, &"hips")
	assert_true(against < 0.0, "they turn against each other")
	var stride := func(poses: Array[Dictionary]) -> float:
		var span := _span(poses, func(pose: Dictionary) -> float: return pose[&"foot.L"].origin.z)
		return span.y - span.x
	assert_true(stride.call(lively) > stride.call(plain), "the steps are longer (%.2f m, was %.2f m)" % [stride.call(lively), stride.call(plain)])


func test_idle() -> void:
	print("\n[GROUP 2] Standing")
	await _reset()
	var poses := await _play(IDLE, 200)
	var wag := _span(poses, _tail_side)
	assert_true(wag.y - wag.x > 0.04, "the tail sways slowly")
	var feet := _span(poses, func(pose: Dictionary) -> float: return pose[&"foot.L"].origin.y)
	assert_true(feet.y - feet.x < 0.01, "the feet stay where they are")
	var head := _span(poses, func(pose: Dictionary) -> float: return pose[&"head"].origin.z)
	assert_true(head.y - head.x > 0.008, "the chest breathes")


func test_untouched() -> void:
	print("\n[GROUP 3] What stays as it is")
	await _reset()
	await _play(SWING, 14)
	assert_true(_sway.run_weight() == 0.0 and _sway.idle_weight() == 0.0, "nothing is added to a swing")
	var bones: Array[StringName] = [&"root", &"hips", &"spine", &"head", &"upper_arm.R", &"hand.R", &"thigh.L"]
	var same := bones.all(func(bone: StringName) -> bool:
		return _posed[bone].is_equal_approx(_skeleton.get_bone_global_pose(_skeleton.find_bone(bone))))
	assert_true(same, "a swing keeps every joint of its clip, the sword hand too")
	_player.play(&"general/Death_A")
	await _play(&"general/Death_A", 40)
	var tail := _skeleton.find_bone(&"tail.1")
	assert_true(_posed[&"tail.1"].is_equal_approx(_skeleton.get_bone_global_pose(tail)), "the fallen fox lies still")


func test_turns() -> void:
	print("\n[GROUP 4] Turns, start and stop")
	await _reset()
	await _play(RUN, 60, 6.0)
	var tilt := func(poses: Array[Dictionary]) -> float: return rad_to_deg(asin(poses.back()[&"root"].basis.x.y))
	var left := await _play(RUN, 40, 6.0, 3.0)
	assert_true(tilt.call(left) < -2.0, "it leans into a turn to its left")
	var right := await _play(RUN, 60, 6.0, -3.0)
	assert_true(tilt.call(right) > 2.0, "and into one to its right")
	await _play(RUN, 90, 6.0)
	assert_true(absf(_sway._lean.at) < 0.3 and absf(_sway._drag.at) < 0.6, "it is upright again once it runs straight")
	await _play(IDLE, 8)
	assert_true(_sway._pitch.at < -3.0, "it tips back as it stops")
	await _reset()
	await _play(RUN, 8, 6.0)
	assert_true(_sway._pitch.at > 3.0, "and forward as it sets off")
	await _reset()
	_sway.look_dir = Vector3(1.0, 0.0, 1.0)
	var poses := await _play(IDLE, 90)
	assert_true(absf(_yaw(poses.back(), &"head") - 45.0) < 8.0, "the head turns to where the camera looks (%.0f of 45 degrees)" % _yaw(poses.back(), &"head"))
	_sway.look_dir = Vector3(0.1, 0.0, -1.0)
	poses = await _play(IDLE, 90)
	assert_true(absf(_yaw(poses.back(), &"head")) < 8.0, "behind its back it does not try")
	_fox.position += Vector3(30.0, 0.0, 0.0)
	_fox.rotation.y += 2.0
	await _play(IDLE, 1)
	assert_true(_sway._drag.at == 0.0 and _sway._lean.at == 0.0, "being placed somewhere else shakes nothing")


func test_commander() -> void:
	print("\n[GROUP 5] The commander's turning")
	var commander := COMMANDER.instantiate()
	add_child(commander)
	commander.set_physics_process(false)
	await get_tree().process_frame
	assert_true(commander._body_sway != null, "the commander has the added movement")
	var pivot: Node3D = commander._aim_pivot
	commander.face_toward(Vector3.BACK)
	var last := pivot.rotation.y
	var steps: Array[float] = []
	var over := false
	for i in 30:
		commander._ease_yaw(2.5, TICK)
		steps.append(pivot.rotation.y - last)
		over = over or pivot.rotation.y > 2.5001
		last = pivot.rotation.y
	assert_true(absf(pivot.rotation.y - 2.5) < 0.02, "a turn is done within half a second")
	assert_true(not over and steps.min() >= 0.0, "it never swings past")
	assert_true(steps[0] < steps.max() * 0.75 and steps[29] < steps.max() * 0.05, "it starts and ends softly")
	commander.face_toward(Vector3(sin(3.0), 0.0, cos(3.0)))
	commander._ease_yaw(-3.0, TICK)
	assert_true(absf(pivot.rotation.y) > 3.0, "it takes the short way round")
	var fine := 0.0
	for ticks: int in [15, 60]:
		commander.face_toward(Vector3.BACK)
		for i in ticks:
			commander._ease_yaw(1.0, 0.25 / ticks)
		if fine == 0.0:
			fine = pivot.rotation.y
		else:
			assert_true(absf(fine - pivot.rotation.y) < 0.001, "it turns the same at any tick length")
	commander.face_toward(Vector3.BACK)
	commander._ease_yaw(2.0, TICK)
	commander.is_attacking = true
	commander._attack_strike_dir = Vector3.RIGHT
	commander._turn_model(TICK, Vector3.ZERO)
	assert_true(is_equal_approx(pivot.rotation.y, PI / 2.0), "a swing still faces its cut at once")
	commander.is_attacking = false
	commander._turn_model(TICK, Vector3.ZERO)
	assert_true(is_equal_approx(pivot.rotation.y, PI / 2.0), "and no older turn runs on after it")
	commander.free()
