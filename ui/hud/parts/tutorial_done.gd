class_name TutorialDone
extends CenterCard
## The card at the end of the tutorial run. Its button finishes the tutorial: tutorial_done is
## saved and the game loads the real run. Above it, the keys no HUD button shows.

## Each row: an input action, named by its controls.* string.
const SHORTCUTS: Array[StringName] = [&"emergency_repair", &"character_status", &"show_ranges",
	&"slot_highlight_toggle", &"battle_cry", &"weapon_swap", &"toggle_hud", &"pause"]

var _service: TutorialService

@onready var _keys: GridContainer = %Keys


func _ready() -> void:
	super()
	_fill_keys()
	# Phones have no keys: the list of shortcuts would only confuse there.
	if PhoneInput.enabled:
		%Keys.get_parent().get_parent().hide()
	_service = get_tree().get_first_node_in_group(&"tutorial") as TutorialService
	if _service == null:
		return
	_service.step_changed.connect(_on_step_changed)
	closed.connect(_service.finish)


func _fill_keys() -> void:
	for i in _keys.get_child_count():
		var row := _keys.get_child(i)
		row.visible = i < SHORTCUTS.size()
		if not row.visible:
			continue
		var action := SHORTCUTS[i]
		(row.get_node(^"Cap/CapText") as Label).text = TutorialHint.cap_text(action)
		(row.get_node(^"KeyText") as Label).text = tr(StringName("controls." + action))


func _on_step_changed(step: StringName) -> void:
	if step == TutorialService.DONE:
		open()
