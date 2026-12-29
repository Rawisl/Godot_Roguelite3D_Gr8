extends Node
## Shows BossEntrance over a real fight: open boss_entrance_test.tscn and press F6. Nothing is saved.
##   F1 or 1 Pha Thanh, 2 Bach Cot, 3 Thiet Bich, 4 Doc Vi, 5 Do Te, 6 Da Dao, 7 Necromancer
##   On the dark point 1 to 4 pick the lane it comes by, 5 puts it half way in, 6 back at the mouth.
##   Enter plays the last one again, F8 quarter speed, K breaks its armour, PageUp the cheat panel.
## The wave opened at the start brings its real boss.
## dark_entrance_test.tscn: the dark point's seven, in the order of DarkPointGame.BOSSES, 1 to 7 for --shots;
## --still leaves the wave at the start out, --first <number> has it bring that boss: how long its frames are is printed.
## inferno_entrance_test.tscn: the Inferno's six, in the order of InfernoGame.BOSSES, 1 to 6; K breaks its armour.
## The dragon turns once it has landed, as in a run; K again, with it in the air, shoots it down.
## Pictures: godot --path . tools/boss_entrance_test/boss_entrance_test.tscn -- --shots <folder> <wave>... [--warm] [--phone]
## --chase <pitch> <yaw> plays them from the third-person view, looking that way in degrees (yaw 0: toward the boss).
## --break also films its armour break, as break_<wave>.png.
## --warm draws the web's shader warm-up first, --phone shows what a phone gets.

const Entrance := preload("res://entities/enemy/cutscene/boss_entrance.gd")
const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")
const InfernoGame := preload("res://levels/inferno/inferno_game.gd")
## Frames the dragon is given to come down, or to be up in the air.
const DRAGON_WAIT := 1200
const CAVE_WAVES: Array[int] = [5, 10, 15, 20, 25, 30, 31]
## A run draws its bosses; here each has a wave of its own.
const CAMPAIGN: Dictionary[int, StringName] = {3: &"gatebreaker", 6: &"white_bone", 9: &"iron_wall", 12: &"stinger",
		15: &"butcher", 18: &"night_blade"}
const KEYS_HINT := "1 Phá Thành   2 Bạch Cốt   3 Thiết Bích   4 Độc Vĩ   5 Đồ Tể   6 Dạ Đao   7 Necromancer\nK: vỡ giáp   Enter: xem lại   F8: chậm 1/4"
const INFERNO_HINT := "1 Vạc Lửa   2 Hỏa Sơn   3 Thiết Quyền   4 Xích Kiếm   5 Tàn Kỳ   6 Viêm Long\nK: đổi phase (Viêm Long đáp xuống rồi mới đổi, bấm K lần nữa để bắn rơi)   Enter: xem lại   F8: chậm 1/4"
## Not a wave of his own: the hidden boss after the last one.
const NECROMANCER := 31
## In cave_entrance_test.tscn: the cave's waves and bosses.
@export var cave := false
## In dark_entrance_test.tscn: the dark point's bosses, by number.
@export var dark := false
## In inferno_entrance_test.tscn: the Inferno's bosses, by number.
@export var inferno := false
const CHASE_TIMES: Array[float] = [0.02, 0.06, 0.14, 0.2, 0.3, 0.6, 0.78, 1.35, 2.0, 2.17, 2.26, 2.34]
const TIMES: Array[float] = [0.15, 0.4, 0.6, 0.72, 0.78, 0.95, 1.15, 1.35, 1.5, 1.75, 1.95, 2.25]

@export var wave := 5

