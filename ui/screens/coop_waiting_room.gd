class_name CoopWaitingRoom
extends MarginContainer
## The page of a room before its run, the map on the right of it all the time. While the room is set up the left side
## picks the map and who may come in; once it is open the party takes that place: who is in, the code for whoever is
## still to come, how much of the map each has loaded, and the way out. The owner of the room starts the run for
## everybody once all of them and the server have it; the others wait for that. The owner may start alone, others can
## still come in later.

signal create_wanted(map: StringName, is_public: bool)
## Back out of a room that has not been opened yet.
signal setup_closed
signal begin_wanted
signal leave_wanted

## The list of maps when it is open.
@export var popup_panel: StyleBox
@export var popup_hover: StyleBox

@onready var _setup: Control = %Setup
@onready var _party: Control = %Party
@onready var _map_pick: OptionButton = %MapPick
@onready var _public: Button = %Public
@onready var _private: Button = %Private
@onready var _who_note: Label = %WhoNote
@onready var _message: Label = %SetupMessage
@onready var _picture: TextureRect = %MapPicture
@onready var _map_name: Label = %MapName
@onready var _map_note: Label = %MapNote
@onready var _title: Label = %RoomTitle
@onready var _code_row: Control = %CodeRow
@onready var _code: Label = %RoomCode
@onready var _copy: Button = %Copy
@onready var _hint: Label = %Hint
@onready var _server_bar: CoopLoadBar = %ServerLoad
@onready var _begin: Button = %Begin
@onready var _leave: Button = %Leave
@onready var _cards: Array[CoopPlayerCard] = [%Card1, %Card2, %Card3, %Card4, %Card5]

## Kept while the game runs, so the same map is offered again after a run.
static var _last_map := 0

var _is_entering := false
var _is_opening := false


func _ready() -> void:
	for map in CoopMaps.ALL:
		_map_pick.add_item(CoopMaps.name_of(map))
	_map_pick.select(_last_map)
	_map_pick.item_selected.connect(_on_map_picked)
	var list := _map_pick.get_popup()
	list.add_theme_font_size_override(&"font_size", _map_pick.get_theme_font_size(&"font_size"))
	list.add_theme_constant_override(&"v_separation", 16)
	list.add_theme_stylebox_override(&"panel", popup_panel)
	list.add_theme_stylebox_override(&"hover", popup_hover)
	_public.pressed.connect(_refresh_setup)
	_private.pressed.connect(_refresh_setup)
	_begin.pressed.connect(_on_begin)
	_leave.pressed.connect(_on_leave)
	_copy.pressed.connect(_copy_code)
	visibility_changed.connect(_on_shown)


func _on_shown() -> void:
	if not is_visible_in_tree():
		return
	_is_entering = false
	_copy.text = tr(&"coop.copy")
	if is_setting_up():
		_map_pick.grab_focus(true)
	else:
		(_begin if _begin.visible else _leave).grab_focus(true)


func is_setting_up() -> bool:
	return _setup.visible


#region Setting a room up
## A room that is not open yet.
func show_setup() -> void:
	_setup.show()
	_party.hide()
	say("", false)
	_on_map_picked(_map_pick.selected)


## What the lobby says of the call for a room.
func say(text: String, is_asking: bool) -> void:
	_message.text = text
	_is_opening = is_asking
	if is_setting_up():
		_refresh_setup()


func _refresh_setup() -> void:
	_who_note.text = tr(&"coop.public_note" if _public.button_pressed else &"coop.private_note")
	_begin.show()
	_begin.text = tr(&"coop.create")
	_leave.text = tr(&"menu.back")
	for button: Button in [_begin, _leave, _map_pick, _public, _private]:
		button.disabled = _is_opening


func _on_map_picked(index: int) -> void:
	_last_map = index
	_show_map(CoopMaps.ALL[index])
	_refresh_setup()


func _show_map(map: StringName) -> void:
	_picture.texture = CoopMaps.picture_of(map)
	_map_name.text = CoopMaps.name_of(map)
	_map_note.text = tr("coop.map_note.%s" % map)
#endregion


func _on_begin() -> void:
	if is_setting_up():
		create_wanted.emit(CoopMaps.ALL[_map_pick.selected], _public.button_pressed)
	else:
		begin_wanted.emit()


func _on_leave() -> void:
	if is_setting_up():
		setup_closed.emit()
	else:
		leave_wanted.emit()


func _copy_code() -> void:
	DisplayServer.clipboard_set(_code.text)
	_copy.text = tr(&"coop.copied")


## names: slot -> name of everybody here. place: what the room service gave out, empty without one.
func show_room(names: Dictionary, my_slot: int, owner_slot: int, place: Dictionary, map: StringName) -> void:
	_setup.hide()
	_party.show()
	_show_map(map)
	var is_owner := my_slot == owner_slot
	var owner_name := str(names.get(owner_slot, place.get("owner", "?")))
	_title.text = UiFormat.tr_fmt(&"coop.room_of", {"name": owner_name})
	_code_row.visible = not place.is_empty()
	_code.text = str(place.get("code", ""))
	for slot in _cards.size():
		_cards[slot].show_player(slot, str(names.get(slot, "")), slot == owner_slot)
	_begin.text = tr(&"coop.begin")
	_leave.text = tr(&"coop.leave_room")
	_begin.visible = is_owner
	_leave.disabled = _is_entering
	if _is_entering:
		_hint.text = tr(&"coop.entering")
	elif not is_owner:
		_hint.text = UiFormat.tr_fmt(&"coop.wait_owner", {"name": owner_name})
	elif names.size() > 1:
		_hint.text = UiFormat.tr_fmt(&"coop.can_begin", {"here": names.size(), "places": _cards.size()})
	else:
		_hint.text = tr(&"coop.wait_others")


## loads: slot -> how much of the map that player has, 0 to 1; server_load is 0 while the server still starts.
## Follows show_room.
func show_loads(loads: Dictionary, server_load: float, is_ready: bool) -> void:
	for slot in _cards.size():
		_cards[slot].show_load(loads.get(slot, 0.0))
	_server_bar.show_share(server_load, &"coop.server_starts")
	_begin.disabled = _is_entering or not is_ready
	if not is_ready and not _is_entering:
		_hint.text = tr(&"coop.wait_loads")


## The run is being built: the screen stands still for some seconds.
func show_entering() -> void:
	_is_entering = true
	_begin.disabled = true
	_leave.disabled = true
	_hint.text = tr(&"coop.entering")
