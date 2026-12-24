class_name CoopWaitingRoom
extends MarginContainer
## The room before its run: who is in, the code for whoever is still to come, and the way out. The owner of the room
## starts the run for everybody; the others wait for that. The owner may start alone, a second player can still
## come in later.

signal begin_wanted
signal leave_wanted

@onready var _title: Label = %RoomTitle
@onready var _code_row: Control = %CodeRow
@onready var _code: Label = %RoomCode
@onready var _copy: Button = %Copy
@onready var _hint: Label = %Hint
@onready var _begin: Button = %Begin
@onready var _leave: Button = %Leave
@onready var _cards: Array[CoopPlayerCard] = [%Card1, %Card2]

var _is_entering := false


func _ready() -> void:
	_begin.pressed.connect(func() -> void: begin_wanted.emit())
	_leave.pressed.connect(func() -> void: leave_wanted.emit())
	_copy.pressed.connect(_copy_code)
	visibility_changed.connect(_on_shown)


func _on_shown() -> void:
	if not is_visible_in_tree():
		return
	_is_entering = false
	_copy.text = tr(&"coop.copy")
	(_begin if _begin.visible else _leave).grab_focus(true)


func _copy_code() -> void:
	DisplayServer.clipboard_set(_code.text)
	_copy.text = tr(&"coop.copied")


## names: slot -> name of everybody here. place: what the room service gave out, empty without one.
func show_room(names: Dictionary, my_slot: int, owner_slot: int, place: Dictionary) -> void:
	var is_owner := my_slot == owner_slot
	var owner_name := str(names.get(owner_slot, "?"))
	_title.text = UiFormat.tr_fmt(&"coop.room_of", {"name": owner_name})
	_code_row.visible = not place.is_empty()
	_code.text = str(place.get("code", ""))
	for slot in _cards.size():
		_cards[slot].show_player(slot, str(names.get(slot, "")), slot == owner_slot, slot == my_slot)
	_begin.visible = is_owner
	_begin.disabled = _is_entering
	_leave.disabled = _is_entering
	if _is_entering:
		_hint.text = tr(&"coop.entering")
	elif not is_owner:
		_hint.text = UiFormat.tr_fmt(&"coop.wait_owner", {"name": owner_name})
	else:
		_hint.text = tr(&"coop.can_begin" if names.size() > 1 else &"coop.wait_others")


## The run is being built: the screen stands still for some seconds.
func show_entering() -> void:
	_is_entering = true
	_begin.disabled = true
	_leave.disabled = true
	_hint.text = tr(&"coop.entering")