var stage: Entrance
var _slow := false
var _last := 5
var _guest: BossEnemy
var _lane := 1
var _way_in := 0.0
## The dragon has been told to turn, and it is waited for.
var _dragon_due := false
var _waves: WaveManager


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mute_save_notice(true)
	await EventBus.run_started
	await get_tree().process_frame
	_waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	stage = get_tree().get_first_node_in_group(&"boss_entrance_stage") as Entrance
	if inferno:
		_last = 1
		_waves.fixed_bosses.assign({wave: InfernoGame.BOSSES.keys()[0]})
		if not "--shots" in OS.get_cmdline_user_args():
			_show_keys(INFERNO_HINT)
	elif not dark and not cave:
		_waves.fixed_bosses.assign(CAMPAIGN)
		wave = CAMPAIGN.keys()[0]
		_last = wave
		if not "--shots" in OS.get_cmdline_user_args():
			_show_keys(KEYS_HINT)
	if "--phone" in OS.get_cmdline_user_args():
		PhoneInput.enabled = true
	if "--old" in OS.get_cmdline_user_args():
		stage.queue_free()
		await get_tree().process_frame
	if "--warm" in OS.get_cmdline_user_args():
		await _warm_up()
	var args := OS.get_cmdline_user_args()
	var still := "--still" in args
	if args.size() >= 3 and args[0] == "--shots" and not still:
		_time_real_boss()
	if dark and "--first" in args:
		_find_seed(DarkPointGame.BOSSES.keys()[args[args.find("--first") + 1].to_int() - 1])
	if not still:
		get_parent().get_node(^"CheatPanel").call(&"fight_wave", wave)
	var drawer := get_parent().find_child("RewardPick", true, false)
	if drawer != null and drawer.has_method(&"collapse"):
		drawer.call(&"collapse")
	if "--old" in args:
		await TimeManager.boss_intro_finished
		await get_tree().create_timer(0.6).timeout
		get_tree().quit()
		return
	if args.size() >= 3 and args[0] == "--shots":
		if not still:
			await stage.finished
		await get_tree().create_timer(0.6).timeout
		for text in args.slice(2):
			if text.begins_with("--"):
				break
			if text.is_valid_int():
				await _shots(args[1], int(text))
				if "--break" in args:
					await _break_shots(args[1], int(text))
					if _is_dragon():
						await _break_shots(args[1], int(text), "_2")
		get_tree().quit()


