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

## A great blow steps the view back (EventBus.camera_pull_back_requested) and lets it go again.
func _test_pull_back() -> void:
	_new_rig()
	_rig.reduced_motion = false
	_step(0.1)
	var plain := _camera.size
	EventBus.camera_pull_back_requested.emit(plain * 1.5, 3.0, 0.4)
	_step_game(0.5)
	_check("the view steps back to the height asked for", is_equal_approx(_camera.size, plain * 1.5) and _camera.v_offset > 1.0)
	_rig._glide_size()
	_step_game(1.0)
	_check("a glide of the plain view meanwhile does not grow with it", is_equal_approx(_camera.size, plain * 1.5))
	EventBus.camera_pull_back_requested.emit(0.0, 0.0, 0.3)
	_step_game(0.4)
	_check("and comes back to where it was", is_equal_approx(_camera.size, plain) and is_zero_approx(_camera.v_offset))
	EventBus.camera_pull_back_requested.emit(plain * 0.5, 0.0, 0.1)
	_step_game(0.2)
	_check("a view that shows more already stays as it is", is_equal_approx(_camera.size, plain))
	EventBus.camera_pull_back_requested.emit(0.0, 0.0, 0.1)
	_step_game(0.2)
	_rig.reduced_motion = true
	EventBus.camera_pull_back_requested.emit(plain * 1.5, 3.0, 0.1)
	_step_game(0.2)
	_check("reduced motion leaves it out", is_equal_approx(_camera.size, plain))


