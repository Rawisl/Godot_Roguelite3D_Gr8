extends Node
## Camera in the real game: loads main.tscn and drives the wave manager and the commander's
## ModeSwitch (Tab, Recall, Deploy) instead of sending signals by hand. Not shipped.
## Run with F6, prints OK/FAIL per case then quits.

const MAIN_SCENE := "res://main.tscn"
const DIALOG_SCENE := preload("res://ui/screens/confirm_dialog.tscn")
## The rig moves the focus on the ground, so it is compared on X and Z only.
const NEAR := 0.15
const LOCK_TOLERANCE := 0.02

var _pass := 0
var _fail := 0
var _main: Node
var _rig: CameraRig
var _camera: Camera3D
var _commander: Node3D
var _switch: ModeSwitch
var _waves: WaveManager


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The game's window shape; a headless run would otherwise frame a square.
	get_tree().root.size = Vector2i(1920, 1080)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child(_main)
	await _frames(5)
	_rig = _main.find_child("CameraRig", true, false) as CameraRig
	_waves = _main.find_child("WaveManager", true, false) as WaveManager
	_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
	if _commander == null:
		_commander = _spawn_commander()
		await _frames(2)
	_switch = _commander.find_child("ModeSwitch", true, false) as ModeSwitch if _commander != null else null
	if _rig == null or _waves == null or _switch == null or _rig.bounds == null:
		print("[test] FAIL main.tscn is missing the camera rig, its bounds, the wave manager or the commander")
		get_tree().quit(1)
		return
	_camera = _rig.find_child("*", true, false) as Camera3D
	await _run()
	_release_moves()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _run() -> void:
	var bounds := _rig.bounds

	# PREP has no camera frame of its own since Update 1: Frontline keeps following the
	# commander at the Frontline size, and the view stays top-down.
	_waves.start_prep()
	_check("entering PREP starts no glide", not _rig.is_gliding())
	await _wait(0.6)
	_check("PREP keeps the top-down view", not _rig.is_third_person())
	_check("PREP keeps the Frontline size", is_equal_approx(_camera.size, bounds.camera_size_frontline))
	_check("PREP keeps following the commander", _near(_focus(), _flat(bounds.clamp_focus(_commander.global_position, true)), 0.5))

	# The bounds reach both ends of the map.
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	var spawn := get_tree().get_first_node_in_group(&"spawn_zone") as Node3D
	if fortress != null:
		_check("Fortress is in frame with the focus at the left end", _in_frame_at_end(fortress.global_position, -1))
	if spawn != null:
		_check("spawn zone is in frame with the focus at the right end", _in_frame_at_end(spawn.global_position, 1))

	# Tab: Commander mode, focus on the commander at the command post.
	# A key held when the context changes stays ignored until it is released, even after the glide.
	_key(KEY_W, true)
	# The key has to be down before the context changes.
	await _frames(2)
	_enter_commander()
	await _frames(2)
	_check("Recall in PREP enters Commander mode", _commander.is_commander_mode)
	_check("the switch starts a 0.5 s glide", _rig.is_gliding())
	await _wait(0.8)
	var post := _flat(bounds.clamp_focus(_commander.global_position))
	_check("Commander mode focuses the commander, kept in the bounds", _near(_focus(), post))
	_check("Commander mode uses the overview size", is_equal_approx(_camera.size, bounds.camera_size_overview))
	_check("a key held through the change does not drift the camera after the glide", not _rig.is_gliding() and _near(_focus(), post))
	_key(KEY_W, false)
	await _frames(1)

	# Pan, then C brings it back.
	await _hold(&"move_right", 0.4)
	_check("WASD pans in Commander mode", _focus().distance_to(post) > 1.0)
	# Holding a pan key well past each end stops at the bounds.
	var rect := bounds.get_rect()
	# Long enough to cross the whole bounds from the commander at the Fortress.
	await _hold(&"move_right", maxf(5.2, rect.size.x / _rig.camera_pan_speed + 1.0))
	_check("holding right stops at the spawn end of the bounds", _focus().x <= rect.end.x + NEAR and _focus().x >= rect.end.x - 1.0)
	await _hold(&"move_left", maxf(6.0, rect.size.x / _rig.camera_pan_speed + 1.0))
	_check("holding left stops at the Fortress end of the bounds", _focus().x >= rect.position.x - NEAR and _focus().x <= rect.position.x + 1.0)
	await _hold(&"move_up", 2.0)
	await _hold(&"move_down", 0.01)
	_check("panning across the corridor stays in the bounds", rect.grow(NEAR).has_point(Vector2(_focus().x, _focus().z)))
	_press(&"camera_recenter")
	await _wait(0.1)
	_check("recenter glides, it does not jump", _rig.is_gliding() and _focus().distance_to(post) > NEAR)
	await _wait(0.3)
	_check("C returns to the commander in 0.3 s", _near(_focus(), post))

	# Pan still works while paused, on the real-time clock.
	TimeManager.request_pause(TimeManager.REASON_USER)
	await _hold(&"move_left", 0.3)
	_check("WASD pans while paused", _focus().distance_to(post) > 1.0)
	TimeManager.release_pause(TimeManager.REASON_USER)
	_press(&"camera_recenter")
	await _wait(0.4)

	# A wave starting in Commander mode does not move the camera either.
	await _hold(&"move_right", 0.4)
	var panned := _focus()
	_waves.start_combat()
	await _wait(0.3)
	_check("COMBAT starting does not move the Commander-mode camera", _near(_focus(), panned))
	_waves.start_prep()
	await _wait(0.3)
	_check("PREP starting does not move it either", _near(_focus(), panned))

	# Deploy, then Commander again: no remembered pan.
	_switch.cooldown_left = 0.0
	_switch.request()
	await _wait(0.6)
	_check("Deploy in PREP goes back to the commander", _near(_focus(), _flat(bounds.clamp_focus(_commander.global_position, true)), 0.5))
	_switch.cooldown_left = 0.0
	_enter_commander()
	await _wait(0.6)
	_check("entering Commander again does not keep the old pan", _near(_focus(), post))
	_switch.cooldown_left = 0.0
	_switch.request()
	await _wait(0.6)

	# COMBAT in Frontline: follow the commander at the Frontline size, no pan, no recenter.
	_waves.start_combat()
	await _wait(0.6)
	_check("COMBAT uses the Frontline size", is_equal_approx(_camera.size, bounds.camera_size_frontline))
	_check("Frontline focuses the commander", _near(_focus(), _flat(bounds.clamp_focus(_commander.global_position)), 0.5))
	var reach := _ground_half_width()
	print("[test] Frontline shows %.1f m left and %.1f m right of the focus along the corridor" % [reach.x, reach.y])
	_check("Frontline shows about 12-14 m each side", reach.x >= 12.0 and reach.y >= 12.0 and reach.x <= 14.0 and reach.y <= 14.0)
	var before := _focus()
	await _hold(&"move_up", 0.3)
	_check("WASD moved the commander, so the camera moved with it", _focus().distance_to(before) > 0.3)
	# The follow is smoothed over 0.15 s, so it settles shortly after the commander stops.
	await _wait(0.6)
	_check("Frontline follows the commander when it walks", _near(_focus(), _flat(bounds.clamp_focus(_commander.global_position))))
	# The commander at the far walkable point of either end of the corridor: the camera follows but
	# stays in the bounds.
	var walk_back := _commander.global_position
	var front_rect := bounds.get_rect(true)
	var nav_map := _commander.get_world_3d().navigation_map
	for side in [1.0, -1.0]:
		var far := NavigationServer3D.map_get_closest_point(nav_map, Vector3(side * 60.0, 0.0, walk_back.z))
		_commander.global_position = far
		await _wait(1.0)
		var f := _focus()
		_check("commander at the %s end (x %.1f): the camera follows and stops at the bounds" % ["spawn" if side > 0.0 else "Fortress", far.x],
			front_rect.grow(NEAR).has_point(Vector2(f.x, f.z)) and _near(f, _flat(bounds.clamp_focus(_commander.global_position, true)), 0.3))
	_commander.global_position = walk_back
	await _wait(0.8)
	var stand := _focus()
	_press(&"camera_recenter")
	await _wait(0.2)
	_check("C does nothing in Frontline", _near(_focus(), stand))

	# Recall in COMBAT: after the channel, Commander mode at the command post.
	_switch.request()
	_check("Recall starts a channel in COMBAT", _switch.is_recalling())
	var recall_end := TimeManager.real_time + 10.0
	while _switch.is_recalling() and TimeManager.real_time < recall_end:
		await _frames(1)
	_check("Recall finishes within 10 s", not _switch.is_recalling())
	await _wait(0.6)
	_check("after Recall the camera is on the command post", _near(_focus(), _flat(bounds.clamp_focus(_commander.global_position))))
	_check("after Recall the size is overview", is_equal_approx(_camera.size, bounds.camera_size_overview))

	# Deploy in COMBAT: back to Frontline on the landing point.
	await _wait(maxf(_switch.cooldown_left, 0.0) / maxf(Engine.time_scale, 0.001) + 0.1)
	_key(KEY_W, true)
	_tab()
	await _frames(2)
	_check("Deploy leaves Commander mode", not _commander.is_commander_mode)
	_check("Deploy starts a glide", _rig.is_gliding())
	await _wait(0.6)
	_check("after Deploy the camera is on the commander", _near(_focus(), _flat(bounds.clamp_focus(_commander.global_position)), 0.5))
	_check("after Deploy the size is Frontline", is_equal_approx(_camera.size, bounds.camera_size_frontline))
	var landing := _flat(_commander.global_position)
	var deploy_focus := _focus()
	await _wait(0.25)
	_check("holding W through Deploy does not move the commander or camera",
		_movement_unchanged(landing, deploy_focus))
	_key(KEY_W, false)
	await _frames(1)
	await _hold_w()
	_check("pressing W again after Deploy moves the commander", not _near(_flat(_commander.global_position), landing))

	# Reduced motion turning glides into cuts is covered by test_camera_rig.
	_waves.start_prep()
	await _frames(2)
	await _test_dialog_lock()


