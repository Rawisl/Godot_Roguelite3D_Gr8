class_name HealPrompt
extends Control

const IDLE := &"IDLE"
const HEALING := &"HEALING"

## Height above the station where the marker sits, in metres.
@export var marker_height := 2.6

var _state: StringName = IDLE
var _reason: StringName = &""
var _remaining := 0.0
var _rate := 0.0
var _station: Node3D = null
var _drained := false

@onready var _status: Label = %Status
@onready var _store: Label = %Store

func _ready() -> void:
	add_to_group(&"heal_prompt")
	# Runs while paused too, so the marker shows the pause instead of freezing on stale text.
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	EventBus.heal_status_updated.connect(_on_status_updated)

func _process(_delta: float) -> void:
	_station = _find_station()
	_drained = _station != null and _station.is_in_group(Slot.DRAINED_HEAL_STATION_GROUP)
	var show_marker := _station != null
	if visible != show_marker:
		visible = show_marker
	if not show_marker:
		return
	_refresh()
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

func _refresh() -> void:
	_status.text = tr(&"hud.heal.prompt_drained") if _drained else _status_text()
	if _drained:
		_store.text = tr(&"hud.heal.prompt_drained_detail")
		return
	var max_hp: float = _station.get(&"max_hp")
	_store.text = UiFormat.tr_fmt(&"hud.heal.prompt_store", {
		"hp": UiFormat.num(_station.get(&"hp")), "max": UiFormat.num(max_hp)})

func _status_text() -> String:
	if _state == HEALING:
		return UiFormat.tr_fmt(&"hud.heal.healing", {"rate": UiFormat.num(_rate)})
	if _reason == &"UNDER_ATTACK":
		# Rounded up to a tenth, so the wait never reads as 0 while it still runs.
		var seconds := ceilf(_remaining * 10.0 - 0.001) / 10.0
		return UiFormat.tr_fmt(&"hud.heal.under_attack", {"seconds": UiFormat.num(seconds)})
	return tr(_status_reason_key())

func _status_reason_key() -> StringName:
	match _reason:
		&"COMMANDER_MODE": return &"hud.heal.frontline_only"
		&"WAVE_STATE": return &"hud.heal.combat_only"
		&"PAUSED": return &"hud.heal.paused"
		&"NO_STATION_IN_RANGE": return &"hud.heal.too_far"
		&"FULL_HP": return &"hud.heal.full_hp"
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

func _on_status_updated(state: StringName, reason: StringName, _progress: float,
		remaining: float, rate: float, _alive: int, _total: int) -> void:
	_state = state
	_reason = reason
	_remaining = remaining
	_rate = rate
