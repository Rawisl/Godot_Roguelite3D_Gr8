class_name CoopHud
extends CanvasLayer
## What co-op adds to the screen: the way into a room, the other players' names, HP and calls, an arrow to each who
## is off screen, and the line's delay. Nothing of it stays once the run is over or left.

const EDGE := 60.0
const TAVERN := "res://levels/coop/tavern/coop_tavern.tscn"
const CALLS: Array[String] = ["coop.call_here", "coop.call_help", "coop.call_wall"]

@export var client: CoopClient
## Physical keys of the three calls, in the order of CALLS.
@export var call_keys: Array[Key] = [KEY_F1, KEY_F2, KEY_F3]
## Seconds a call or the name of a skill stays over a player, and between two calls of one's own.
@export var call_time := 3.0
@export var cast_time := 1.2
@export var call_rest := 1.5
@export var calm_color := Color(1.0, 1.0, 1.0)
@export var call_color := Color(1.0, 0.85, 0.3)

## Slot -> {text, left, is_call}: what stands over that player now.
var _said: Dictionary[int, Dictionary] = {}
## Slot -> the arrow at the edge of the screen; copies of the one in the scene.
var _arrows: Dictionary[int, Label] = {}
var _rest_left := 0.0
## This player is setting up a room of their own.
var _is_creating := false
var _listening_to: CoopGuestRun = null
## Where the party stands before its run; there only while this player is in a room.
var _tavern: CoopTavern = null

@onready var _lobby: CoopLobby = %Lobby
@onready var _waiting: CoopWaitingRoom = %WaitingRoom
@onready var _status: Label = %Status
@onready var _notice: Label = %Notice
@onready var _arrow: Label = %AllyArrow


func _enter_tree() -> void:
	# Before the lobby is ready.
	(%Lobby as CoopLobby).rooms = client.rooms


func _ready() -> void:
	_lobby.place_found.connect(client.enter)
	_lobby.closed.connect(client.to_menu)
	_lobby.create_wanted.connect(_set_creating.bind(true))
	_lobby.said.connect(_waiting.say)
	_waiting.create_wanted.connect(_lobby.open_room)
	_waiting.setup_closed.connect(_set_creating.bind(false))
	_waiting.begin_wanted.connect(client.begin)
	_waiting.leave_wanted.connect(client.leave)
	client.entering.connect(_waiting.show_entering)
	client.covered.connect(_close_tavern)
	client.state_changed.connect(_refresh)
	_refresh()


func _set_creating(is_creating: bool) -> void:
	_is_creating = is_creating
	if is_creating:
		_waiting.show_setup()
	_refresh()


## Closes the page of a new room or a box of the lobby; false when none was open.
func close_box() -> bool:
	if _is_creating:
		_set_creating(false)
		return true
	return _lobby.go_back()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or client.run == null or client.state != CoopClient.State.PLAYING or _rest_left > 0.0:
		return
	var which := call_keys.find(key.physical_keycode)
	if which >= 0:
		_rest_left = call_rest
		CoopMode.ask(CoopProtocol.Ask.CALL, which)
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	visible = client.state != CoopClient.State.OVER
	if not visible:
		return
	var inside := client.state in [CoopClient.State.PLAYING, CoopClient.State.BROKEN]
	var waits := client.is_in_room()
	if waits or inside or client.state == CoopClient.State.LOST:
		_is_creating = false
	_lobby.visible = not inside and not waits and not _is_creating
	_waiting.visible = waits or _is_creating
	if waits and client.run == null:
		_open_tavern()
		_show_room()
	else:
		_close_tavern()
	_status.visible = inside
	_notice.visible = inside
	match client.state:
		CoopClient.State.CONNECTING: _lobby.say(tr("coop.connecting"))
		CoopClient.State.LOST: _lobby.say(client.problem)
		CoopClient.State.IDLE: _lobby.say("")
	if client.run != _listening_to:
		_listening_to = client.run
		if client.run != null:
			client.run.ally_called.connect(func(from: int, which: int) -> void: _say(from, tr(CALLS[which]), call_time, true))
			client.run.ally_cast.connect(func(from: int, skill_id: StringName, _level: int, _high: bool) -> void:
				_say(from, tr("skill.%s.name" % skill_id), cast_time, false))


## The run is about to begin: the party leaves the tavern. Comes back on a white screen, or when the room is gone.
func play_departure() -> void:
	if _tavern == null or _tavern.is_departing():
		return
	_waiting.fade_out()
	_tavern.depart()
	await _tavern.departed


func _open_tavern() -> void:
	if _tavern != null:
		return
	_tavern = (load(TAVERN) as PackedScene).instantiate() as CoopTavern
	client.add_child(_tavern)
	_waiting.tavern = _tavern