func _test_dialog_lock() -> void:
	# The pan part runs in Commander mode, the only context where WASD pans.
	await _switch_mode(true)
	_key(KEY_D, true)
	await _wait(0.2)
	var focus_before := _focus()
	_open_test_dialog()
	await _wait(0.2)
	_check("opening a dialog stops a pan already in progress", _near(_focus(), focus_before, LOCK_TOLERANCE))
	_key(KEY_D, false)
	await _check_wasd_locked("Commander dialog")
	_key(KEY_W, true)
	await _frames(1)
	focus_before = _focus()
	ScreenManager.close_top_dialog()
	await _wait(0.3)
	_check("holding W while closing a dialog does not pan", _near(_focus(), focus_before, LOCK_TOLERANCE))
	_key(KEY_W, false)
	await _frames(1)
	await _hold_w()
	_check("pressing W again after a dialog pans", not _near(_focus(), focus_before))

	await _switch_mode(false)
	_waves.start_combat()
	await _wait(0.6)
	_open_test_dialog()
	await _check_wasd_locked("Frontline dialog")
	_key(KEY_W, true)
	await _frames(1)
	var position_before := _flat(_commander.global_position)
	focus_before = _focus()
	ScreenManager.close_top_dialog()
	await _wait(0.25)
	_check("holding W while closing a dialog does not move the commander or camera",
		_movement_unchanged(position_before, focus_before))
	_key(KEY_W, false)
	await _frames(1)
	await _hold_w()
	_check("pressing W again after a dialog moves the commander", not _near(_flat(_commander.global_position), position_before))