func _show_keys(hint: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var label := Label.new()
	label.text = hint
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", 22)
	label.add_theme_constant_override(&"outline_size", 8)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	layer.add_child(label)
	add_child(layer)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 150.0


## The wave whose boss a key brings, by its place in the list.
func _wave_of(place: int) -> int:
	if dark or inferno:
		return place + 1
	if cave:
		return CAVE_WAVES[place]
	return CAMPAIGN.keys()[place] if place < CAMPAIGN.size() else NECROMANCER


## Pictures are taken with nobody at the window: the pause menu it opens then is shut again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and "--shots" in OS.get_cmdline_user_args():
		GameState.resume()


func _exit_tree() -> void:
	_mute_save_notice(false)


## A run in which the wave opened at the start sends that boss.
func _find_seed(boss_id: StringName) -> void:
	for tried in 400:
		_waves.run_seed = tried
		if _waves.get_boss_id(wave) == boss_id:
			return


## Brings the boss of a wave on again, at the place bosses come to.
func bring(for_wave: int) -> void:
	if stage.playing or TimeManager.is_paused:
		return
	if inferno and for_wave > InfernoGame.BOSSES.size():
		return
	_last = for_wave
	if is_instance_valid(_guest):
		_guest.queue_free()
	var listed: Array = DarkPointGame.BOSSES.values() if dark else InfernoGame.BOSSES.values()
	var scene: PackedScene = listed[for_wave - 1] if dark or inferno else _waves.hidden_boss_scene if for_wave == NECROMANCER and not cave else _waves.get_boss_scene(for_wave)
	_guest = scene.instantiate() as BossEnemy
	var spot := get_tree().get_first_node_in_group(&"boss_spawn_point") as Node3D
	if dark:
		spot.global_position = _place_on_lane()
	_guest.position = Vector3(spot.global_position.x, 0.0, spot.global_position.z) if spot != null else _waves.spawn_point
	_look_from_behind()
	_waves.apply_wave_scale_to(_guest, wave if dark or inferno else for_wave, 1.0, 1.0)
	stage.speed = 0.25 if _slow else 1.0
	GameConfig.boss_intro_duration = Entrance.TOTAL / stage.speed
	TimeManager.begin_boss_intro()
	_waves.enemy_container.add_child(_guest)
	stage.play(_guest)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _waves == null:
		return
	if key.keycode >= KEY_F1 and key.keycode <= KEY_F7:
		bring(_wave_of(key.keycode - KEY_F1))
	elif not dark and key.keycode >= KEY_1 and key.keycode <= KEY_7:
		bring(_wave_of(key.keycode - KEY_1))
	elif dark and key.keycode >= KEY_1 and key.keycode <= KEY_6:
		if key.keycode <= KEY_4:
			_lane = key.keycode - KEY_1 + 1
		else:
			_way_in = 0.5 if key.keycode == KEY_5 else 0.0
		bring(_last)
	elif key.keycode == KEY_F8:
		_slow = not _slow
		bring(_last)
	elif key.keycode == KEY_K:
		if is_instance_valid(_guest) and not stage.playing and not TimeManager.is_paused:
			_break_armour()
	elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		bring(_last)
	else:
		return
	get_viewport().set_input_as_handled()


## Where the boss is brought: at the mouth of the lane that --lane <number> <share of the way in> says, 1 and 0 without it.
## In the window the number keys pick the lane, 5 half way in and 6 at its mouth again.
func _place_on_lane() -> Vector3:
	var args := OS.get_cmdline_user_args()
	var asked := args.find("--lane")
	if asked >= 0:
		_lane = args[asked + 1].to_int()
		_way_in = args[asked + 2].to_float()
	var path := get_tree().get_nodes_in_group(&"lane_curve")[_lane - 1] as Path3D
	return path.to_global(path.curve.sample_baked(path.curve.get_baked_length() * _way_in)) * Vector3(1.0, 0.0, 1.0)


## Turns the third-person view on, the way --chase says.
func _look_from_behind() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--chase")
	if at < 0:
		return
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if not rig.is_third_person():
		rig.toggle_view()
	rig._orbit.yaw = deg_to_rad(-90.0 + args[at + 2].to_float())
	rig._orbit.pitch_deg = args[at + 1].to_float()
	rig._orbit.snap(rig.global_position)


## What the first run on the web draws under its opening fade.
func _warm_up() -> void:
	var list := (load("res://art/warmup/web_shader_warmup.tres") as ShaderWarmupList).card_list()
	var warmup := ShaderWarmup.new()
	warmup.list = list
	warmup.live_root = get_parent()
	var began := int(TimeManager.real_time * 1000.0)
	add_child(warmup)
	await warmup.finished
	var samples := stage.get_warmup_nodes()
	printerr("ENTRANCE warm-up took %d ms, %d level samples" % [int(TimeManager.real_time * 1000.0) - began, samples[0].get_child_count()])
	samples[0].free()


func _time_real_boss() -> void:
	await EventBus.boss_intro_started
	var began := int(TimeManager.real_time * 1000.0)
	await get_tree().process_frame
	printerr("ENTRANCE real boss staged=%s" % (is_instance_valid(stage) and stage.playing))
	# Every frame of the first showing: a shader compiled then shows as a long one.
	var slow := PackedStringArray()
	var frames := 0
	var last := int(TimeManager.real_time * 1000000.0)
	while TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO):
		await get_tree().process_frame
		var now := int(TimeManager.real_time * 1000000.0)
		if now - last > 25000:
			slow.append("%.2fs:%dms%s" % [(int(TimeManager.real_time * 1000.0) - began) / 1000.0, (now - last) / 1000,
					"(warmup)" if TimeManager.has_pause_reason(TimeManager.REASON_WARMUP) else ""])
		last = now
		frames += 1
	printerr("ENTRANCE real boss held the game %d ms, %d frames, slow: %s" % [int(TimeManager.real_time * 1000.0) - began, frames, ", ".join(slow)])


