extends Node
## Gameplay pictures for the guide pages of the encyclopedia, taken in the cheat run scene. Run:
##   godot --path . res://tests/guide_shots.tscn -- --out=<folder>
## The steps drive one run (towers, waves, a level up, the build panel, a boss, the Hazard Trial)
## and save the window as <out>/<page>_<n>.png, one per page of a guide entry. Dialogs and the
## pause menu that the cheat run or a lost window focus open are closed before every picture.

const WINDOW_SIZE := Vector2i(1600, 900)
const BULWARK_SCENE := preload("res://entities/enemy/bulwark.tscn")

var _out := ""
## "main" (wave 1: towers, HUD, panels) or "boss" (wave 5: the boss, then the Hazard Trial).
var _part := "main"
var _panel: Node
## True while a picture of the pause menu is taken, so it is not closed.
var _keep_pause := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size = WINDOW_SIZE
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--part="):
			_part = arg.trim_prefix("--part=")
	if _out.is_empty():
		push_error("guide_shots: pass --out=<folder>")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	if _part == "boss":
		_run_boss.call_deferred()
	else:
		_run.call_deferred()


func _process(_delta: float) -> void:
	_clear_overlays()


## Closes the pause menu and any notice dialog (the cheat run cannot save, which opens one).
func _clear_overlays() -> void:
	if not _keep_pause and GameState.get(&"_pause_menu") != null:
		GameState.resume()
	var holder := ScreenManager.get(&"_dialog_holder") as Control
	if holder != null:
		(ScreenManager.get(&"_pending_notices") as Array).clear()
		for dialog in holder.get_children():
			dialog.queue_free()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _shot(name: String) -> void:
	_clear_overlays()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(_out.path_join(name + ".png"))
	print("guide_shots: ", name)


