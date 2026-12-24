class_name CoopLobby
extends MarginContainer
## The way into a co-op run: the public rooms with a button to go in, a room of one's own (public or private), and
## the code of a private one. A guest gives a name; a player who is signed in goes by the account's. The list looks again every few seconds while it is open. It only finds a place; the
## fight itself is CoopClient's.

## A place in a room: what CoopRooms says of it, {ticket, code, name, public}.
signal place_found(place: Dictionary)
signal closed

const ROW_SCENE := preload("res://ui/screens/coop_room_row.tscn")
const ERRORS := {
	&"OFFLINE": &"coop.err_offline", &"LOGIN": &"coop.err_login", &"VERSION": &"coop.other_version", &"FULL": &"coop.full",
	&"CODE": &"coop.wrong_code", &"GONE": &"coop.room_gone", &"BUSY": &"coop.err_busy", &"SLOW": &"coop.err_slow",
	&"ELSEWHERE": &"coop.err_elsewhere",
}
const CODE_LENGTH := 6

@export var rooms: CoopRooms

@onready var _message: Label = %Message
@onready var _empty: Label = %Empty
@onready var _rows: VBoxContainer = %Rows
@onready var _create: Button = %Create
@onready var _by_code: Button = %ByCode
@onready var _back: Button = %Back
@onready var _name_row: Control = %NameRow
@onready var _name: LineEdit = %PlayerName
@onready var _shade: Control = %Shade
@onready var _behind: Control = %Margin
@onready var _create_box: Control = %CreateBox
@onready var _public: Button = %Public
@onready var _private: Button = %Private
@onready var _code_box: Control = %CodeBox
@onready var _code: LineEdit = %Code
@onready var _code_go: Button = %CodeGo
@onready var _code_error: Label = %CodeError

## Kept while the game runs, so nobody types it before every run.
static var _last_name := ""

var _by_id: Dictionary[StringName, CoopRoomRow] = {}
var _list_in := 0.0
var _listing := false
## A call for a place is out: nothing else can be pressed.
var _asking := false
var _heard := false
var _knows_accounts := false
var _same_version := true
var _has_room_left := true
var _last_rooms: Array = []
var _web_fields: WebTextFields


func _ready() -> void:
	_create.pressed.connect(_open_box.bind(_create_box, _public))
	_by_code.pressed.connect(_open_box.bind(_code_box, _code))
	_name.text = _last_name if _last_name != "" or not AuthService.is_signed_in() else AuthService.display_name
	_name.placeholder_text = tr(&"coop.default_name")
	_name.text_changed.connect(func(text: String) -> void: _last_name = text)
	_back.pressed.connect(func() -> void: closed.emit())
	_public.pressed.connect(_ask.bind(func() -> Dictionary: return await rooms.open(true, _player_name()), &"coop.opening"))
	_private.pressed.connect(_ask.bind(func() -> Dictionary: return await rooms.open(false, _player_name()), &"coop.opening"))
	%CreateCancel.pressed.connect(close_box)
	%CodeCancel.pressed.connect(close_box)
	_code_go.pressed.connect(_go_by_code)
	_code.text_submitted.connect(_go_by_code.unbind(1))
	_code.text_changed.connect(_on_code_typed)
	AuthService.session_changed.connect(_refresh.unbind(1))
	visibility_changed.connect(_on_shown)
	if WebTextFields.wanted():
		_web_fields = WebTextFields.new()
		add_child(_web_fields)
		_web_fields.watch([_name, _code])
	_shade.hide()
	_say("")
	_refresh()
	_on_shown()


func _on_shown() -> void:
	if not is_visible_in_tree():
		return
	_list_in = 0.0
	close_box()
	_create.grab_focus(true)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _asking or _listing:
		return
	_list_in -= delta
	if _list_in <= 0.0:
		_look()


func _look() -> void:
	_listing = true
	var answer := await rooms.list()
	_listing = false
	_list_in = GameConfig.coop_list_every
	if not is_inside_tree():
		return
	_heard = answer["ok"]
	if _heard:
		var data: Dictionary = answer["data"]
		_knows_accounts = bool(data.get("accounts", false))
		_same_version = int(data.get("version", 0)) == CoopProtocol.VERSION
		_has_room_left = int(data.get("free", 0)) > 0
		_last_rooms = data["rooms"].filter(func(room: Variant) -> bool: return room is Dictionary) if data.get("rooms") is Array else []
	else:
		_last_rooms = []
	_refresh()


