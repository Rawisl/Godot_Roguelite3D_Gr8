extends "res://tools/presentation_demo/presentation_demo.gd"
## Automated director for recording clean 30fps gameplay showcase clips
## via Godot Movie Maker (--write-movie). Pass `-- --clip=<name>`:
##   wave | skills | weather | bulwark | centipede | hazard

const MELEE_REACH := 2.2
const PILLAR_REACH := 2.4
const WALL_SLOTS: Array[StringName] = [&"W2", &"W3", &"W1", &"W4"]
const WALL_TOWERS: Array[StringName] = [&"arrow", &"cannon", &"arrow", &"cannon"]
const MOVE_ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]

var clip_name: String = "wave"
var _elapsed: float = 0.0
var _stage: int = 0
var _commander: Node3D
var _wm: WaveManager
var _skill_cooldown_wait: float = 0.0
var _dodge_wait: float = 0.0


func _enter_tree() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--clip="):
			clip_name = arg.trim_prefix("--clip=")
	super._enter_tree()
	SaveManager.mark_guide_page_seen("hazard_intro")


func _ready() -> void:
	super._ready()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_wm = get_node_or_null(^"Gameplay/WaveManager") as WaveManager
	if _wm != null:
		_wm.enable_victory_screen = false
	EventBus.telegraph_started.connect(_on_telegraph_dodge)


func _exit_tree() -> void:
	_clear_move_inputs()
	super._exit_tree()


func _start_run() -> void:
	super._start_run()
	SaveManager.mark_guide_page_seen("hazard_intro")
	_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
	_set_god_mode(true)
	_build_starter_towers()
	_collapse_reward_drawer.call_deferred()
	get_tree().create_timer(0.35).timeout.connect(_collapse_reward_drawer)
	_begin_clip.call_deferred()


func _build_starter_towers() -> void:
	var bs := get_node_or_null(^"Gameplay/BuildService") as BuildService
	if bs == null:
		return
	for i in WALL_SLOTS.size():
		bs.build(WALL_SLOTS[i], WALL_TOWERS[i])


func _collapse_reward_drawer() -> void:
	var hud := get_node_or_null(^"Hud")
	if hud == null:
		return
	for child in hud.find_children("*", "", true, false):
		if child.has_method(&"collapse"):
			child.call(&"collapse")


func _begin_clip() -> void:
	match clip_name:
		"wave":
			_jump_and_start(1, false)
		"skills":
			_grant_demo_kit(true)
			_jump_and_start(4, false)
		"weather":
			_grant_demo_kit(true)
			_jump_and_start(6, false)
			_set_weather(&"sandstorm")
		"bulwark":
			_grant_demo_kit(true)
			_jump_and_start(5, true)
		"centipede":
			_grant_demo_kit(true)
			_jump_and_start(10, true)
		"necromancer":
			_grant_demo_kit(true)
			_start_necromancer_clip()
		"hazard":
			_grant_demo_kit(true)
			_trigger_hazard_trial()


func _start_necromancer_clip() -> void:
	if _wm == null:
		return
	TimeManager.cancel_boss_intro()
	_wm.current_wave = 30
	var run_state := _run_state()
	if run_state != null:
		run_state.waves_cleared = 29
	_wm.start_prep()
	_wm.hidden_glitch_time = 0.2
	_wm.hidden_wave = WaveManager.HiddenWave.FAKE_VICTORY
	_wm._on_hidden_victory_closed()


func _physics_process(delta: float) -> void:
	if _commander == null or not is_instance_valid(_commander):
		_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
		if _commander == null:
			return

	_elapsed += delta
	_skill_cooldown_wait = maxf(0.0, _skill_cooldown_wait - delta)
	_dodge_wait = maxf(0.0, _dodge_wait - delta)

	_run_clip_beats()

	if TimeManager.is_paused or get_tree().paused:
		_clear_move_inputs()
		return

	if _wm != null and _wm.hazard_trial != null and _wm.hazard_trial.is_active():
		_drive_hazard_room()
		return

	_drive_arena_combat()


func _run_clip_beats() -> void:
	if clip_name == "weather" and _stage == 0 and _elapsed >= 6.0:
		_stage = 1
		_set_weather(&"blood_moon")
	elif clip_name == "skills":
		if _stage == 0 and _elapsed >= 3.0:
			_stage = 1
			_try_cast_on_cluster(0) # gravity_well
		elif _stage == 1 and _elapsed >= 4.4:
			_stage = 2
			_try_cast_on_cluster(1) # blade_rain
		elif _stage == 2 and _elapsed >= 6.2:
			_stage = 3
			_try_cast_on_cluster(2) # ground_pound
	elif clip_name == "bulwark" or clip_name == "centipede" or clip_name == "necromancer":
		var boss := _find_boss()
		if boss != null and _wm != null and _wm.wave_state == Enums.WaveState.BOSS_COMBAT and _skill_cooldown_wait <= 0.0:
			var bdist := boss.global_position.distance_to(_commander.global_position)
			if bdist < 8.5 and boss.can_be_targeted():
				_try_cast_on_cluster(_stage % 3)
				_stage += 1


func _find_boss() -> Enemy:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e != null and is_instance_valid(e) and not e.is_dead and e is BossEnemy:
			return e
	return null