## Recall (to Commander mode) or Deploy, waiting out the cooldown and the channel.
func _switch_mode(to_commander: bool) -> void:
	if _commander.is_commander_mode == to_commander:
		return
	await _wait(maxf(_switch.cooldown_left, 0.0) / maxf(Engine.time_scale, 0.001) + 0.1)
	_switch.request()
	var end := TimeManager.real_time + 10.0
	while _commander.is_commander_mode != to_commander and TimeManager.real_time < end:
		await _frames(1)
	await _wait(0.6)
	_check("switched to %s" % ("Commander" if to_commander else "Frontline"), _commander.is_commander_mode == to_commander)


func _open_test_dialog() -> void:
	var dialog := DIALOG_SCENE.instantiate() as Control
	dialog.setup(&"reward.skip.title", &"reward.skip.body")
	_check("the real dialog opens", ScreenManager.open_dialog(dialog))


func _check_wasd_locked(context: String) -> void:
	for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		var position_before := _flat(_commander.global_position)
		var focus_before := _focus()
		_key(key, true)
		await _wait(0.15)
		_check("%s ignores %s" % [context, char(key)], _movement_unchanged(position_before, focus_before))
		_key(key, false)
		await _frames(1)


func _movement_unchanged(commander_position: Vector3, focus: Vector3) -> bool:
	return _near(_flat(_commander.global_position), commander_position, LOCK_TOLERANCE) \
		and _near(_focus(), focus, LOCK_TOLERANCE)


