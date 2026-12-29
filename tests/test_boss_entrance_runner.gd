extends Node
## A boss's entrance in a run: it is staged and gives everything back, holds
## for the pause menu, cuts for reduced_motion, from far away and from the
## Hazard room, is left out for a boss that has none, where the fight goes on at once, and is lighter on
## a phone.

const CaveGame := preload("res://levels/cave/cave_game.gd")
const Entrance := preload("res://entities/enemy/cutscene/boss_entrance.gd")

var passes := 0
var fails := 0
var _stage: Entrance
var _waves: WaveManager
var _bar: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("\n=== BOSS ENTRANCE ===")
	await EventBus.run_started
	await get_tree().process_frame
	_stage = get_tree().get_first_node_in_group(&"boss_entrance_stage") as Entrance
	_waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	_bar = get_parent().find_child("BossBar", true, false) as Control
	_check(is_equal_approx(GameConfig.boss_intro_duration, Entrance.TOTAL), "the intro lasts as long as the entrance")
	_test_warmup_samples()
	for id: StringName in Entrance.COMES:
		await _test_staged(id)
	await _test_third_person()
	await _test_pause()
	await _test_phone()
	await _test_reduced_motion()
	await _test_far()
	await _test_hazard_room()
	await _test_unknown_boss()
	print("\nSUMMARY: %d PASSED / %d FAILED" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _check(cond: bool, text: String) -> void:
	passes += int(cond)
	fails += int(not cond)
	print("  [%s] %s" % ["PASS" if cond else "FAIL", text])


## Starts the intro the way WaveManager does, and puts the boss on the map in the same frame.
func _bring(id: StringName, renamed := &"", at := Vector3(0.0, 0.0, 6.0)) -> BossEnemy:
	var scene: PackedScene = _waves.hidden_boss_scene if id == &"necromancer" else _waves.boss_scenes.get(id)
	if scene == null:
		scene = CaveGame.BOSSES[id]
	var boss := scene.instantiate() as BossEnemy
	if renamed != &"":
		boss.data = boss.data.duplicate()
		boss.data.id = renamed
	boss.position = at
	_waves.apply_wave_scale_to(boss, 5, 1.0, 1.0)
	TimeManager.begin_boss_intro()
	EventBus.state_changed.emit(&"BOSS_INTRO", &"COMBAT")
	EventBus.boss_intro_started.emit(id, 5)
	_waves.enemy_container.add_child(boss)
	EventBus.enemy_spawned.emit(boss)
	return boss


func _finish(boss: Node) -> void:
	for i in 600:
		if not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO) and not _stage.playing:
			break
		await get_tree().process_frame
	EventBus.state_changed.emit(&"PREP", &"BOSS_INTRO")
	if is_instance_valid(boss):
		boss.queue_free()
	await get_tree().process_frame


func _test_warmup_samples() -> void:
	var samples := _stage.get_warmup_nodes()
	_check(samples.size() == 1 and samples[0].get_child_count() > 0, "the level's materials are handed to the shader warm-up")
	for sample in samples:
		sample.free()


func _test_staged(id: StringName) -> void:
	var camera := get_viewport().get_camera_3d()
	var hud := _bar.get_canvas_layer_node()
	var boss := _bring(id)
	var model := boss.get_node(^"Model") as Node3D
	await get_tree().process_frame
	_check(_stage.playing and get_viewport().get_camera_3d() != camera and not hud.visible,
			"%s: staged, with the HUD away" % id)
	var rest: Transform3D = _stage._rest
	var mode: int = _stage._model_mode
	var was: StringName = _stage._was_clip
	await _finish(null)
	_check(not _stage.playing and not TimeManager.is_paused and get_viewport().get_camera_3d() == camera and hud.visible,
			"%s: the fight, the view and the HUD come back" % id)
	_check(model.transform.is_equal_approx(rest) and model.visible and model.process_mode == mode,
			"%s: it stands where it belongs" % id)
	# The golem's model is not in the repository; a block without clips stands in for it.
	if boss.anim_player != null:
		_check(was == &"" or (boss.anim_player.is_playing() and not String(boss.anim_player.current_animation).ends_with("/Break")),
				"%s: it goes on moving after" % id)
	await _finish(boss)


