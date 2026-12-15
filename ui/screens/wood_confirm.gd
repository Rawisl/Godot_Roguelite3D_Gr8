class_name WoodConfirm
extends Control
## A yes-or-no question in the wood of the forge and shop panels: the head band with a crest and the
## title, the message, and two yellow stall buttons. Esc leaves without an answer. Frees itself once closed.
## Open it with ScreenManager.open_dialog after setup.

signal confirmed
signal cancelled
## Closed with Esc: neither button was pressed.
signal dismissed

var _done := false

@onready var _no: StallButton = %No
@onready var _yes: StallButton = %Yes


## Texts by locale key or as written; crest replaces the crest's icon when given.
func setup(title: String, message: String, yes_text: String, no_text: String, crest: Texture2D = null) -> void:
	if not is_node_ready():
		await ready
	%Title.text = tr(title)
	%Message.text = tr(message)
	if crest != null:
		%CrestIcon.texture = crest
	_yes.show_offer(tr(yes_text), null, -1, true)
	_no.show_offer(tr(no_text), null, -1, true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for button: Button in [_no, _yes]:
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_entered.connect(button.grab_focus)
	_yes.pressed.connect(_answer.bind(true))
	_no.pressed.connect(_answer.bind(false))
	_yes.grab_focus.call_deferred()


## Puts the focus on the no button, for a question whose safe answer is no.
func focus_no() -> void:
	_no.grab_focus.call_deferred()


## Esc on the dialog layer (ScreenManager.close_top_dialog).
func cancel() -> void:
	if _done:
		return
	_done = true
	dismissed.emit()
	queue_free()


func _answer(yes: bool) -> void:
	if _done:
		return
	_done = true
	if yes:
		confirmed.emit()
	else:
		cancelled.emit()
	queue_free()
