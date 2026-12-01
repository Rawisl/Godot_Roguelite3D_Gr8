class_name HealPrompt
extends Button
## "Hold E to heal" marker over a heal station while the Commander stands inside its heal range, the
## way HazardGate marks the Hazard Trial tower: the E key, what holding does right now (or why it
## cannot), the hold progress and what is left in the station. Holding the mouse on the marker is
## the same as holding E: it tells the HealChannel through set_pointer_held, so the hold time and
## the cancels are the channel's own. The state comes from EventBus.heal_status_updated.

const ACTION := &"heal_channel"
const IDLE := &"IDLE"
const HOLD := &"HOLD"
const HEALING := &"HEALING"

## Height above the station where the marker sits, in metres.
@export var marker_height := 2.6
## Look of a marker that cannot be used right now (greyed, as HazardGate does).
@export var locked_modulate := Color(1, 1, 1, 0.6)
## How fast the bar follows the progress, per second.
@export var bar_speed := 20.0

var _state: StringName = IDLE
var _reason: StringName = &""
var _progress := 0.0
var _rate := 0.0
var _shown_progress := 0.0
var _station: Node3D = null
var _channel: Node = null
var _pointer_down := false

@onready var _body: Control = %Body
@onready var _key_cap: Control = %KeyCap
@onready var _key: Label = %KeyLabel
@onready var _status: Label = %Status
@onready var _bar: ProgressBar = %HoldBar
@onready var _store: Label = %Store

func _ready() -> void:
	add_to_group(&"heal_prompt")
	# Runs while paused too, so the marker shows the pause instead of freezing on stale text.
	process_mode = Node.PROCESS_MODE_ALWAYS
	focus_mode = Control.FOCUS_NONE
	visible = false
	_key.text = _key_text()
	button_down.connect(_set_pointer.bind(true))
	button_up.connect(_set_pointer.bind(false))
	visibility_changed.connect(_on_visibility_changed)
	EventBus.heal_status_updated.connect(_on_status_updated)

func _exit_tree() -> void:
	_set_pointer(false)

func _process(delta: float) -> void:
	_station = _find_station()
	var show_marker := _station != null
	if visible != show_marker:
		visible = show_marker
	if not show_marker:
		return
	_refresh(delta)
	_place()

## The station the marker stands over: the one being used, else the nearest living one in range.
func _find_station() -> Node3D:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander == null or commander.get(&"is_dead") == true:
		_channel = null
		return null
	_channel = commander.get_node_or_null(^"HealChannel")
	if _channel != null and _channel.has_method(&"get_source"):
		var used := _channel.call(&"get_source") as Node3D
		if used != null and used.is_alive():
			return used
	var reach: float = commander.get_stat(&"heal_range", 3.0)
	var best: Node3D = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"heal_station"):
		var station := node as Node3D
		if station == null or not station.is_alive():
			continue
		var distance := Vector2(commander.global_position.x - station.global_position.x,
				commander.global_position.z - station.global_position.z).length()
		if distance <= reach and distance < best_distance:
			best = station
			best_distance = distance
	return best

func _refresh(delta: float) -> void:
	var usable := can_use()
	var locked := not usable or ScreenManager.has_dialog()
	disabled = locked
	if locked:
		_set_pointer(false)
	_key_cap.visible = usable
	_body.modulate = Color.WHITE if usable else locked_modulate
	_status.text = _status_text()
	var holding := _state == HOLD
	_bar.visible = holding
	if holding:
		_shown_progress = move_toward(_shown_progress, _progress, bar_speed * delta)
		_bar.value = _shown_progress
	else:
		_shown_progress = 0.0
		_bar.value = 0.0
	var max_hp: float = _station.get(&"max_hp")
	_store.text = UiFormat.tr_fmt(&"hud.heal.prompt_store", {
		"hp": UiFormat.num(_station.get(&"hp")), "max": UiFormat.num(max_hp)})

## True when a hold would start or is already going; otherwise the status line says why not.
func can_use() -> bool:
	return _state == HOLD or _state == HEALING or _status_reason_key() == &"hud.heal.prompt"

func _status_text() -> String:
	if _state == HEALING:
		return UiFormat.tr_fmt(&"hud.heal.healing", {"rate": UiFormat.num(_rate)})
	return tr(_status_reason_key())

func _status_reason_key() -> StringName:
	match _reason:
		&"COMMANDER_MODE": return &"hud.heal.frontline_only"
		&"WAVE_STATE": return &"hud.heal.combat_only"
		&"PAUSED": return &"hud.heal.paused"
		&"FULL_HP": return &"hud.heal.full_hp"
		&"NOT_IDLE": return &"hud.heal.busy"
		&"RELEASE_AND_PRESS_E": return &"hud.heal.release"
	return &"hud.heal.prompt"

## Over the station, as HazardGate sits over its tower.
func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _station == null:
		return
	var point := _station.global_position + Vector3.UP * marker_height
	if cam.is_position_behind(point):
		position = Vector2(-size.x * 2.0, -size.y * 2.0)
		return
	position = cam.unproject_position(point) - Vector2(size.x * 0.5, size.y)

func _set_pointer(down: bool) -> void:
	if down == _pointer_down:
		return
	_pointer_down = down
	if _channel != null and is_instance_valid(_channel) and _channel.has_method(&"set_pointer_held"):
		_channel.call(&"set_pointer_held", down)

func _on_visibility_changed() -> void:
	if not visible:
		_set_pointer(false)

func _on_status_updated(state: StringName, reason: StringName, progress: float,
		_remaining: float, rate: float, _alive: int, _total: int) -> void:
	_state = state
	_reason = reason
	_progress = progress
	_rate = rate

func _key_text() -> String:
	if not InputMap.has_action(ACTION):
		return ""
	for event in InputMap.action_get_events(ACTION):
		var key := event as InputEventKey
		if key != null:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return ""