func _drive_arena_combat() -> void:
	var target: Enemy = null
	if clip_name == "bulwark" or clip_name == "centipede" or clip_name == "necromancer":
		target = _find_boss()
	if target == null:
		target = _nearest_enemy()
	if target == null:
		# Stand slightly ahead of the fortress gate so the gate towers and incoming wave share the frame.
		var gate_front := Vector3(-5.0, 0.0, 0.5)
		if _commander.global_position.distance_to(gate_front) > 1.8:
			_steer_toward(gate_front)
		else:
			_clear_move_inputs()
		return

	# Let Wave 4 group up near the gate during the first 2.6s of the skills clip before casting.
	if clip_name == "skills" and _elapsed < 2.6:
		_clear_move_inputs()
		return

	var to := target.global_position - _commander.global_position
	to.y = 0.0
	var dist := to.length()
	var reach := MELEE_REACH + (1.2 if target is BossEnemy else 0.0)
	if dist > reach:
		_steer_toward(target.global_position)
	else:
		_clear_move_inputs()
		_commander.call(&"face_toward", to)
		if target.can_be_targeted() and not bool(_commander.get(&"is_attacking")):
			_commander.call(&"_try_attack")

	if clip_name != "wave" and clip_name != "skills" and clip_name != "bulwark" and clip_name != "centipede" and clip_name != "necromancer" and _skill_cooldown_wait <= 0.0 and dist < 8.5:
		_try_cast_on_cluster(randi() % 3)


func _drive_hazard_room() -> void:
	var trial := _wm.hazard_trial
	var seq := trial.get_pillars()
	if seq != null and not seq.done and seq.next_to_break >= 1 and seq.next_to_break <= seq.pillars.size():
		var pillar := seq.pillars[seq.next_to_break - 1]
		if is_instance_valid(pillar):
			var to := pillar.global_position - _commander.global_position
			to.y = 0.0
			if to.length() > PILLAR_REACH:
				_steer_toward(pillar.global_position)
			else:
				_clear_move_inputs()
				_commander.call(&"face_toward", to)
				if not bool(_commander.get(&"is_attacking")):
					_commander.call(&"_try_attack")
			return

	var boss := trial.get_room_boss()
	if boss != null and is_instance_valid(boss) and not boss.is_dead:
		var to_b := boss.global_position - _commander.global_position
		to_b.y = 0.0
		if to_b.length() > MELEE_REACH + 0.5:
			_steer_toward(boss.global_position)
		else:
			_clear_move_inputs()
			_commander.call(&"face_toward", to_b)
			if not bool(_commander.get(&"is_attacking")):
				_commander.call(&"_try_attack")
		if _skill_cooldown_wait <= 0.0 and to_b.length() < 8.0:
			_try_cast_on_cluster(1)
	else:
		_clear_move_inputs()


func _try_cast_on_cluster(slot: int) -> void:
	var target := _nearest_enemy()
	if target == null and _wm != null and _wm.hazard_trial != null and _wm.hazard_trial.is_active():
		target = _wm.hazard_trial.get_room_boss()
	if target == null:
		return
	var to := target.global_position - _commander.global_position
	to.y = 0.0
	_commander.set(&"aim_point", target.global_position)
	_commander.call(&"face_toward", to)
	_commander.call(&"_try_skill", slot)
	_skill_cooldown_wait = 1.6


func _nearest_enemy() -> Enemy:
	var best: Enemy = null
	var best_d := INF
	var prefer_boss := (clip_name == "bulwark" or clip_name == "centipede")
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or not is_instance_valid(e) or e.is_dead or not e.can_be_targeted():
			continue
		if prefer_boss and e is BossEnemy:
			return e
		var d := e.global_position.distance_squared_to(_commander.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _steer_toward(world_pos: Vector3) -> void:
	var cmd_input := _commander.get(&"_cmd_input") as CommanderInput
	if cmd_input != null and not cmd_input._blocked.is_empty():
		cmd_input._blocked.clear()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_clear_move_inputs()
		return
	var to := world_pos - _commander.global_position
	to.y = 0.0
	if to.length_squared() < 0.04:
		_clear_move_inputs()
		return
	var dir := to.normalized()
	var basis := cam.global_transform.basis
	var right := Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	var forward := Vector3(-basis.z.x, 0.0, -basis.z.z).normalized()
	var rx := dir.dot(right)
	var fy := dir.dot(forward)

	_set_action(&"move_right", rx > 0.25)
	_set_action(&"move_left", rx < -0.25)
	_set_action(&"move_up", fy > 0.25)
	_set_action(&"move_down", fy < -0.25)


func _set_action(action: StringName, down: bool) -> void:
	if down:
		if not Input.is_action_pressed(action):
			Input.action_press(action)
	else:
		if Input.is_action_pressed(action):
			Input.action_release(action)


func _clear_move_inputs() -> void:
	for a in MOVE_ACTIONS:
		if Input.is_action_pressed(a):
			Input.action_release(a)


func _on_telegraph_dodge(_kind: StringName, pos: Vector3, radius: float, _duration: float) -> void:
	if _commander == null or not is_instance_valid(_commander) or _dodge_wait > 0.0:
		return
	var flat := _commander.global_position - pos
	flat.y = 0.0
	if flat.length() <= radius + 0.6:
		_dodge_wait = 1.6
		Input.action_press(&"dodge")
		get_tree().create_timer(0.1).timeout.connect(func() -> void: Input.action_release(&"dodge"))