## Recall without waiting for its channel; the camera only cares about the mode change.
func _enter_commander() -> void:
	_switch.request()
	_switch._finish_recall()


func _tab() -> void:
	_key(KEY_TAB, true)
	_key(KEY_TAB, false)


func _hold_w() -> void:
	_key(KEY_W, true)
	await _wait(0.3)
	_key(KEY_W, false)
	await _frames(1)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


## main.tscn has no commander until the run spawns one; place it at the Fortress spawn marker.
func _spawn_commander() -> Node3D:
	var commander := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate() as Node3D
	var level := _main.find_child("Level", true, false)
	(level if level != null else _main).add_child(commander)
	var marker := _main.find_child("FortressSpawn", true, false) as Node3D
	if marker != null:
		commander.global_position = marker.global_position
	return commander


## Metres along the corridor (X) from the focus, on the ground, before each side leaves the frame.
func _ground_half_width() -> Vector2:
	var focus := _flat(_rig.global_position)
	var reach := func(dir: Vector3) -> float:
		var d := 0.0
		while d < 60.0 and _camera.is_position_in_frustum(focus + dir * (d + 0.1)):
			d += 0.1
		return d
	return Vector2(reach.call(Vector3.LEFT), reach.call(Vector3.RIGHT))


## Is the point inside the overview frame when the focus sits at one end of the bounds?
func _in_frame_at_end(point: Vector3, side: int) -> bool:
	var r := _rig.bounds.get_rect()
	var focus := Vector3(r.end.x if side > 0 else r.position.x, 0.0, r.get_center().y)
	var saved_pos := _rig.global_position
	var saved_size := _camera.size
	_rig.global_position = Vector3(focus.x, _rig.global_position.y, focus.z)
	_camera.size = _rig.bounds.camera_size_overview
	var inside := false
	if not _camera.is_position_behind(point):
		var p := _camera.unproject_position(point)
		inside = get_viewport().get_visible_rect().has_point(p)
	_rig.global_position = saved_pos
	_camera.size = saved_size
	return inside


func _focus() -> Vector3:
	return _flat(_rig.global_position)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _near(a: Vector3, b: Vector3, tolerance := NEAR) -> bool:
	return a.distance_to(b) <= tolerance


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Waits real seconds, on the same clock the rig uses.
func _wait(seconds: float) -> void:
	var end := TimeManager.real_time + seconds
	while TimeManager.real_time < end:
		await get_tree().process_frame


func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)
	await _frames(1)


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


func _release_moves() -> void:
	for action in CameraRig.MOVE_ACTIONS:
		Input.action_release(action)


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[test] OK   ", label)
	else:
		_fail += 1
		print("[test] FAIL ", label)
