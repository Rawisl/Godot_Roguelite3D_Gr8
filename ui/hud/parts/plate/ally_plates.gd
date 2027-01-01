class_name AllyPlates
extends Control
## The plates over the heads of the run's allies, one for each (AllyPlate).

const PLATE := preload("res://ui/hud/parts/plate/ally_plate.tscn")

var _from_above := true
var _intro := false


func _ready() -> void:
	EventBus.ally_joined.connect(_on_joined)
	EventBus.camera_view_changed.connect(_on_view_changed)
	EventBus.camera_frame_changed.connect(_on_frame_changed)
	# The camera may have been there first.
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null:
		_on_view_changed(rig.get_view())


func plate(slot: int) -> AllyPlate:
	return get_child(slot) as AllyPlate if slot < get_child_count() else null


func _on_joined(slot: int, _data: AllyData) -> void:
	if slot == 0:
		for old in get_children():
			remove_child(old)
			old.queue_free()
	var made := PLATE.instantiate() as AllyPlate
	made.slot = slot
	made.ally = AllySquad.find(get_tree()).allies[slot]
	add_child(made)
	_allow()


func _on_view_changed(view: StringName) -> void:
	_from_above = view != &"THIRD_PERSON"
	_allow()


func _on_frame_changed(frame: StringName) -> void:
	_intro = frame == &"BOSS_INTRO"
	_allow()


func _allow() -> void:
	for made: AllyPlate in get_children():
		made.allowed = _from_above and not _intro
