class_name TownStallPrompt
extends Button
## Interaction billboard over a stall of the fortress quarter, shown while the commander stands in
## its reach. The key and a click both ask for the stall's panel. Same layout as the gate prompt.

const ACTION := &"interact"
const NAME_KEYS := {
	TownArea.STALL_SHOP: &"hud.stall.shop",
	TownArea.STALL_SMITHY: &"hud.stall.smithy",
}

@export var marker_height := 2.5

var _stall: StringName = TownArea.STALL_NONE


func _ready() -> void:
	%KeyLabel.text = _key_text()
	%Status.text = tr(&"hud.stall.open")
	pressed.connect(_open)
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo() and visible:
		get_viewport().set_input_as_handled()
		_open()


func _process(_delta: float) -> void:
	var area := TownArea.find(get_tree())
	var camera := get_viewport().get_camera_3d()
	_stall = stall_in_reach(get_tree())
	if _stall == TownArea.STALL_NONE or camera == null or TownStallPanel.is_any_open(get_tree()):
		hide()
		return
	var point := area.get_stall_point(_stall).global_position + Vector3.UP * marker_height
	if camera.is_position_behind(point):
		hide()
		return
	%Title.text = tr(NAME_KEYS[_stall])
	position = camera.unproject_position(point) - Vector2(size.x * 0.5, size.y)
	show()


## The stall the commander can use right now, STALL_NONE when none: it has to be inside the
## quarter, on its feet, out of the overview, with nothing pausing the game.
static func stall_in_reach(tree: SceneTree) -> StringName:
	var commander := tree.get_first_node_in_group(&"commander")
	var town: TownState = commander.get(&"town_state") if commander != null else null
	var area := TownArea.find(tree)
	if town == null or area == null or not town.in_town or town.overview or town.is_landing():
		return TownArea.STALL_NONE
	if commander.is_dead or TimeManager.is_paused or ScreenManager.has_dialog():
		return TownArea.STALL_NONE
	return area.stall_at(commander.global_position)


func _open() -> void:
	if _stall != TownArea.STALL_NONE:
		EventBus.town_stall_requested.emit(_stall)


func _key_text() -> String:
	for event in InputMap.action_get_events(ACTION):
		var key := event as InputEventKey
		if key != null:
			return OS.get_keycode_string(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return ""
