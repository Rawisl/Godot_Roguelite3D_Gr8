class_name CenterCard
extends Control
## A card in the middle of the screen over a dim backdrop that pauses the run while it is up
## (TimeManager.REASON_GUIDE, like the guide pages). Its button, Enter or Esc closes it; closed
## is sent after the pause is released. HazardIntro and TutorialDone show their own content.

signal closed

@onready var _button: Button = %GoButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_button.focus_mode = Control.FOCUS_ALL
	_button.pressed.connect(close)


func open() -> void:
	if visible:
		return
	show()
	TimeManager.request_pause(TimeManager.REASON_GUIDE)
	_button.grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	hide()
	TimeManager.release_pause(TimeManager.REASON_GUIDE)
	closed.emit()


## Runs before the pause menu's key, so Esc closes the card instead of opening the menu over it.
func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		close()
