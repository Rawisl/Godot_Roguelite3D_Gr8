class_name TownGatePrompt
extends Button
## Interaction billboard over the fortress gate, on the side the commander stands. The key and a
## click both ask TownState to walk through; it checks again there.

const ACTION := &"interact"

@export var marker_height := 2.5
@export var locked_modulate := Color(1, 1, 1, 0.6)

@onready var _status: Label = %Status
@onready var _key_cap: Control = %KeyCap


func _ready() -> void:
	%Title.text = tr(&"hud.town.title")
	%KeyLabel.text = _key_text()
	pressed.connect(func() -> void: EventBus.town_gate_requested.emit())
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo() and visible and not disabled:
		get_viewport().set_input_as_handled()
		EventBus.town_gate_requested.emit()


func _process(_delta: float) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander")
	var town: TownState = commander.get(&"town_state") if commander != null else null
	var area := TownArea.find(get_tree())
	var camera := get_viewport().get_camera_3d()
	if town == null or area == null or camera == null or not town.is_near_gate():
		hide()
		return
	var reason := town.gate_refusal()
	var marker := area.inside_gate if town.in_town else area.outside_gate
	var point := marker.global_position + Vector3.UP * marker_height
	if reason == TownState.REASON_UNAVAILABLE or camera.is_position_behind(point):
		hide()
		return
	position = camera.unproject_position(point) - Vector2(size.x * 0.5, size.y)
	show()
	disabled = reason != TownState.REASON_NONE
	_key_cap.modulate = locked_modulate if disabled else Color.WHITE
	if disabled:
		_status.text = tr(reason)
	else:
		_status.text = tr(&"hud.town.leave" if town.in_town else &"hud.town.enter")


func _key_text() -> String:
	for event in InputMap.action_get_events(ACTION):
		var key := event as InputEventKey
		if key != null:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return ""