## Rows stay where they are while their room lives, so none moves away under a click; new ones come last.
func _refresh() -> void:
	var seen := {}
	for room: Dictionary in _last_rooms:
		var id := StringName(str(room.get("id", "")))
		seen[id] = true
		if not _by_id.has(id):
			var row := ROW_SCENE.instantiate() as CoopRoomRow
			_rows.add_child(row)
			row.chosen.connect(func(which: StringName) -> void:
				_ask(func() -> Dictionary: return await rooms.join(which, _player_name()), &"coop.connecting"))
			_by_id[id] = row
		_by_id[id].show_room(room, rooms.ping, can_play())
	for id: StringName in _by_id.keys():
		if not seen.has(id):
			var had_focus := _by_id[id].is_ancestor_of(get_viewport().gui_get_focus_owner()) if get_viewport().gui_get_focus_owner() != null else false
			_by_id[id].queue_free()
			_by_id.erase(id)
			if had_focus:
				_create.grab_focus()
	_empty.visible = _by_id.is_empty()
	_empty.text = tr(&"coop.no_rooms" if _heard and _same_version else (&"coop.other_version" if _heard else (&"coop.err_offline" if _list_in > 0.0 else &"coop.looking")))
	_create.disabled = not can_play() or not _has_room_left
	_create.text = tr(&"coop.create" if _has_room_left or not _heard else &"coop.create_busy")
	_by_code.disabled = not can_play()
	_public.disabled = _asking
	_private.disabled = _asking
	%CreateCancel.disabled = _asking
	%CodeCancel.disabled = _asking
	_code_go.disabled = _asking or _code.text.length() < CODE_LENGTH
	_name_row.visible = not (_knows_accounts and rooms.uses_account())


## Whether this player could go into a room now.
func can_play() -> bool:
	return _heard and _same_version and not _asking


func _player_name() -> String:
	return _name.text.strip_edges() if _name.text.strip_edges() != "" else tr(&"coop.default_name")


func _ask(call: Callable, wait_text: StringName) -> void:
	if not can_play():
		return
	_asking = true
	_say(tr(wait_text))
	_refresh()
	var answer: Dictionary = await call.call()
	_asking = false
	if not is_inside_tree():
		return
	if answer["ok"]:
		_say("")
		place_found.emit(answer["data"])
	else:
		_say(tr(ERRORS.get(answer["error"], &"coop.err_offline")))
		_list_in = 0.0
	_refresh()


## Why the last run ended, or what went wrong on the way in.
func say(text: String) -> void:
	_say(text)


func _say(text: String) -> void:
	_message.text = text
	_code_error.text = text
	%CreateError.text = text


#region The two boxes
func _open_box(box: Control, first: Control) -> void:
	if not can_play():
		return
	_say("")
	_create_box.visible = box == _create_box
	_code_box.visible = box == _code_box
	_shade.show()
	# The keys stay in the box.
	_behind.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	if first is LineEdit and _web_fields == null:
		(first as LineEdit).edit()
	elif not first is LineEdit:
		first.grab_focus()


func close_box() -> void:
	if not _shade.visible or _asking:
		return
	var from := _create if _create_box.visible else _by_code
	_shade.hide()
	_behind.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	from.grab_focus()


## Esc: closes the open box first. False when there is nothing left to close here.
func go_back() -> bool:
	if _shade.visible:
		close_box()
		return true
	return false


## Capitals and digits only, however it was typed or pasted.
func _on_code_typed(text: String) -> void:
	var clean := clean_code(text)
	if clean != text:
		var caret := _code.caret_column
		_code.text = clean
		_code.caret_column = mini(caret, clean.length())
	_refresh()


static func clean_code(text: String) -> String:
	var clean := ""
	for letter in text.to_upper():
		if (letter >= "A" and letter <= "Z") or (letter >= "0" and letter <= "9"):
			clean += letter
	return clean.left(CODE_LENGTH)


func _go_by_code() -> void:
	if _code.text.length() == CODE_LENGTH:
		_ask(func() -> Dictionary: return await rooms.join_by_code(_code.text, _player_name()), &"coop.connecting")
#endregion
