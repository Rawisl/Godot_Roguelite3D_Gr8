extends Node
## The fall of the Fortress as a run plays it, without having to lose one. Open preview.tscn and
## press F6: the game loads, a band of real enemy units is set on the wall, then the film plays over
## it. R plays it again from a fresh run (new townsfolk), H holds the picture on one of the townsfolk
## once it gets there (the town goes on moving), Esc quits
## after the film (during it, Esc or Space skips). Nothing of the player's save or settings is read
## or written.

const OUTRO := preload("res://ui/screens/defeat_outro.gd")
## Fortress HP the film starts from, so the wall already shows the fight.
const WORN := 0.2
## Film time of the held picture.
const HOLD_AT := 10.0
## The units set on the wall before the film, as a wave would leave them.
const BAND: Array[String] = ["grunt", "brute", "grunt", "captain", "assassin", "grunt"]
const BAND_SIZE := 18

var _run: Node
var _outro: CanvasLayer
var _label: Label
var _hold := false
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.settings_path = "user://_defeat_outro_preview.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new("user://_defeat_outro_preview.json"))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(16.0, 12.0)
	_label.add_theme_constant_override(&"outline_size", 6)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	layer.add_child(_label)
	# The root is still adding this scene.
	await get_tree().process_frame
	_play()


func _play() -> void:
	_busy = true
	_label.text = "Đang tải…"
	if _run != null:
		TimeManager.release_pause(TimeManager.REASON_DEFEAT_OUTRO)
		get_tree().current_scene = null
		_run.queue_free()
		await get_tree().process_frame
	_run = (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_run)
	get_tree().current_scene = _run
	# Last in the tree hears a key first: the film swallows every key once it has it.
	get_tree().root.move_child(self, -1)
	GameState.current = GameState.AppState.RUN
	for frame in 30:
		await get_tree().process_frame
	var waves := _run.find_children("*", "WaveManager", true, false)[0] as WaveManager
	waves.wave_clock_enabled = false
	var fortress := _run.find_children("*", "Fortress", true, false)[0] as Fortress
	var health := fortress.health
	health.take_damage(DamageInfo.true_damage(health.hp - roundi(health.max_hp * WORN)))
	for i in BAND_SIZE:
		var scene := load("res://entities/enemy/%s.tscn" % BAND[i % BAND.size()]) as PackedScene
		var at := fortress.global_position
		var model := _run.find_child("Fortress", true, false) as Node3D
		if model != null:
			at = model.global_transform * Vector3(5.0 + (i / 6) * 2.2, 0.0, (i % 6 - 2.5) * 1.6)
		waves.spawn_wave_unit(scene, 1, at)
	_label.text = ""
	await get_tree().create_timer(2.0).timeout
	TimeManager.request_pause(TimeManager.REASON_DEFEAT_OUTRO)
	_outro = OUTRO.new()
	_outro.ends_black = false
	_run.add_child(_outro)
	await _outro.play(fortress)
	_busy = false
	_label.text = "R: xem lại    H: %s    Esc: thoát" % ("đang giữ cảnh dân, bấm R để xem" if _hold else "giữ cảnh dân khóc")


func _process(_delta: float) -> void:
	# Stops the film's clock on the huddle; its people go on crying.
	if _hold and _busy and is_instance_valid(_outro) and float(_outro.get(&"time")) >= HOLD_AT:
		_outro.set(&"time", HOLD_AT)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_ESCAPE:
			if not _busy:
				get_tree().quit()
		KEY_R:
			if not _busy:
				_play()
		KEY_H:
			_hold = not _hold
		_:
			return
	# During the film Esc goes on to it, to skip.
	if key.physical_keycode != KEY_ESCAPE:
		get_viewport().set_input_as_handled()
