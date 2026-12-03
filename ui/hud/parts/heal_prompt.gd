class_name HealPrompt
extends Control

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
var _drained := false

@onready var _key_cap: Control = %KeyCap
@onready var _key: Label = %KeyLabel
@onready var _status: Label = %Status
@onready var _bar: ProgressBar = %HoldBar
@onready var _store: Label = %Store

func _ready() -> void:
	add_to_group(&"heal_prompt")
	# Runs while paused too, so the marker shows the pause instead of freezing on stale text.
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_key.text = _key_text()
	EventBus.heal_status_updated.connect(_on_status_updated)

func _process(delta: float) -> void:
	_station = _find_station()
	_drained = _station != null and _station.is_in_group(Slot.DRAINED_HEAL_STATION_GROUP)
	var show_marker := _station != null
	if visible != show_marker:
		visible = show_marker
	if not show_marker:
		return
	_refresh(delta)
	_place()

func _find_station() -> Node3D:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander == null or commander.get(&"is_dead") == true:
		return null
	var channel := commander.get_node_or_null(^"HealChannel")
	if channel != null:
		var used := channel.call(&"get_source") as Node3D
		if used != null and used.is_alive():
			return used
	var reach: float = commander.get_stat(&"heal_range", 3.0)
	var best: Node3D = null
	var best_distance := INF
	var candidates := get_tree().get_nodes_in_group(&"heal_station")
	candidates.append_array(get_tree().get_nodes_in_group(Slot.DRAINED_HEAL_STATION_GROUP))
	for candidate in candidates:
		var station := candidate as Node3D
		if station == null:
			continue
		var drained_slot := station as Slot
		if drained_slot == null and not station.is_alive():
			continue
		var point := drained_slot.anchor.global_position if drained_slot != null else station.global_position
		var distance := Vector2(commander.global_position.x - point.x, commander.global_position.z - point.z).length()
		var tied := best != null and absf(distance - best_distance) <= HealChannel.EPSILON
		if distance <= reach and (distance < best_distance - HealChannel.EPSILON
				or (tied and String(station.slot_id) < String(best.slot_id))):
			best = station
			best_distance = distance
	return best

func _refresh(delta: float) -> void:
	var usable := can_use()
	var holding := usable and _state == HOLD
	_key_cap.modulate = Color.WHITE if usable else locked_modulate
	_key_cap.position.y = 2.0 if holding else 0.0
	_status.text = tr(&"hud.heal.prompt_drained") if _drained else _status_text()
	_bar.visible = holding
	if holding:
		_shown_progress = move_toward(_shown_progress, _progress, bar_speed * delta)
		_bar.value = _shown_progress
	else:
		_shown_progress = 0.0
		_bar.value = 0.0
	if _drained:
		_store.text = tr(&"hud.heal.prompt_drained_detail")
		return
	var max_hp: float = _station.get(&"max_hp")
	_store.text = UiFormat.tr_fmt(&"hud.heal.prompt_store", {
		"hp": UiFormat.num(_station.get(&"hp")), "max": UiFormat.num(max_hp)})

## True when a hold would start or is already going; otherwise the status line says why not.
func can_use() -> bool:
	return (visible and not _drained and not ScreenManager.has_dialog()
		and (_state == HOLD or _state == HEALING or _reason.is_empty()))

func _status_text() -> String:
	if _state == HEALING:
		return UiFormat.tr_fmt(&"hud.heal.healing", {"rate": UiFormat.num(_rate)})
	return tr(_status_reason_key())

func _status_reason_key() -> StringName:
	match _reason:
		&"COMMANDER_MODE": return &"hud.heal.frontline_only"
		&"WAVE_STATE": return &"hud.heal.combat_only"
		&"PAUSED": return &"hud.heal.paused"
		&"NO_STATION_IN_RANGE": return &"hud.heal.too_far"
		&"FULL_HP": return &"hud.heal.full_hp"
		&"NOT_IDLE": return &"hud.heal.busy"
		&"RELEASE_AND_PRESS_E": return &"hud.heal.release"
	return &"hud.heal.prompt"

## Over the station, as HazardGate sits over its tower.
func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _station == null:
		return
	var anchor := (_station as Slot).anchor if _drained else _station
	var point := anchor.global_position + Vector3.UP * marker_height
	if cam.is_position_behind(point):
		position = Vector2(-size.x * 2.0, -size.y * 2.0)
		return
	position = cam.unproject_position(point) - Vector2(size.x * 0.5, size.y)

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