## From the third-person view it cuts: the lens is either where the player's was or by the boss, never on
## the way between, whatever way the player looks.
func _test_third_person() -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	# Not by toggle_view, which a drawer open at the start of the run would refuse.
	rig._third_person_chosen = true
	rig._sync_corridor_chase()
	_check(rig.is_third_person(), "the third-person view is on")
	for turned: float in [0.0, 180.0]:
		rig._orbit.yaw = deg_to_rad(-90.0 + turned)
		rig._orbit.pitch_deg = 20.0 if turned > 0.0 else -45.0
		rig._orbit.snap(rig.global_position)
		var boss := _bring(&"bulwark")
		var start := _stage._previous.global_position
		var between := 0
		var sideways := 0
		var cut_dark := true
		var was_close := false
		while _stage.playing:
			var lens := _stage._camera
			var close := not lens.global_position.is_equal_approx(start)
			var off := lens.global_position - boss.global_position
			between += int(close and Vector2(off.x, off.z).length() > 25.0)
			var side := angle_difference(atan2(off.x, off.z), atan2(-13.22, 19.6))
			sideways += int(close and absf(side) > deg_to_rad(75.0))
			if close != was_close:
				cut_dark = cut_dark and _stage._dip.color.a > 0.6
				was_close = close
			await get_tree().process_frame
		_check(between == 0 and sideways == 0,
				"third person, turned %d: no glide, and the boss from the front (%d, %d)" % [turned, between, sideways])
		_check(cut_dark, "third person, turned %d: the cuts are in the dark" % turned)
		_check(get_viewport().get_camera_3d() == _stage._previous and rig.is_third_person(), "and the player's view comes back")
		await _finish(boss)
	rig._third_person_chosen = false
	rig._sync_corridor_chase()


func _test_pause() -> void:
	var boss := _bring(&"bulwark")
	await get_tree().create_timer(0.3).timeout
	TimeManager.request_pause(TimeManager.REASON_USER)
	await get_tree().process_frame
	await get_tree().process_frame
	var at: float = _stage._time
	await get_tree().create_timer(0.3).timeout
	_check(_stage.playing and is_equal_approx(_stage._time, at) and not _stage._bars.visible, "the pause menu holds it")
	TimeManager.release_pause(TimeManager.REASON_USER)
	await get_tree().create_timer(0.2).timeout
	_check(_stage._time > at and _stage._bars.visible, "and it goes on after")
	await _finish(boss)


func _test_phone() -> void:
	var was := PhoneInput.enabled
	PhoneInput.enabled = true
	var boss := _bring(&"skeletal_centipede")
	await get_tree().process_frame
	var fx := _stage._fx
	_check(fx.get(&"lean") == true and not (fx.get(&"_light") as Light3D).visible, "a phone gets the lighter effect")
	PhoneInput.enabled = was
	await _finish(boss)


func _test_reduced_motion() -> void:
	var was: Variant = GameState.get_setting(&"reduced_motion", false)
	GameState._settings[&"reduced_motion"] = true
	var boss := _bring(&"bulwark")
	await get_tree().process_frame
	_check(_stage.playing and _stage._cuts, "reduced_motion: still staged, with cuts")
	await _finish(boss)
	GameState._settings[&"reduced_motion"] = was


## The commander at the other end of the map from where the boss comes.
func _test_far() -> void:
	var boss := _bring(&"skeletal_centipede", &"", Vector3(150.0, 0.0, 6.0))
	await get_tree().process_frame
	_check(_stage.playing and _stage._cuts, "from far away: staged all the same, with cuts")
	await _finish(boss)


func _test_hazard_room() -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	rig._hazard = true
	var boss := _bring(&"bulwark")
	await get_tree().process_frame
	_check(_stage.playing and _stage._cuts, "with the commander in the Hazard room: staged all the same, with cuts")
	rig._hazard = false
	await _finish(boss)


func _test_unknown_boss() -> void:
	var boss := _bring(&"bulwark", &"someone_else")
	await _check_not_staged("a boss without an entrance")
	await _finish(boss)


## The battle does not stand still with nothing to see.
func _check_not_staged(what: String) -> void:
	for i in 3:
		await get_tree().process_frame
	_check(not _stage.playing and not TimeManager.is_paused, "%s: not staged, and the fight goes on at once" % what)
