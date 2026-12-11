class_name TrainingUnlockedDialog
extends Control
## Shown once, when the first tutorial is played to its end: the training room is open now. In the
## wood of the forge and shop panels: the head band with a crest and the title, the news, and the
## two yellow stall buttons, back to the lobby or on into the real run. Esc picks the lobby.

signal chosen(to_lobby: bool)

var _done := false

@onready var _lobby: StallButton = %Lobby
@onready var _explore: StallButton = %Explore


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_lobby.show_offer(tr(&"training.unlocked.lobby"), null, -1, true)
	_explore.show_offer(tr(&"training.unlocked.explore"), null, -1, true)
	# Stall buttons take no focus in the run; here the game is paused and keys must reach them.
	for button: Button in [_lobby, _explore]:
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_entered.connect(button.grab_focus)
	_lobby.pressed.connect(_choose.bind(true))
	_explore.pressed.connect(_choose.bind(false))
	_explore.grab_focus.call_deferred()


## Esc on the dialog layer (ScreenManager.close_top_dialog).
func cancel() -> void:
	_choose(true)


func _choose(to_lobby: bool) -> void:
	if _done:
		return
	_done = true
	chosen.emit(to_lobby)
	queue_free()
