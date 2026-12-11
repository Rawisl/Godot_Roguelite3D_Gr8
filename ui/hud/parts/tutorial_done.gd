class_name TutorialDone
extends CenterCard
## The card at the end of a tutorial lesson: what the lesson taught, and above the button the keys
## no HUD button shows. Its button saves the lesson as done and goes back to the lesson board.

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


## The first time the required lesson is done, a dialog says the training room is now open and
## asks: back to the lobby, or on to the other lessons.
func _on_closed() -> void:
	if not _service.lesson().get("required", false) or RunLoader.training_unlocked():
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
	RunLoader.lesson_to_lobby = to_lobby
	_service.finish()


func _on_step_changed(step: StringName) -> void:
	if step == TutorialService.DONE:
		var id := String(_service.lesson().id)
		%Title.text = tr(&"tutorial.done.title")
		%Body.text = UiFormat.tr_fmt(&"tutorial.done.body_lesson", {"lesson": tr("tutorial.lesson.%s.title" % id),
			"learned": tr("tutorial.lesson.%s.done" % id)})
		%GoButton.text = tr(&"tutorial.done.go_board")
		open()
