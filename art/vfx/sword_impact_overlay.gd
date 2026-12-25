extends CanvasLayer
## A short colour split and blur at the screen edges when the commander's heavy sword hits land or an
## enemy hurts them. Off at low combat effects, reduced flash or reduced motion.

## Real seconds from one hurt effect to the next: it copies the screen and reads it several times a pixel, and in a
## crowd it would run all the time.
const HURT_INTERVAL := 0.25

var _quality: StringName
var _last_hurt := -INF
var _material := ShaderMaterial.new()
var _started := 0.0
var _duration := 0.0
var _priority := 0
var _reduce_flash := false
var _reduced_motion := false


func _ready() -> void:
	layer = -2 # Above the 3D scene, below weather and HUD.
	_material.shader = preload("res://art/shaders/sword_impact.gdshader")
	_apply_quality()
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.material = _material
	add_child(rect)
	_reduce_flash = bool(GameState.get_setting(&"reduce_flash", false))
	_reduced_motion = bool(GameState.get_setting(&"reduced_motion", false))
	EventBus.settings_changed.connect(_settings_changed)
	EventBus.commander_sword_hit.connect(_on_hit)
	EventBus.commander_hit_by_enemy.connect(_on_hurt)
	EventBus.pause_changed.connect(_on_pause)


func _apply_quality() -> void:
	_stop()
	_last_hurt = -INF
	_quality = StringName(QualitySettings.current(&"combat_effects"))
	_material.set_shader_parameter(&"mobile_blur", _quality == QualitySettings.MEDIUM)


func _on_hit(step: int, _direction: Vector3, targets: Array) -> void:
	if targets.is_empty() or step not in [4, 7] or _reduce_flash or _reduced_motion or _quality == QualitySettings.LOW:
		return
	if step == 7:
		_pulse(0.15, 0.050, 1.0, 3)
	else:
		_pulse(0.08, 0.032, 0.0, 3)


func _on_hurt(is_boss: bool) -> void:
	# Never restart a pulse in a crowd or overwrite the player's sword feedback.
	if _reduce_flash or _reduced_motion or (visible and _priority >= (2 if is_boss else 1)):
		return
	if _quality == QualitySettings.LOW:
		return
	var elapsed := TimeManager.real_time - _last_hurt
	if elapsed >= 0.0 and elapsed < HURT_INTERVAL:
		return
	_last_hurt = TimeManager.real_time
	var medium := _quality == QualitySettings.MEDIUM
	if is_boss:
		_pulse(0.11, 0.012, 0.0 if medium else 0.75, 2)
	else:
		_pulse(0.085, 0.008, 0.0 if medium else 0.55, 1)


func _pulse(duration: float, split: float, blur: float, priority: int) -> void:
	_duration = duration
	_priority = priority
	_started = TimeManager.real_time
	_material.set_shader_parameter(&"channel_split", split)
	_material.set_shader_parameter(&"blur", blur)
	_material.set_shader_parameter(&"strength", 1.0)
	show()
	set_process(true)


func _process(_delta: float) -> void:
	# Real time keeps the pulse short even during hit stop.
	var elapsed := TimeManager.real_time - _started
	if elapsed >= _duration or elapsed < 0.0:
		_stop()
	else:
		_material.set_shader_parameter(&"strength", 1.0 - smoothstep(0.0, _duration, elapsed))


func _stop() -> void:
	hide()
	set_process(false)


func _on_pause(paused: bool) -> void:
	if paused:
		_stop()


func _settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"combat_effects":
		_apply_quality()
	if key == &"reduce_flash":
		_reduce_flash = bool(value)
	elif key == &"reduced_motion":
		_reduced_motion = bool(value)
	if _reduce_flash or _reduced_motion:
		_stop()
