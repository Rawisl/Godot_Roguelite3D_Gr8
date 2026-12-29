class_name SmithyUnlockedDialog
extends Control
## Shown once in the menu after the campaign was won: the smithy of the fortress is open from now on, because the swords
## of the other maps wear out. In the same wood as the training room's news, with one button.

var _done := false

@onready var _ok: StallButton = %Ok


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ok.show_offer(tr(&"dialog.ok"), null, -1, true)
	_ok.focus_mode = Control.FOCUS_ALL
	_ok.pressed.connect(cancel)
	_ok.grab_focus.call_deferred()


## Esc on the dialog layer (ScreenManager.close_top_dialog).
func cancel() -> void:
	if _done:
		return
	_done = true
	queue_free()