## A picture without closing the overlays first.
func _shot_raw(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("guide_shots: ", name)


func _wm() -> WaveManager:
	return get_tree().get_first_node_in_group(&"wave_manager") as WaveManager


func _commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func _build() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService


## Takes the first card of each set the reward picker holds, so its cards leave the screen.
func _pick_rewards() -> void:
	var service := get_tree().get_first_node_in_group(&"reward_service")
	if service == null:
		return
	for i in 4:
		var offer: Array = service.get_current_offer()
		if offer.is_empty():
			return
		var data := (offer[0] as Dictionary).get("data") as SkillData
		if data == null or not service.pick(data.id):
			return


## The bottom drawer of reward cards: closed for most pictures, open for the level-up one.
func _tray() -> Control:
	for node in get_tree().current_scene.find_children("*", "Control", true, false):
		if node is RewardTray:
			return node
	return null


func _action(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _move_commander(position: Vector3) -> void:
	var commander := _commander()
	if commander != null:
		commander.global_position = position
		commander.reset_physics_interpolation()


## Puts the commander just south of the boss, so the camera that follows it shows both.
func _frame_boss(boss: Node3D, distance := 4.5) -> void:
	if boss != null and is_instance_valid(boss):
		_move_commander(boss.global_position + Vector3(0, 0, distance))
	await _wait(0.4)


## A camera of our own at the angle of the game camera, looking at focus; zoom scales its view
## (above 1 shows more). Returns it so the caller can free it to give the view back.
func _look_at(focus: Vector3, zoom := 1.0) -> Camera3D:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as Node3D
	var source := get_viewport().get_camera_3d()
	var camera := Camera3D.new()
	get_tree().current_scene.add_child(camera)
	camera.projection = source.projection
	camera.size = source.size * zoom
	camera.fov = source.fov
	camera.near = source.near
	camera.far = source.far * 2.0
	var offset := source.global_position - rig.global_position
	camera.global_transform = Transform3D(source.global_basis, focus + offset * (zoom if source.projection == Camera3D.PROJECTION_PERSPECTIVE else 1.0))
	camera.make_current()
	return camera


func _release(camera: Camera3D) -> void:
	if camera != null and is_instance_valid(camera):
		camera.clear_current(true)
		camera.queue_free()


func _run() -> void:
	_panel = get_tree().current_scene.get_node_or_null(^"CheatPanel")
	await _wait(1.5)
	_panel.set_invincible(true)
	_pick_rewards()
	var tray := _tray()
	if tray != null:
		tray.collapse()
	var build := _build()
	build.set(&"_window_open", true)
	build.set(&"_placements_left", 4)
	build.build(&"W1", &"arrow")
	build.build(&"W2", &"cannon")
	await _wait(1.0)
	await _shot("wave_2")
	# The third-person view, while the field is still empty.
	var rig := get_tree().get_first_node_in_group(&"camera_rig")
	rig.toggle_view()
	await _wait(1.5)
	await _shot("keys_2")
	rig.toggle_view()
	await _wait(1.0)
	# The Build panel of an empty wall slot.
	var selection := get_tree().current_scene.find_child("SelectionController", true, false)
	var slot := build.find_slot(&"W3")
	if selection != null and slot != null:
		selection.call(&"_select_slot", slot)
	await _wait(0.8)
	await _shot("build_1")
	selection.call(&"clear_selection")
	_wm().start_combat()
	await _wait(12.0)
	var cam := _look_at(Vector3(-4, 0, 0), 2.2)
	await _wait(0.5)
	await _shot("goal_1")
	_release(cam)
	await _shot("wave_1")
	# Each tower with the wave's units pulled in front of it, shooting.
	for tower: Array in [[&"W1", "damage_1"], [&"W2", "damage_2"]]:
		var at := build.get_slot_position(tower[0])
		_gather_enemies(Vector3(at.x + 9.0, 0.0, at.z))
		cam = _look_at(Vector3(at.x + 5.0, 0.0, at.z), 0.9)
		for i in 6:
			await _wait(0.35)
			await _shot("%s_%d" % [tower[1], i])
		if tower[1] == "damage_2":
			_action(&"show_ranges", true)
			await _wait(0.5)
			await _shot("keys_4")
			_action(&"show_ranges", false)
		_release(cam)
	# The sword: the commander among the units, swinging.
	var commander := _commander()
	_gather_enemies(commander.global_position + Vector3(1.5, 0, 0))
	_action(&"attack", true)
	for i in 4:
		await _wait(0.3)
		await _shot("damage_3_%d" % i)
	_action(&"attack", false)
	# A level up: three cards rise from the bottom of the screen.
	_panel.add_level()
	if tray != null:
		tray.call(&"_toggle", true)
	await _wait(1.5)
	await _shot("wave_3")
	if tray != null:
		tray.collapse()
	await _wait(1.0)
	await _shot("keys_1")
	# The Character panel (V), then the pause menu (Esc).
	_action(&"character_status", true)
	_action(&"character_status", false)
	await _wait(0.8)
	await _shot("keys_3")
	_action(&"character_status", true)
	_action(&"character_status", false)
	_keep_pause = true
	GameState.open_pause()
	await _wait(0.6)
	await _shot_raw("keys_5")
	_keep_pause = false
	GameState.resume()
	# Skeletal Centipede, armoured (immune to Trap).
	var centipede := _panel.summon(load("res://entities/enemy/skeletal_centipede.tscn")) as Node3D
	await _wait(5.0)
	await _frame_boss(centipede, 7.0)
	await _shot("damage_5")
	get_tree().quit()


## Moves every unit of the wave to a loose cluster around point.
func _gather_enemies(point: Vector3) -> void:
	var i := 0
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.is_dead or enemy is BossEnemy:
			continue
		var offset := Vector3(fmod(i * 1.7, 4.0) - 2.0, 0.0, fmod(i * 2.3, 5.0) - 2.5)
		enemy.global_position = point + offset
		enemy.reset_physics_interpolation()
		enemy.spawn_grace = false
		enemy.is_in_spawn_zone = false
		i += 1


## Wave 5: its boss comes once half of the wave is out. Armoured, stunned as the armour breaks,
## exposed, enraged; then the boss and the commander fall into the Hazard Trial room.
func _run_boss() -> void:
	_panel = get_tree().current_scene.get_node_or_null(^"CheatPanel")
	await _wait(1.5)
	_panel.set_invincible(true)
	_pick_rewards()
	var tray := _tray()
	if tray != null:
		tray.collapse()
	var wm := _wm()
	_panel.jump_to_wave(5)
	await _wait(0.5)
	wm.start_combat()
	# The wave's cards flip onto the HUD deck.
	for i in 10:
		await _wait(0.4)
		await _shot("wave_4_%d" % i)
	var boss: BossEnemy = null
	for i in 240:
		await _wait(0.5)
		boss = wm.get(&"_boss_instance") as BossEnemy
		if boss != null and wm.wave_state == Enums.WaveState.BOSS_COMBAT:
			break
	print("guide_shots: boss ", boss, " state ", wm.wave_state)
	if boss == null:
		get_tree().quit(1)
		return
	await _wait(3.0)
	await _frame_boss(boss)
	await _shot("boss_1")
	await _shot("damage_4")
	boss.take_damage(DamageInfo.new(boss.current_armor_hp + 1, Enums.DamageType.BLAST, null, 0.0, Vector3.FORWARD))
	await _wait(0.8)
	await _frame_boss(boss)
	await _shot("boss_2")
	await _wait(6.0)
	await _frame_boss(boss)
	await _shot("boss_3")
	boss.enter_enrage()
	await _wait(1.5)
	await _frame_boss(boss)
	await _shot("boss_4")
	print("guide_shots: hazard refusal=", wm.hazard_trial.forced_entry_refusal())
	wm.hazard_trial.force_entry()
	for i in 3:
		await _wait(1.5)
		await _shot("hazard_%d" % i)
	# Off the edge of the room: the fall is the one source of True damage.
	var commander := _commander()
	_move_commander(commander.global_position + Vector3(14, 0, 4))
	for i in 5:
		await _wait(0.25)
		await _shot("damage_6_%d" % i)
	get_tree().quit()