func _step_game(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		TimeManager.game_time += 0.016
		_step(0.016)
		left -= 0.016


func _run() -> void:
	_test_pull_back()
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
	_test_sword_overlay()
	_test_mobile_impacts()

	# A hit stop that begins in a physics tick holds the follow: no jump onto a running commander.
	_new_rig()
	_commander.global_position = Vector3(1, 0, 0)
	TimeManager.hit_stop(0.1)
	_rig._follow(0.5)
	_check("a hit stop holds the camera still", _rig.position.is_zero_approx())

func _test_sword_overlay() -> void:
	EventBus.settings_changed.emit(&"settings", &"combat_effects", QualitySettings.HIGH)
	var overlay := _rig._sword_overlay
	overlay._settings_changed(&"settings", &"reduced_motion", false)
	overlay._settings_changed(&"settings", &"reduce_flash", false)
	EventBus.commander_sword_hit.emit(7, Vector3.FORWARD, [])
	EventBus.commander_sword_hit.emit(3, Vector3.FORWARD, [self])
	_check("misses and ordinary hits leave the view clear", not overlay.visible)
	EventBus.commander_sword_hit.emit(4, Vector3.FORWARD, [self])
	_check("hit 4 splits colour without blur", overlay.visible and overlay._material.get_shader_parameter(&"blur") == 0.0 and overlay._material.get_shader_parameter(&"channel_split") > 0.0)
	_step(0.09)
	overlay._process(0.0)
	_check("hit 4 clears after 80 ms", not overlay.visible)
	EventBus.commander_sword_hit.emit(7, Vector3.FORWARD, [self])
	_step(0.09)
	overlay._process(0.0)
	var full_blur: float = overlay._material.get_shader_parameter(&"blur")
	var finisher_split: float = overlay._material.get_shader_parameter(&"channel_split")
	EventBus.commander_hit_by_enemy.emit(true)
	_check("finisher keeps radial blur at 90 ms", overlay.visible and full_blur > 0.0 and overlay._material.get_shader_parameter(&"blur") == full_blur)
	_step(0.07)
	overlay._process(0.0)
	_check("finisher clears after 150 ms", not overlay.visible)
	EventBus.commander_hit_by_enemy.emit(false)
	var light: float = overlay._material.get_shader_parameter(&"blur")
	var enemy_split: float = overlay._material.get_shader_parameter(&"channel_split")
	_check("enemy hits blur and split colour", overlay.visible and light > 0.0 and enemy_split > 0.0)
	_step(0.12)
	overlay._process(0.0)
	EventBus.commander_hit_by_enemy.emit(false)
	_check("High too waits between two hurt effects", not overlay.visible)
	_step(0.14)
	EventBus.commander_hit_by_enemy.emit(true)
	var heavy: float = overlay._material.get_shader_parameter(&"blur")
	var boss_split: float = overlay._material.get_shader_parameter(&"channel_split")
	_check("boss colour split sits between enemy and finisher", enemy_split < boss_split and boss_split < finisher_split)
	_check("boss blur sits between enemy and finisher", light < heavy and heavy < full_blur)
	_step(0.06)
	EventBus.commander_hit_by_enemy.emit(false)
	EventBus.commander_hit_by_enemy.emit(true)
	_step(0.06)
	overlay._process(0.0)
	_check("crowd hits do not extend boss blur", not overlay.visible)
	for key in [&"reduce_flash", &"reduced_motion"]:
		_step(0.3)
		overlay._settings_changed(&"settings", key, true)
		EventBus.commander_hit_by_enemy.emit(true)
		EventBus.commander_sword_hit.emit(7, Vector3.FORWARD, [self])
		_check("%s suppresses the pulse" % key, not overlay.visible)
		overlay._settings_changed(&"settings", key, false)

func _test_mobile_impacts() -> void:
	GameState._settings.erase(&"combat_effects")
	var previous := PhoneInput.enabled
	PhoneInput.enabled = true
	_new_rig()
	PhoneInput.enabled = previous
	var overlay := _rig._sword_overlay
	overlay._settings_changed(&"settings", &"reduced_motion", false)
	overlay._settings_changed(&"settings", &"reduce_flash", false)
	var mat := overlay._material
	_check("mobile uses one blur sample", mat.get_shader_parameter(&"mobile_blur"))
	EventBus.commander_hit_by_enemy.emit(false)
	var split: float = mat.get_shader_parameter(&"channel_split")
	_check("mobile enemy hit only splits colour", overlay.visible and split > 0.0 and mat.get_shader_parameter(&"blur") == 0.0)
	_step(0.12)
	overlay._process(0.0)
	EventBus.commander_hit_by_enemy.emit(true)
	_check("mobile limits incoming effects across enemy types", not overlay.visible)
	EventBus.commander_sword_hit.emit(4, Vector3.FORWARD, [self])
	_check("hit 4 bypasses mobile hurt cooldown", overlay.visible and mat.get_shader_parameter(&"channel_split") > split and mat.get_shader_parameter(&"blur") == 0.0)
	_step(0.14)
	overlay._process(0.0)
	EventBus.commander_hit_by_enemy.emit(true)
	_check("mobile boss keeps stronger split without blur", overlay.visible and mat.get_shader_parameter(&"channel_split") > split and mat.get_shader_parameter(&"blur") == 0.0)
	EventBus.commander_sword_hit.emit(7, Vector3.FORWARD, [self])
	_check("mobile finisher keeps blur and colour split", mat.get_shader_parameter(&"blur") > 0.0 and mat.get_shader_parameter(&"channel_split") > split)
	EventBus.settings_changed.emit(&"settings", &"combat_effects", QualitySettings.LOW)
	_check("Low immediately clears an active effect", not overlay.visible)
	EventBus.commander_hit_by_enemy.emit(true)
	EventBus.commander_sword_hit.emit(7, Vector3.FORWARD, [self])
	_check("Low skips hurt and sword screen effects", not overlay.visible and not overlay.is_processing())
	EventBus.settings_changed.emit(&"settings", &"combat_effects", QualitySettings.HIGH)
	_step(0.3)
	EventBus.commander_hit_by_enemy.emit(false)
	_check("High restores full blur live", overlay.visible and not mat.get_shader_parameter(&"mobile_blur") and mat.get_shader_parameter(&"blur") > 0.0)
	EventBus.settings_changed.emit(&"settings", &"combat_effects", QualitySettings.MEDIUM)
	_check("Medium restores the optimized shader live", mat.get_shader_parameter(&"mobile_blur"))

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("[test] %s %s" % [label, "OK" if ok else "FAIL"])
