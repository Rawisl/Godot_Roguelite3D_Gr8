extends Node
## Shows DarkFall, the loss of the dark point, over a real fight: open dark_fall_test.tscn and press F6. Nothing is saved.
##   Enter, or the button that comes at the end, plays it again, F8 at quarter speed or full, 1 the commander inside the barrier, 2 out on the first lane,
##   3 the third-person view or the usual one.
## Each showing loads the map again: the film leaves nothing to go on fighting with.
## Pictures: godot --path . tools/dark_fall_test/dark_fall_test.tscn -- --shots <folder> [--outside] [--chase] [--light]
## --check skips it, loads the map again and plays it to the end, then says whether it ended as it should.
## --warm draws the shader warm-up of the map first, as opening it in the game does.
## --light takes no pictures and prints how long the frames were. --phone shows what a phone gets.

const TIMES: Array[float] = [0.05, 0.9, 1.5, 2.1, 2.5, 2.75, 3.3, 3.55, 3.87, 4.4, 5.0, 5.7, 6.05, 6.16, 6.4, 7.3]

static var _slow := false
static var _outside := false
static var _behind := false
static var _checked := 0

var _film: DarkFall
var _over := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mute_save_notice(true)
	var args := OS.get_cmdline_user_args()
	_outside = _outside or "--outside" in args
	_behind = _behind or "--chase" in args
	if "--phone" in args:
		PhoneInput.enabled = true
	await EventBus.run_started
	await get_tree().process_frame
	get_parent().get_node(^"CheatPanel").call(&"fight_wave", 8)
	var drawer := get_parent().find_child("RewardPick", true, false)
	if drawer != null and drawer.has_method(&"collapse"):
		drawer.call(&"collapse")
	_place_commander()
	# Enough for the wave to be on the field.
	await get_tree().create_timer(3.0).timeout
	if "--warm" in args:
		var warmup := ShaderWarmup.new()
		warmup.list = ShaderWarmupList.new()
		warmup.list.scenes = ["res://levels/dark_point/dark_fall/dark_fall_warmup.tscn"]
		add_child(warmup)
		await warmup.finished
	_play()


func _place_commander() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var home := get_tree().get_first_node_in_group(&"fortress") as Node3D
	var out := (get_tree().get_first_node_in_group(&"boss_spawn_point") as Node3D).global_position - home.global_position
	out = Vector3(out.x, 0.0, out.z).normalized()
	commander.global_position = home.global_position + out * (10.5 if _outside else 4.0) + Vector3.UP * commander.global_position.y
	if _behind:
		var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
		if not rig.is_third_person():
			rig.toggle_view()


func _play() -> void:
	var args := OS.get_cmdline_user_args()
	TimeManager.request_pause(TimeManager.REASON_DEFEAT_OUTRO)
	GameState.resume()
	_film = DarkFall.new()
	_film.speed = 0.25 if _slow else 1.0
	get_parent().add_child(_film)
	if "--shots" in args:
		_shots(args[args.find("--shots") + 1], "--light" in args)
	_film.play(get_tree().get_first_node_in_group(&"fortress") as Node3D)
	if "--check" in args and _checked == 0:
		await get_tree().create_timer(2.3).timeout
		_film.skip()
	while _film._playing:
		await get_tree().process_frame
	_over = true
	_add_replay_button()
	if "--check" in args:
		_checked += 1
		printerr("DARKFALL showing %d ended at %.2f s, black %.2f, things left to happen %d" % [_checked, _film.time, _film._dim.color.a, _film._events.size()])
		if _checked == 1:
			# By the button, as with the mouse.
			(find_children("*", "Button", true, false)[0] as Button).pressed.emit()
		else:
			get_tree().quit()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _film == null:
		return
	match key.keycode:
		KEY_F8: _slow = not _slow
		KEY_1: _outside = false
		KEY_2: _outside = true
		KEY_3: _behind = not _behind
		KEY_ENTER, KEY_KP_ENTER:
			# While it plays, Enter is the film's own key to skip.
			if not _over:
				return
		_: return
	get_viewport().set_input_as_handled()
	_replay()


func _replay() -> void:
	TimeManager.release_pause(TimeManager.REASON_DEFEAT_OUTRO)
	get_tree().reload_current_scene.call_deferred()


## Over the black the film ends in.
func _add_replay_button() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 70
	add_child(layer)
	var button := Button.new()
	button.text = "Xem lại"
	button.custom_minimum_size = Vector2(280.0, 80.0)
	button.add_theme_font_size_override(&"font_size", 30)
	layer.add_child(button)
	button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	button.grow_vertical = Control.GROW_DIRECTION_BOTH
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	button.pressed.connect(_replay)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Pictures are taken with nobody at the window: the pause menu it opens then is shut again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and "--shots" in OS.get_cmdline_user_args():
		GameState.resume.call_deferred()


func _exit_tree() -> void:
	_mute_save_notice(false)


func _shots(folder: String, only_times: bool) -> void:
	await get_tree().process_frame
	if only_times:
		var frames: Array[float] = []
		var slow := PackedStringArray()
		var last := int(TimeManager.real_time * 1000000.0)
		while _film._playing:
			await get_tree().process_frame
			var now := int(TimeManager.real_time * 1000000.0)
			frames.append((now - last) / 1000.0)
			if frames[-1] > 25.0:
				slow.append("%.2fs:%.0fms" % [_film.time, frames[-1]])
			last = now
		frames.sort()
		printerr("DARKFALL %d frames, middle %.1f ms, worst %.1f ms, slow: %s" % [frames.size(), frames[frames.size() / 2], frames[-1], ", ".join(slow)])
		get_tree().quit()
		return
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	for i in TIMES.size():
		# Held at each moment, however long the picture takes.
		_film.speed = 0.0
		_film._advance(maxf(0.0, TIMES[i] - _film.time))
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.save_png(folder.path_join("fall_%02d.png" % i))
		shot.resize(480, 270)
		sheet.blit_rect(shot, Rect2i(0, 0, 480, 270), Vector2i(i % 4 * 480, i / 4 * 360))
	_film.speed = 1.0
	_film._advance(10.0)
	while not _over:
		await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join("fall_end.png"))
	sheet.save_png(folder.path_join("fall%s%s.png" % ["_out" if _outside else "", "_chase" if _behind else ""]))
	get_tree().quit()


func _mute_save_notice(mute: bool) -> void:
	var notice := Callable(ScreenManager, &"_on_save_failed")
	if mute and EventBus.save_failed.is_connected(notice):
		EventBus.save_failed.disconnect(notice)
	elif not mute and not EventBus.save_failed.is_connected(notice):
		EventBus.save_failed.connect(notice)
