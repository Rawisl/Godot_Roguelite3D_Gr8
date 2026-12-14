extends Node
## The fortress at any HP, in the real game. Open preview.tscn and press F6, then drag the slider: cracks,
## smoke, fire and the burning quarter follow it both ways. The camera is the game's (walk with the
## commander), C switches to a view of the whole wall, K destroys the fortress and plays the defeat
## (the gate bursts and the quarter is sacked), Esc closes. The buttons play each new sound alone. Nothing of the player's save or settings is read or written.

## HP in percent behind the keys 1 to 4: whole, lightly damaged, heavily damaged, about to fall.
const PRESETS: Array[float] = [100.0, 70.0, 45.0, 20.0]
## Sound id -> the name on its button.
const SOUNDS := {
	&"wall_crumble": "Đá lở", &"war_horn": "Tù và (lúc thua)", &"gate_ram": "Húc cổng",
	&"gate_burst": "Cổng vỡ", &"horde_march": "Bước chân", &"invader_roar": "Quái gào", &"defeat_drums": "Trống thua",
}

var _run: Node
var _fortress: Fortress
var _slider: HSlider
var _label: Label
var _overview: Camera3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.settings_path = "user://_fortress_damage_preview.cfg"
	GameConfig.online_enabled = false
	SaveManager.set_repository(LocalSaveRepository.new("user://_fortress_damage_preview.json"))
	SaveManager.data = SaveManager.DEFAULT_DATA.duplicate(true)
	SaveManager.can_write = true
	# The root is still adding this scene.
	await get_tree().process_frame
	_run = (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_run)
	get_tree().current_scene = _run
	GameState.current = GameState.AppState.RUN
	for frame in 30:
		await get_tree().process_frame
	(_run.find_children("*", "WaveManager", true, false)[0] as WaveManager).wave_clock_enabled = false
	_fortress = _run.find_children("*", "Fortress", true, false)[0] as Fortress
	_add_controls()


func _add_controls() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var box := VBoxContainer.new()
	# Under the HUD's own panel.
	box.position = Vector2(16.0, 240.0)
	layer.add_child(box)
	_label = Label.new()
	_label.add_theme_constant_override(&"outline_size", 6)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	box.add_child(_label)
	_slider = HSlider.new()
	_slider.custom_minimum_size = Vector2(320.0, 24.0)
	_slider.min_value = 1.0
	_slider.max_value = 100.0
	_slider.value = 100.0
	# The keys that walk the commander must not move it.
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.value_changed.connect(_set_percent)
	box.add_child(_slider)
	var sounds := GridContainer.new()
	sounds.columns = 2
	box.add_child(sounds)
	for id: StringName in SOUNDS:
		var button := Button.new()
		button.text = "Nghe: %s" % SOUNDS[id]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(AudioManager.play.bind(id))
		sounds.add_child(button)
	_show_percent(100.0)


func _set_percent(percent: float) -> void:
	var health := _fortress.health
	var wanted := roundi(health.max_hp * percent / 100.0)
	if wanted < health.hp:
		health.take_damage(DamageInfo.true_damage(health.hp - wanted))
	elif wanted > health.hp:
		health.heal(wanted - health.hp)
	_show_percent(percent)


func _show_percent(percent: float) -> void:
	_label.text = "Máu thành: %d%%\n1-4: mốc hư hại    C: toàn cảnh    K: phá cổng    Esc: thoát" % roundi(percent)


func _toggle_overview() -> void:
	if _overview == null:
		var previous := get_viewport().get_camera_3d()
		_overview = Camera3D.new()
		_run.add_child(_overview)
		_overview.projection = Camera3D.PROJECTION_ORTHOGONAL
		_overview.size = 34.0
		var target := _fortress.global_position + Vector3.UP * 2.5
		_overview.look_at_from_position(target + Vector3(16.0, 14.0, 11.0) * 2.0, target)
		if previous != null:
			_overview.environment = previous.environment
			_overview.far = previous.far
			_overview.set_meta(&"previous", previous)
		_overview.make_current()
	else:
		var previous := _overview.get_meta(&"previous", null) as Camera3D
		_overview.queue_free()
		_overview = null
		if previous != null:
			previous.make_current()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _fortress == null:
		return
	var code := key.physical_keycode
	if code == KEY_ESCAPE:
		get_tree().quit()
		return
	if not is_instance_valid(_fortress) or _fortress.is_destroyed():
		return
	if code >= KEY_1 and code <= KEY_4:
		_slider.value = PRESETS[code - KEY_1]
	elif code == KEY_C:
		_toggle_overview()
	elif code == KEY_K:
		# A run ends only in a fight or through the fortress's own death.
		_fortress.health.take_damage(DamageInfo.true_damage(_fortress.health.hp))
		_label.text = ""
	else:
		return
	get_viewport().set_input_as_handled()
