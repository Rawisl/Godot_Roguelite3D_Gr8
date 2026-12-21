extends Node3D
## Manual test for CameraRig follow, frontline size and the reduced motion setting. Not shipped.
## Run with F6, prints OK/FAIL per case then quits.

var _pass := 0
var _fail := 0
var _rig: CameraRig
var _camera: Camera3D
var _commander: Node3D

func _ready() -> void:
	_commander = Node3D.new()
	_commander.add_to_group(&"commander")
	add_child(_commander)
	_run()
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)

func _new_rig() -> void:
	if _rig != null:
		_rig.bounds.free()
		_rig.free()
	_rig = CameraRig.new()
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_rig.add_child(_camera)
	var bounds := CameraBounds.new()
	add_child(bounds)
	_rig.bounds = bounds
	add_child(_rig)
	_camera.look_at_from_position(Vector3(16, 16, 16), Vector3.ZERO)
	_camera.current = true
	_commander.global_position = Vector3.ZERO

func _step(seconds: float, tick := 0.016) -> void:
	var left := seconds
	while left > 0.0:
		var dt := minf(tick, left)
		TimeManager.real_time += dt
		_rig._process(dt)
		_rig._follow(dt)
		left -= tick

func _release_all() -> void:
	for action in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		Input.action_release(action)

func _run() -> void:
	_new_rig()
	Input.action_press(&"move_right")
	_step(1.0)
	_check("the movement keys do not pan the camera", _rig.position.is_zero_approx())
	_release_all()

	# Frontline follows the commander with smoothing instead of returning home.
	_new_rig()
	_commander.global_position = Vector3(6, 0, 1)
	_step(0.05)
	_check("follow is smoothed, not a snap", _rig.position.x > 0.1 and _rig.position.x < 5.0)
	_step(1.5)
	_check("follow settles on the commander", _rig.position.distance_to(Vector3(6, 0, 1)) < 0.05)

	# The ortho size stays at the frontline size; PREP does not change it.
	_new_rig()
	_check("frontline starts at the frontline size", is_equal_approx(_camera.size, _rig.bounds.camera_size_frontline))
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_step(0.6)
	_check("PREP keeps the frontline size", is_equal_approx(_camera.size, _rig.bounds.camera_size_frontline))
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_step(0.6)
	_check("a new wave keeps it too", is_equal_approx(_camera.size, _rig.bounds.camera_size_frontline) and not _rig.is_gliding())

	# The reduced motion setting follows the settings signal.
	_new_rig()
	_rig.reduced_motion = true
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)
	_check("setting turns reduced motion off", not _rig.reduced_motion)

	# A hit stop that begins in a physics tick holds the follow: no jump onto a running commander.
	_new_rig()
	_commander.global_position = Vector3(1, 0, 0)
	TimeManager.hit_stop(0.1)
	_rig._follow(0.5)
	_check("a hit stop holds the camera still", _rig.position.is_zero_approx())

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[test] %s %s" % [label, "OK" if ok else "FAIL"])