## One sheet of a wave's boss at TIMES. The stage runs slowly by itself and is caught on the way.
func _shots(folder: String, for_wave: int) -> void:
	bring(for_wave)
	GameConfig.boss_intro_duration = Entrance.TOTAL
	var rest: Transform3D = stage._rest
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	var worst := 0.0
	var last := int(TimeManager.real_time * 1000000.0)
	var times := CHASE_TIMES if "--chase" in OS.get_cmdline_user_args() else TIMES
	var lowest := INF
	for i in times.size():
		while stage.playing and stage._time < times[i]:
			await get_tree().process_frame
			if stage.playing:
				lowest = minf(lowest, stage._camera.global_position.y)
			worst = maxf(worst, (int(TimeManager.real_time * 1000000.0) - last) / 1000.0)
			last = int(TimeManager.real_time * 1000000.0)
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(640, 360)
		sheet.blit_rect(shot, Rect2i(0, 0, 640, 360), Vector2i(i % 3 * 640, i / 3 * 360))
		last = int(TimeManager.real_time * 1000000.0)
	if stage.playing:
		await stage.finished
	await get_tree().process_frame
	printerr("ENTRANCE wave %d way=%s clip=%s worst=%.1fms paused_after=%s model_back=%s" % [for_wave, stage._way, stage._clip,
			worst, TimeManager.is_paused, _guest.get_node(^"Model").transform.origin.distance_to(rest.origin) < 0.6])
	printerr("ENTRANCE lens never lower than %.2f m, it began at %s and the boss stands at %s" % [lowest, stage._previous.global_position, _guest.global_position])
	sheet.save_png(folder.path_join("enter_%d%s.png" % [for_wave, "_lane%d" % _lane if dark and _lane > 1 else ""]))
	await get_tree().create_timer(0.4).timeout


## The armour of the boss brought last gives way, whatever it has left; again and again.
func _break_armour() -> void:
	if _is_dragon():
		await _turn_dragon(_guest)
		return
	var boss := _guest as StagedBoss
	boss.armorless = false
	boss.phase_broken = false
	boss.current_phase = Enums.BossPhase.ARMORED
	boss.current_armor_hp = 0
	if boss is DemonBoss:
		(boss as DemonBoss).stage = 1
	boss._start_armor_break_transition()


func _is_dragon() -> bool:
	return is_instance_valid(_guest) and _guest.data.id == &"viem_long"


## The dragon's next change of shape, brought on by what brings it on in a run: a blow once it stands on the ground, and the
## last stone while it hangs in the air. Nothing hurts it before, so neither can come at another time.
func _turn_dragon(dragon: Node) -> void:
	if _dragon_due or dragon.mind.phase == 3:
		return
	_dragon_due = true
	var source: Node = get_tree().get_first_node_in_group(&"commander" if dragon.mind.phase == 1 else &"siege_catapult")
	for i in DRAGON_WAIT:
		if not is_instance_valid(dragon) or not dragon.untouchable:
			break
		await get_tree().physics_frame
	_dragon_due = false
	if not is_instance_valid(dragon):
		return
	if dragon.mind.phase == 2:
		dragon.mind.stones = dragon.mind.STONES - 1
	dragon.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL, source))
	printerr("ENTRANCE dragon turns from phase %d at %s" % [dragon.mind.phase, dragon.global_position])


## A sheet of the armour break of the boss brought last.
func _break_shots(folder: String, for_wave: int, suffix := "") -> void:
	_look_from_behind()
	await _break_armour()
	await get_tree().process_frame
	var film := get_tree().get_first_node_in_group(StagedBoss.BREAK_STAGE)
	printerr("ENTRANCE break of wave %d: filmed=%s, it stands at %s" % [for_wave, film.playing, _guest.global_position])
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	var lowest := INF
	for i in 12:
		var at: float = [0.03, 0.08, 0.13, 0.2, 0.4, 1.0, 1.8, 2.4, 2.9, 3.2, 3.5, 3.8][i]
		if _is_dragon():
			# Its scenes are as long as this many of them.
			at = 0.3 + 0.35 * i
		while film.playing and film._time < at:
			await get_tree().process_frame
			if film.playing:
				lowest = minf(lowest, film._camera.global_position.y)
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(640, 360)
		sheet.blit_rect(shot, Rect2i(0, 0, 640, 360), Vector2i(i % 3 * 640, i / 3 * 360))
	printerr("ENTRANCE break of wave %d: lens never lower than %.2f m" % [for_wave, lowest])
	sheet.save_png(folder.path_join("break_%d%s.png" % [for_wave, "_lane%d" % _lane if dark and _lane > 1 else suffix]))
	if film.playing:
		await film.finished


func _mute_save_notice(mute: bool) -> void:
	var notice := Callable(ScreenManager, &"_on_save_failed")
	if mute and EventBus.save_failed.is_connected(notice):
		EventBus.save_failed.disconnect(notice)
	elif not mute and not EventBus.save_failed.is_connected(notice):
		EventBus.save_failed.connect(notice)
