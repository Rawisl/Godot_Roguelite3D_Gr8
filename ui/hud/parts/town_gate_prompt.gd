class_name TownGatePrompt
extends Control
## The fortress gate's guide, only while the gate lets the commander through. Away from the gate a
## beacon floats over it and an arrow around the commander points at it: all along outside, and
## inside the quarter only while the gate is off screen. The gate is walked through, so there is no
## key to press at it.

## Beacon height over the gate spot, outside (the arena) and inside (the quarter).
@export var beacon_height_outside := 3.2
@export var beacon_height_inside := 2.6

## Made in _ready, not with the node: hud.tscn builds TownStallPrompt from this scene with its own
## script, and a beacon made before that swap stayed behind, out of the tree, every run.
var _beacon: MeshInstance3D
@onready var _arrow: TownArrow = %Arrow


func _ready() -> void:
	_beacon = TownMarkers.make_beacon()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	TownMarkers.drop(_beacon)


func _process(delta: float) -> void:
	_beacon.visible = false
	_update(delta)


func _update(delta: float) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	var town: TownState = commander.get(&"town_state") if commander != null else null
	var area := TownArea.find(get_tree())
	var camera := get_viewport().get_camera_3d()
	if town == null or camera == null or not is_visible_in_tree():
		return
	if not TownMarkers.park(_beacon, area):
		return
	if area.gate == null:
		return
	var spot := area.gate.global_position
	var feet := commander.global_position
	var reach := area.inside_gate_range if town.in_town else area.outside_gate_range
	# The gate only opens in PREP or after a flag called early, so otherwise nothing points at it.
	# Close by, the gate is in view and needs no pointer.
	if town.gate_refusal() != TownState.REASON_NONE or Vector2(spot.x - feet.x, spot.z - feet.z).length() <= reach:
		return
	var height := beacon_height_inside if town.in_town else beacon_height_outside
	_beacon.visible = true
	TownMarkers.place_beacon(_beacon, spot, height, 0.0)
	# Outside, the arrow leads the way all along; inside, only while the gate is off screen and the
	# commander is not busy at a stall, where it would cross the stall's key hint.
	if not town.in_town:
		_arrow.point_at(feet, spot, camera, delta)
	elif not TownMarkers.on_screen(camera, spot + Vector3.UP * height) \
			and TownStallPrompt.stall_in_reach(get_tree()) == TownArea.STALL_NONE:
		_arrow.point_at(feet, spot, camera, delta)


## The gate has no button. The phone controls and the tutorial still ask.
func can_interact() -> bool:
	return false


## The phone.interact.* label of the interact button, for the same callers.
func interact_label() -> StringName:
	return &""
