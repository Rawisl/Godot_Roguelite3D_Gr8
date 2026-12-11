class_name TownGatePrompt
extends Control
## The fortress gate's guide, only in PREP when the gate opens. Away from the gate a beacon floats
## over it and an arrow around the commander points at it: all along outside, and inside the quarter
## only while the gate is off screen. In reach, the key hint is written on the ground instead. The
## key asks TownState to walk through; it checks again there.

const ACTION := &"interact"

## Beacon height over the gate spot, outside (the arena) and inside (the quarter).
@export var beacon_height_outside := 3.2
@export var beacon_height_inside := 2.6
## How far into the quarter, away from the wall, the inside key hint is written so the gatehouse
## does not cover it.
@export var inside_text_offset := 2.0
## How far out into the arena, away from the wall, the outside key hint is written: the arena camera
## looks along the wall, which would cover a hint written at the gate.
@export var outside_text_offset := 2.5

var _text := TownMarkers.make_ground_text()
var _beacon := TownMarkers.make_beacon()
@onready var _arrow: TownArrow = %Arrow


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	for marker: Node3D in [_text, _beacon]:
		if is_instance_valid(marker):
			marker.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo() and _text.visible and _can_use():
		get_viewport().set_input_as_handled()
		EventBus.town_gate_requested.emit()


func _process(delta: float) -> void:
	_text.visible = false
	_beacon.visible = false
	_update(delta)


func _update(delta: float) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var town: TownState = commander.get(&"town_state") if commander != null else null
	var area := TownArea.find(get_tree())
	var camera := get_viewport().get_camera_3d()
	if town == null or camera == null or not is_visible_in_tree():
		return
	if not TownMarkers.park(_text, area) or not TownMarkers.park(_beacon, area):
		return
	var spot_marker := area.inside_gate if town.in_town else area.outside_gate
	if spot_marker == null:
		return
	# The gate only opens in PREP or after a flag called early, so otherwise nothing points at it.
	if town.gate_refusal() != TownState.REASON_NONE:
		return
	var spot := spot_marker.global_position
	var feet := commander.global_position
	if town.is_near_gate():
		_show_text(area, town.in_town, feet, spot, camera, delta)
		return
	var height := beacon_height_inside if town.in_town else beacon_height_outside
	_beacon.visible = true
	TownMarkers.place_beacon(_beacon, spot, height, 0.0)
	# Outside, the arrow leads the way all along; inside, only while the gate is off screen and the
	# commander is not busy at a stall, where it would cross the stall's key hint.
	if not town.in_town:
		_arrow.point_at(feet, spot, camera, delta)
	elif not TownMarkers.on_screen(camera, spot + Vector3.UP * height) 			and TownStallPrompt.stall_in_reach(get_tree()) == TownArea.STALL_NONE:
		_arrow.point_at(feet, spot, camera, delta)


func _show_text(area: TownArea, in_town: bool, feet: Vector3, spot: Vector3, camera: Camera3D, delta: float) -> void:
	_text.text = TownMarkers.interact_text(ACTION, tr(&"hud.town.leave" if in_town else &"hud.town.enter"),
			&"phone.interact.leave" if in_town else &"phone.interact.enter")
	var inward := (area.inside_gate.global_position - area.outside_gate.global_position).slide(Vector3.UP).normalized()
	spot += inward * inside_text_offset if in_town else -inward * outside_text_offset
	TownMarkers.place_text(_text, feet - spot, spot, camera, delta)
	_text.visible = true


## True while the gate can be walked through: the key, or the phone's interact button, works now.
func can_interact() -> bool:
	return _text.visible and _can_use()


## The phone.interact.* label of the interact button while the gate can be used.
func interact_label() -> StringName:
	var commander := get_tree().get_first_node_in_group(&"commander")
	var town: TownState = commander.get(&"town_state") if commander != null else null
	return &"phone.interact.leave" if town != null and town.in_town else &"phone.interact.enter"


func _can_use() -> bool:
	var commander := get_tree().get_first_node_in_group(&"commander")
	var town: TownState = commander.get(&"town_state") if commander != null else null
	return town != null and town.gate_refusal() == TownState.REASON_NONE

