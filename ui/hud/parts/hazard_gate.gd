class_name HazardGate
extends Button
## Interaction billboard over the portal, driven by the arena's current Hazard offer.

const ACTION := &"hazard_enter"

@export var marker_height := 3.0
@export var locked_modulate := Color(1, 1, 1, 0.6)

var _reward_mult := 0
var _commander := false
var _paused := false
var _used := false
var _in_room := false

@onready var _status: Label = %Status
@onready var _key_cap: Control = %KeyCap


func _ready() -> void:
	add_to_group(&"hazard_gate")
	%Title.text = tr(&"hud.hazard.title")
	%Subtitle.text = tr(&"hud.hazard.prompt")
	%KeyLabel.text = _key_text()
	if PhoneInput.enabled:
		mouse_filter = Control.MOUSE_FILTER_STOP
		pressed.connect(try_enter)
		_key_cap.hide()
		%Subtitle.hide()
	EventBus.run_started.connect(_on_run_started)
	EventBus.commander_mode_changed.connect(_on_mode_changed)
	EventBus.pause_changed.connect(_on_pause_changed)
	EventBus.hazard_trial_offered.connect(_on_offered)
	EventBus.hazard_trial_entered.connect(_on_entered)
	EventBus.hazard_trial_exited.connect(_on_exited)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo() and try_enter():
		get_viewport().set_input_as_handled()


func try_enter() -> bool:
	_refresh()
	if not visible or disabled:
		return false
	EventBus.hazard_enter_requested.emit()
	return _in_room


func lock_reason() -> StringName:
	if _reward_mult <= 0 or _in_room:
		return &"hud.hazard.state"
	if _paused or TimeManager.is_paused:
		return &"hud.hazard.paused"
	if ScreenManager.has_dialog():
		return &"hud.hazard.dialog"
	if _commander:
		return &"hud.hazard.frontline"
	if _used:
		return &"hud.hazard.used"
	return &""


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var portal := HazardPortal.find_near(get_tree(), commander)
	var camera := get_viewport().get_camera_3d()
	if _in_room or portal == null or camera == null:
		hide()
		return
	var point := portal.global_position + Vector3.UP * marker_height
	if camera.is_position_behind(point):
		hide()
		return
	position = camera.unproject_position(point) - Vector2(size.x * 0.5, size.y)
	show()
	var reason := lock_reason()
	disabled = reason != &""
	_key_cap.modulate = locked_modulate if disabled else Color.WHITE
	if _used:
		_status.text = tr(&"hud.hazard.used")
	elif _reward_mult > 0:
		_status.text = UiFormat.tr_fmt(&"hud.hazard.multiplier", {"mult": _reward_mult})
	else:
		_status.text = tr(&"hud.hazard.state")


func _key_text() -> String:
	for event in InputMap.action_get_events(ACTION):
		var key := event as InputEventKey
		if key != null:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return ""


func _on_run_started() -> void:
	_reward_mult = 0
	_used = false
	_in_room = false


func _on_mode_changed(mode: StringName) -> void:
	_commander = mode == &"COMMANDER"
	_refresh()


func _on_pause_changed(is_paused: bool) -> void:
	_paused = is_paused
	_refresh()


func _on_offered(_wave: int, reward_mult: int, _size: int, _types: Array) -> void:
	_reward_mult = reward_mult
	_used = false
	_refresh()


func _on_entered(_wave: int, _types: Array) -> void:
	_in_room = true
	hide()


func _on_exited(_reason: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
	_in_room = false
	_used = true
	_refresh()
