class_name TutorialDone
extends CenterCard
## The card at the end of the tutorial run. Its button finishes the tutorial: tutorial_done is
## saved and the game loads the real run. Above it, the keys no HUD button shows.

## Each row: an input action, named by its controls.* string.
const SHORTCUTS: Array[StringName] = [&"emergency_repair", &"character_status", &"show_ranges",
	&"slot_highlight_toggle", &"battle_cry", &"weapon_swap", &"toggle_hud", &"pause"]

const UNLOCKED_SCENE := preload("res://ui/hud/parts/training_unlocked_dialog.tscn")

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
	closed.connect(_on_closed)


func _fill_keys() -> void:
	for i in _keys.get_child_count():
		var row := _keys.get_child(i)
		row.visible = i < SHORTCUTS.size()
		if not row.visible:
			continue
		var action := SHORTCUTS[i]
		(row.get_node(^"Cap/CapText") as Label).text = TutorialHint.cap_text(action)
		(row.get_node(^"KeyText") as Label).text = tr(StringName("controls." + action))


## The first time through, a dialog says the training room is now open and asks: back to the
## lobby, or on into the real run. A replay goes straight back to the menu.
func _on_closed() -> void:
	if RunLoader.tutorial_is_replay or RunLoader.training_unlocked():
		_service.finish()
		return
	SaveManager.mark_training_unlocked()
	var dialog := UNLOCKED_SCENE.instantiate() as TrainingUnlockedDialog
	if not ScreenManager.open_dialog(dialog):
		_service.finish()
		return
	TimeManager.request_pause(TimeManager.REASON_GUIDE)
	dialog.chosen.connect(_leave_tutorial)


func _leave_tutorial(to_lobby: bool) -> void:
	TimeManager.release_pause(TimeManager.REASON_GUIDE)
	RunLoader.tutorial_to_menu = to_lobby
	_service.finish()


func _on_step_changed(step: StringName) -> void:
	if step == TutorialService.DONE:
		# A replay from the menu goes back to the menu, not into the real run.
		if RunLoader.tutorial_is_replay:
			%GoButton.text = tr(&"tutorial.done.go_menu")
			%Body.text = tr(&"tutorial.done.body_replay")
		open()
