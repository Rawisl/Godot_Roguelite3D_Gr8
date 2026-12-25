class_name CoopRoomRow
extends PanelContainer
## One public room in the list of CoopLobby: whose it is, how many are in, how its run stands, the ping, and the
## button that goes in.

signal chosen(room_id: StringName)

@onready var _name: Label = %RoomName
@onready var _players: Label = %Players
@onready var _run: Label = %RunState
@onready var _ping: Label = %Ping
@onready var _enter: Button = %Enter

var room_id := &""


func _ready() -> void:
	_enter.pressed.connect(func() -> void: chosen.emit(room_id))


## room: a row of CoopRooms.list(). can_enter is false while a call is out or for a player who cannot join at all.
func show_room(room: Dictionary, ping: float, can_enter: bool) -> void:
	room_id = StringName(str(room.get("id", "")))
	var players := int(room.get("players", 0))
	var places := int(room.get("places", CoopServer.PLAYERS_MAX))
	var is_full := players >= places
	_name.text = UiFormat.tr_fmt(&"coop.room_of_guest" if room.get("guest", false) else &"coop.room_of", {"name": str(room.get("name", "?"))})
	_players.text = "%d/%d" % [players, places]
	tooltip_text = CoopMaps.name_of(StringName(str(room.get("map", ""))))
	_name.text += "  ·  " + tooltip_text
	_run.text = UiFormat.tr_fmt(&"coop.room_wave", {"wave": int(room.get("wave", 1))}) if room.get("started", false) else tr(&"coop.room_waits")
	_ping.text = "%d ms" % roundi(ping * 1000.0) if ping >= 0.0 else "-"
	_enter.text = tr(&"coop.room_full" if is_full else &"coop.room_enter")
	_enter.disabled = is_full or not can_enter
	modulate.a = 0.55 if is_full else 1.0


func can_enter() -> bool:
	return not _enter.disabled


func focus_button() -> void:
	_enter.grab_focus()