## At once: its lamps and its sky are not for the run.
func _close_tavern() -> void:
	if _tavern == null:
		return
	_waiting.tavern = null
	var tavern := _tavern
	_tavern = null
	tavern.free()


## Who has a place is shown at once, in their own colour, before the server has named them (CoopClient).
func _show_room() -> void:
	var party := client.party_shown()
	var mine := client.slot_shown()
	var owner := client.owner_shown()
	_waiting.show_room(party, mine, owner, client.place, client.map)
	if client.state == CoopClient.State.WAITING:
		_waiting.show_loads(client.loads(), client.server_load, client.is_all_loaded(), client.pings())
	else:
		_waiting.show_loads({mine: client.loader.share()}, 0.0, false)
	# Without the service nobody is known yet right after the welcome.
	if not party.is_empty():
		_tavern.show_party(party, owner)


func _say(from: int, text: String, seconds: float, is_call: bool) -> void:
	# The name of a skill does not push a call away.
	if _said.has(from) and _said[from]["is_call"] and not is_call:
		return
	_said[from] = {"text": text, "left": seconds, "is_call": is_call}


func _process(delta: float) -> void:
	for arrow: Label in _arrows.values():
		arrow.hide()
	for from: int in _said.keys():
		_said[from]["left"] -= delta
		if _said[from]["left"] <= 0.0:
			_said.erase(from)
	_rest_left = maxf(0.0, _rest_left - delta)
	if client.state == CoopClient.State.BROKEN:
		_notice.text = tr("coop.reconnecting")
		return
	if client.state != CoopClient.State.PLAYING or client.commander == null:
		return
	_notice.text = _notice_text()
	var lines := PackedStringArray()
	if client.run == null:
		lines.append_array(_practice_lines())
	for slot: int in client.allies:
		var ally := client.allies[slot]
		var how := tr("coop.ally_down") if ally.is_dead else (tr("coop.ally_away") if ally.is_away else "%d/%d" % [ally.hp, ally.max_hp])
		lines.append("%s  %s" % [client.names.get(ally.slot, "?"), how])
		var saying: Dictionary = _said.get(slot, {"text": "", "is_call": false})
		ally.say(saying["text"], call_color if saying["is_call"] else calm_color)
		_point_at(ally, saying["is_call"])
	if client.allies.is_empty():
		lines.append(tr("coop.alone"))
		if not client.place.is_empty():
			lines.append(tr("coop.code_is").format({"code": client.place["code"]}))
	lines.append(tr("coop.line").format({"ping": roundi(client.clock.rtt * 1000.0)}))
	_status.text = "\n".join(lines)


func _practice_lines() -> PackedStringArray:
	var health: HealthComponent = client.commander.get(&"health")
	var lines := PackedStringArray(["%s  %d/%d" % [client.player_name, health.hp, health.max_hp]])
	var revive := client.commander.get(&"revive_state") as CommanderRevive
	if revive != null and revive.counting:
		lines.append(tr("coop.revive_in").format({"seconds": ceili(revive.countdown_left)}))
	return lines


## Who the first wave still waits for; the wave button counts the votes of the later ones.
func _notice_text() -> String:
	if client.run == null or client.run.world.is_empty() or client.run.world["started"] or client.names.size() < 2:
		return ""
	var ready: Array = client.run.world["ready"]
	return tr("coop.wait_ally") if ready.has(client.slot) else tr("coop.press_start")


func _point_at(ally: CoopAlly, calls: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or ally.is_away:
		return
	var size := get_viewport().get_visible_rect().size
	var middle := size * 0.5
	var spot := ally.global_position + Vector3.UP
	var way: Vector2
	# A point behind a perspective camera projects mirrored, and one level with it not at all.
	if camera.is_position_behind(spot):
		# Always the lower half: a camera looking up sees what is behind it above its own level.
		var seen := camera.to_local(spot)
		way = Vector2(seen.x, absf(seen.y)).normalized()
		if way == Vector2.ZERO:
			way = Vector2.DOWN
	else:
		var at := camera.unproject_position(spot)
		if Rect2(Vector2.ZERO, size).has_point(at):
			return
		way = (at - middle).normalized()
	if not _arrows.has(ally.slot):
		_arrows[ally.slot] = _arrow.duplicate() as Label
		add_child(_arrows[ally.slot])
	var arrow := _arrows[ally.slot]
	var room := middle - Vector2.ONE * EDGE
	var reach := minf(room.x / maxf(absf(way.x), 0.001), room.y / maxf(absf(way.y), 0.001))
	arrow.show()
	arrow.modulate = call_color if calls else CoopPlayerCard.fur_of(ally.slot)
	arrow.rotation = way.angle()
	arrow.pivot_offset = arrow.size * 0.5
	arrow.position = middle + way * reach - arrow.size * 0.5
