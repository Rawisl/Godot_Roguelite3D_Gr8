extends Node3D
## Integration checks for entering and leaving the chase view, camera motion and cursor ownership.

const ROOM_SCENE := preload("res://levels/corridor/hazard_room.tscn")
const ROOM_BUILDER := preload("res://levels/corridor/hazard_room_builder.gd")

var passes := 0
var fails := 0
var room: HazardRoom
var commander: Node3D
var rig: CameraRig
var corridor_camera: Camera3D
var bounds: CameraBounds
var frames: Array[StringName] = []


func _ready() -> void:
	commander = Node3D.new()
	commander.add_to_group(&"commander")
	add_child(commander)
	room = ROOM_SCENE.instantiate() as HazardRoom
	room.position = Vector3(0, 0, 100)
	add_child(room)
	# The physics server sees the room's bodies only after a physics frame.
	await get_tree().physics_frame
	EventBus.camera_frame_changed.connect(func(frame: StringName) -> void: frames.append(frame))
	_test_entry_and_motion()
	_test_cursor_and_zoom()
	_test_exit_orders()
	_test_walls_do_not_pull_camera()
	_test_crossing_keeps_view()
	_test_room_intro_is_top_down()
	_test_chase_blend()
	_clear_rig()
	room.free()
	commander.free()
	print("[test] done: %d passed, %d failed" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _new_rig() -> void:
	_clear_rig()
	bounds = CameraBounds.new()
	add_child(bounds)
	rig = CameraRig.new()
	rig.bounds = bounds
	corridor_camera = Camera3D.new()
	corridor_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	rig.add_child(corridor_camera)
	add_child(rig)
	corridor_camera.look_at_from_position(Vector3(16, 16, 16), Vector3.ZERO)
	corridor_camera.current = true
	frames.clear()


func _clear_rig() -> void:
	if rig != null:
		rig.free()
		rig = null
	if bounds != null:
		bounds.free()
		bounds = null


func _chase() -> Camera3D:
	return rig.get_node("ChaseCamera") as Camera3D


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[test] OK %s" % label)
	else:
		fails += 1
		printerr("[test] FAIL %s" % label)


func _test_crossing_keeps_view() -> void:
	_new_rig()
	commander.position = Vector3.ZERO
	rig.reduced_motion = true
	var view := get_viewport().get_camera_3d()
	var before := view.global_transform
	var origin := commander.global_position
	EventBus.hazard_trial_crossing_started.emit(origin)
	_step(0.12)
	_check(view.global_transform.is_equal_approx(before), "the crossing holds the active camera pose")
	commander.global_position = room.get_commander_spawn().global_position
	EventBus.hazard_trial_entered.emit(5, [])
	var forward := -view.global_basis.z
	forward.y = 0.0
	_check(get_viewport().get_camera_3d() == view
			and forward.normalized().dot(room.get_far_direction()) > 0.999
			and is_equal_approx(view.global_basis.z.y, before.basis.z.y),
		"the top-down room keeps the camera's pitch and turns it to face the pads")
	_check(is_equal_approx(corridor_camera.size, maxf(room.top_down_size, bounds.camera_size_frontline)),
		"after the crossing the top-down room pulls out to the room's top-down size")
	EventBus.hazard_trial_intro_finished.emit()
	_check(get_viewport().get_camera_3d() == view, "the pillars up, a top-down player stays top-down")
	commander.global_position = origin
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	_check(get_viewport().get_camera_3d() == view, "leaving keeps the player's camera choice")


## A third-person player sees the fall and the rising pillars top-down, then gets the chase back.
func _test_room_intro_is_top_down() -> void:
	_new_rig()
	commander.position = Vector3.ZERO
	rig.toggle_view()
	EventBus.hazard_trial_crossing_started.emit(commander.global_position)
	_check(get_viewport().get_camera_3d() == corridor_camera and rig.get_view() == &"TOP_DOWN",
			"intro: the fall starts from the top-down camera")
	EventBus.hazard_trial_crossing_cancelled.emit()
	_check(rig.is_third_person(), "intro: a cancelled fall gives third person back")
	EventBus.hazard_trial_crossing_started.emit(commander.global_position)
	commander.global_position = room.get_commander_spawn().global_position
	EventBus.hazard_trial_entered.emit(5, [])
	_step(1.0)
	rig.toggle_view()
	_check(not rig.is_third_person() and rig.is_third_person_chosen(),
			"intro: the room stays top-down while the pillars rise, and the view key waits")
	var shown := corridor_camera.global_transform
	EventBus.hazard_trial_intro_finished.emit()
	_check(rig.is_third_person() and rig._blend_left > 0.0
			and _chase().global_transform.is_equal_approx(shown),
			"intro: the pillars up, third person eases in from the framing on screen")
	var farthest := 0.0
	for spawn in room.get_enemy_spawns():
		farthest = maxf(farthest, _chase().global_position.distance_to(spawn.global_position))
	_check(farthest < ROOM_BUILDER.SKY_RADIUS, "intro: the ease starts near enough for the sky not to hide the pads")
	_step(1.5)
	var forward := -_chase().global_basis.z
	forward.y = 0.0
	_check(forward.normalized().dot(room.get_far_direction()) > 0.999, "intro: third person faces the pads")
	EventBus.hazard_trial_exited.emit(&"BOSS_DIED", 0, 0, 0.0, 0)
	_check(rig.is_third_person(), "intro: leaving keeps third person")
	commander.position = Vector3.ZERO
	EventBus.hazard_trial_crossing_started.emit(commander.global_position)
	EventBus.hazard_trial_entered.emit(5, [])
	EventBus.hazard_trial_exited.emit(&"RUN_ENDED", 0, 0, 0.0, 0)
	_check(rig.is_third_person(), "intro: a room dropped before the pillars are up gives third person back")


## After a crossing seen from the isometric camera, third person eases in instead of cutting.
func _test_chase_blend() -> void:
	_new_rig()
	commander.global_position = room.get_commander_spawn().global_position
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.hazard_trial_entered.emit(5, [])
	_check(not rig.is_third_person(), "blend: the room starts top-down when the arena was")
	rig._third_person_chosen = true
	rig._apply_hazard_view(true)
	var target_fov := room.chase_camera.fov
	_check(rig.is_third_person() and rig._blend_left > 0.0 and absf(_chase().fov - target_fov) > 1.0,
			"blend: the chase starts from the isometric framing")
	var yaw := rig._orbit.yaw
	rig._input(_motion(Vector2(100, 0)))
	_check(is_equal_approx(rig._orbit.yaw, yaw), "blend: the mouse does not turn the view meanwhile")
	_step(0.3)
	_check(rig._blend_left > 0.0 and absf(_chase().fov - target_fov) > 0.01, "blend: it is still easing")
	_step(1.2)
	_check(rig._blend_left == 0.0 and absf(_chase().fov - target_fov) < 0.01
			and _chase().global_position.distance_to(_wanted_camera()) < 0.05,
			"blend: it ends on the orbit's own pose and field of view")


func _step(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		var dt := minf(0.016, seconds - elapsed)
		TimeManager.real_time += dt
		TimeManager.game_time += dt
		rig._process(dt)
		rig._follow(dt)
		elapsed += dt


func _motion(relative: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.screen_relative = relative
	return event


func _wheel(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return event


func _enter() -> void:
	commander.global_position = room.get_commander_spawn().global_position
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	# The room takes the view the arena had: third person, so these checks see the chase camera.
	rig.toggle_view()
	frames.clear()
	EventBus.hazard_trial_entered.emit(5, [])


func _test_entry_and_motion() -> void:
	_new_rig()
	_enter()
	var chase := _chase()
	_check(get_viewport().get_camera_3d() == chase
			and chase.projection == Camera3D.PROJECTION_PERSPECTIVE
			and frames == [&"HAZARD_TRIAL"], "entering cuts to the perspective frame once")
	_check(rig._orbit.zoom == 1.0 and absf(rig._orbit.pitch_deg - room.chase_camera.pitch_deg) < 0.01, "entry resets orbit")
	var start := rig.position
	# Steps below the teleport distance, so the chase follows instead of cutting.
	for i in 5:
		commander.global_position += Vector3(1.6, 0, 0.8)
		_step(0.016)
	_check(rig.position.distance_to(start) > 0.0
			and rig.position.distance_to(commander.global_position) > 1.0,
			"the camera follows the commander smoothly")
	_step(1.0)
	_check(rig.position.distance_to(commander.global_position) < 0.05,
			"the chase catches the commander")
	var yaw := rig._orbit.yaw
	rig._input(_motion(Vector2(100, -100000)))
	_check(absf(angle_difference(rig._orbit.yaw, yaw) - deg_to_rad(100 * rig.mouse_sensitivity)) < 0.001
			and absf(rig._orbit.pitch_deg - room.chase_camera.pitch_max_deg) < 0.01,
			"mouse look turns yaw and clamps pitch")
	var floor_ok := true
	for pitch in [room.chase_camera.pitch_min_deg, room.chase_camera.far_pitch_deg, room.chase_camera.pitch_max_deg]:
		rig._orbit.pitch_deg = pitch
		for zoom in [room.chase_camera.zoom_min, 1.0]:
			rig._orbit.zoom = zoom
			rig._orbit.place(rig.global_position)
			floor_ok = floor_ok and chase.global_position.y - rig.global_position.y >= room.chase_camera.min_height - 0.001
	_check(floor_ok, "the camera stays above the floor across pitch and zoom limits")


func _test_cursor_and_zoom() -> void:
	rig._orbit.pitch_deg = room.chase_camera.far_pitch_deg
	rig._orbit.zoom = 1.0
	rig._orbit.zoom_target = 1.0
	rig._orbit.place(rig.global_position)
	rig._input(_wheel(MOUSE_BUTTON_WHEEL_UP))
	_step(1.0)
	_check(absf(rig._orbit.zoom - (1.0 - room.chase_camera.zoom_step)) < 0.01,
			"the wheel zooms toward the camera")
	for i in 30:
		rig._input(_wheel(MOUSE_BUTTON_WHEEL_UP))
	_step(1.0)
	_check(absf(rig._orbit.zoom - room.chase_camera.zoom_min) < 0.01,
			"zoom stops at the room's minimum")
	var key := InputEventKey.new()
	key.physical_keycode = rig.free_cursor_key
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	_step(0.016)
	var yaw := rig._orbit.yaw
	rig._input(_motion(Vector2(100, 0)))
	_check(not rig.is_cursor_captured() and is_equal_approx(rig._orbit.yaw, yaw),
			"holding Alt frees the cursor without turning the view")
	var released := InputEventKey.new()
	released.physical_keycode = rig.free_cursor_key
	released.pressed = false
	Input.parse_input_event(released)
	Input.flush_buffered_events()
	_step(0.016)
	_check(rig.is_cursor_captured(), "releasing Alt recaptures the cursor")
	TimeManager.request_pause(TimeManager.REASON_USER)
	_check(not rig.is_cursor_captured() and not rig.get_node("Crosshair").visible,
			"pause frees the cursor and hides the crosshair")
	yaw = rig._orbit.yaw
	rig._input(_motion(Vector2(100, 0)))
	_check(is_equal_approx(rig._orbit.yaw, yaw), "free cursor does not turn the view")
	TimeManager.release_pause(TimeManager.REASON_USER)
	_check(rig.is_cursor_captured(), "unpausing captures the cursor")


## Where the camera stands with nothing in the way, from the orbit's own numbers.
func _wanted_camera() -> Vector3:
	var orbit := rig._orbit
	var basis := Basis.from_euler(Vector3(deg_to_rad(orbit.pitch_deg), orbit.yaw, 0.0))
	var pivot := rig.global_position + Vector3.UP * orbit.pivot_height
	return pivot + basis.z * orbit.orbit_distance() + basis.x * orbit.shoulder


func _test_walls_do_not_pull_camera() -> void:
	_new_rig()
	_enter()
	var settings := room.chase_camera
	var ignored := room.get_camera_ignored_bodies()
	var floor_body := room.get_node("Geometry/Floor") as StaticBody3D
	_check(ignored.size() == 1 and not ignored.has(floor_body.get_rid()),
			"the room hands the camera its walls to pass through, not its floor")
	_check(settings.pitch_max_deg <= 0.0,
			"the room camera never looks up from below the pivot, so it stays above the stones")
	# 0.6 m inside the rim, on the side the camera backs onto at yaw 0.
	var spawn_y := room.get_commander_spawn().global_position.y
	commander.global_position = Vector3(room.global_position.x, spawn_y, room.global_position.z + 14.4)
	rig._orbit.yaw = 0.0
	var free := true
	for pitch in [settings.pitch_min_deg, settings.pitch_deg, settings.far_pitch_deg, settings.pitch_max_deg]:
		rig._orbit.pitch_deg = pitch
		rig._snap_chase()
		_step(0.3)
		free = free and _chase().global_position.distance_to(_wanted_camera()) < 0.05
	_check(free, "next to the rim the camera keeps its full distance at every pitch")
	# The same spot with the walls counted again: the 3 m collision does pull the camera in.
	rig._orbit.pitch_deg = settings.pitch_deg
	rig._orbit.exclude_extra(CameraRig.NO_BODIES)
	rig._orbit.snap(rig.global_position)
	_check(_chase().global_position.distance_to(_wanted_camera()) > 0.5,
			"without the exception the invisible wall pulls the camera in at that spot")
	# The floor still counts: a camera tilted past the limit stays above it.
	rig._orbit.pitch_deg = 30.0
	rig._snap_chase()
	_check(_chase().global_position.y - rig.global_position.y >= settings.min_height - 0.001,
			"the camera stays above the floor even tilted past the room's limit")


func _test_exit_orders() -> void:
	# Back to the top-down choice, so leaving returns to the corridor camera.
	rig.toggle_view()
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_check(get_viewport().get_camera_3d() == corridor_camera
			and frames == [&"HAZARD_TRIAL", &"FRONTLINE"]
			and not rig.is_third_person(), "leaving restores the corridor once, in the commander's own frame")
	_new_rig()
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	frames.clear()
	EventBus.state_changed.emit(&"HAZARD_TRIAL", GameState.wave_state)
	commander.global_position = room.get_commander_spawn().global_position
	EventBus.hazard_trial_entered.emit(5, [])
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	EventBus.hazard_trial_exited.emit(&"LEFT", 0, 0, 0.0, 0)
	_check(frames == [&"HAZARD_TRIAL", &"FRONTLINE"]
			and get_viewport().get_camera_3d() == corridor_camera,
			"the opposite signal order also restores the corridor once")
