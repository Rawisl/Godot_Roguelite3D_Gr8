extends Node3D
## Test for the camera during BOSS_INTRO (CAM-21, BOSS-51): it does not pan to the boss and keeps
## its frame, ignores the move keys and mode changes while the intro runs, and runs on from where
## it was when the intro ends, without a glide. Not shipped.
## Run with F6, prints OK/FAIL per case then quits.

const NEAR := 0.05

var _pass := 0
var _fail := 0
var _rig: CameraRig
var _camera: Camera3D
var _commander: Node3D
var _marker: Marker3D


func _ready() -> void:
	_commander = Node3D.new()
	_commander.add_to_group(&"commander")
	add_child(_commander)
	_marker = Marker3D.new()
	_marker.add_to_group(&"boss_spawn_point")
	add_child(_marker)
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
	_commander.global_position = Vector3(-6, 0, 0)
	_marker.global_position = Vector3(12, 0, 1)


## Advances the clocks the way TimeManager does: real time always, game time scaled and
## stopped while paused.
func _step(seconds: float, game_scale := 1.0, tick := 0.016) -> void:
	var left := seconds
	while left > 0.0:
		var dt := minf(tick, left)
		TimeManager.real_time += dt
		TimeManager.game_time += dt * game_scale
		_rig._process(dt)
		_rig._follow(dt)
		left -= tick


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _at(p: Vector3) -> bool:
	return _flat(_rig.position).distance_to(_flat(p)) < NEAR


func _enter_intro() -> void:
	EventBus.state_changed.emit(&"PREP", GameState.wave_state)
	_step(0.6)
	EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)


func _run() -> void:
	var intro := GameConfig.boss_intro_duration

	# No pan: the camera stays on the commander for the whole intro, same frame and size.
	_new_rig()
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_step(0.6)
	var start := _rig.position
	var frame := _rig.get_frame()
	var size := _camera.size
	EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)
	_check("BOSS_INTRO is reported", _rig.is_in_boss_intro())
	_step(intro + 0.5)
	_check("the camera does not move toward the boss", _rig.position.distance_to(start) < 0.001)
	_check("the frame does not change", _rig.get_frame() == frame)
	_check("the size does not change", is_equal_approx(_camera.size, size))

	# Locked input: no panning, mode changes do not move it.
	_new_rig()
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_step(0.6)
	start = _rig.position
	EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)
	_check("panning is off during the intro", not _rig.is_panning_enabled())
	Input.action_press(&"move_left")
	EventBus.commander_mode_changed.emit(&"COMMANDER")
	_step(intro + 0.1)
	Input.action_release(&"move_left")
	_check("move keys and a mode change do not move it", _rig.position.distance_to(start) < 0.001)

	# After the intro: no glide, the Commander-mode frame applies from where it is.
	EventBus.state_changed.emit(&"BOSS_COMBAT", GameState.wave_state)
	_check("BOSS_COMBAT ends the intro", not _rig.is_in_boss_intro())
	_step(0.016)
	_check("no glide after the intro", not _rig.is_gliding() or _rig.position.distance_to(start) < 0.5)
	EventBus.commander_mode_changed.emit(&"FRONTLINE")

	# Frontline after the intro: the follow picks up from where the camera was.
	_new_rig()
	EventBus.state_changed.emit(&"COMBAT", GameState.wave_state)
	_step(0.6)
	EventBus.state_changed.emit(&"BOSS_INTRO", GameState.wave_state)
	_commander.global_position = Vector3(-2, 0, 0)
	_step(intro)
	_check("the follow waits during the intro", not _at(_commander.global_position))
	EventBus.state_changed.emit(&"BOSS_COMBAT", GameState.wave_state)
	_step(1.0)
	_check("then the camera follows the commander again", _at(_commander.global_position))


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[test] OK   %s" % label)
	else:
		_fail += 1
		print("[test] FAIL %s" % label)
