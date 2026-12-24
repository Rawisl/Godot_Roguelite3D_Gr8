class_name CoopHud
extends CanvasLayer
## What co-op adds to the screen: the way into a room, the other player's name, HP and calls, an arrow to them
## when they are off screen, who is ready, the line's delay, and how a run ended.

## The playtest server. Its address changes when the machine is stopped and started again.
const DEFAULT_URL := "ws://13.203.221.30:8770"
const EDGE := 60.0
const CALLS: Array[String] = ["coop.call_here", "coop.call_help", "coop.call_wall"]

@export var client: CoopClient
## Physical keys of the three calls, in the order of CALLS.
@export var call_keys: Array[Key] = [KEY_F1, KEY_F2, KEY_F3]
## Seconds a call or the name of a skill stays over the other player, and between two calls of one's own.
@export var call_time := 3.0
@export var cast_time := 1.2
@export var call_rest := 1.5
@export var calm_color := Color(1.0, 1.0, 1.0)
@export var call_color := Color(1.0, 0.85, 0.3)

var _said := ""
var _said_left := 0.0
var _is_call := false
var _rest_left := 0.0
var _listening_to: CoopGuestRun = null

@onready var _panel: Control = %ConnectPanel
@onready var _address: LineEdit = %Address
@onready var _name: LineEdit = %PlayerName
@onready var _code: LineEdit = %RoomCode
@onready var _delay: SpinBox = %Delay
@onready var _message: Label = %Message
@onready var _button: Button = %ConnectButton
@onready var _back: Button = %BackButton
@onready var _status: Label = %Status
@onready var _notice: Label = %Notice
@onready var _arrow: Label = %AllyArrow


func _ready() -> void:
	_address.text = DEFAULT_URL
	_button.pressed.connect(_on_connect)
	# Enter goes on from the name, and joins from the other two.
	_name.text_submitted.connect(func(_text: String) -> void: _address.edit())
	_address.text_submitted.connect(_on_connect.unbind(1))
	_code.text_submitted.connect(_on_connect.unbind(1))
	client.state_changed.connect(_refresh)
	# Only when it was opened from the menu, not as a scene of its own.
	_back.visible = GameState.current == GameState.AppState.MAIN_MENU
	_back.pressed.connect(_go_back)
	_refresh()
	# Ready to type into without a click.
	if _panel.visible:
		_name.edit.call_deferred()


func _go_back() -> void:
	client.leave()
	ScreenManager.change_scene(GameState.SCENES[GameState.AppState.MAIN_MENU])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and client.state in [CoopClient.State.PLAYING, CoopClient.State.BROKEN]:
		client.leave()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or client.run == null or _rest_left > 0.0:
		return
	var which := call_keys.find(key.physical_keycode)
	if which >= 0:
		_rest_left = call_rest
		CoopMode.ask(CoopProtocol.Ask.CALL, which)
		get_viewport().set_input_as_handled()


func _on_connect() -> void:
	client.player_name = _name.text.strip_edges() if _name.text.strip_edges() != "" else tr("coop.default_name")
	client.room_code = _code.text.strip_edges()
	client.transport.fake_delay = _delay.value / 2000.0
	var url := _address.text.strip_edges()
	if not url.contains("://"):
		url = "ws://" + url
	client.connect_to(url)


func _refresh() -> void:
	var inside := client.state in [CoopClient.State.PLAYING, CoopClient.State.BROKEN]
	_panel.visible = not inside
	_status.visible = inside
	_notice.visible = inside
	_button.disabled = client.state == CoopClient.State.CONNECTING
	match client.state:
		CoopClient.State.CONNECTING: _message.text = tr("coop.connecting")
		CoopClient.State.LOST: _message.text = client.problem
		_: _message.text = ""
	if client.run != _listening_to:
		_listening_to = client.run
		if client.run != null:
			client.run.ally_called.connect(func(which: int) -> void: _say(tr(CALLS[which]), call_time, true))
			client.run.ally_cast.connect(func(skill_id: StringName, _radius: float) -> void:
				_say(tr("skill.%s.name" % skill_id), cast_time, false))


func _say(text: String, seconds: float, is_call: bool) -> void:
	# The name of a skill does not push a call away.
	if _is_call and _said_left > 0.0 and not is_call:
		return
	_said = text
	_said_left = seconds
	_is_call = is_call


func _process(delta: float) -> void:
	_arrow.visible = false
	_said_left = maxf(0.0, _said_left - delta)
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
	var ally := client.ally
	if ally != null:
		var how := tr("coop.ally_down") if ally.is_dead else (tr("coop.ally_away") if ally.is_away else "%d/%d" % [ally.hp, ally.max_hp])
		lines.append("%s  %s" % [client.names.get(ally.slot, "?"), how])
		var saying := _said_left > 0.0
		ally.say(_said if saying else "", call_color if _is_call else calm_color)
		_point_at(ally, saying and _is_call)
	else:
		lines.append(tr("coop.alone"))
	lines.append(tr("coop.line").format({"ping": roundi(client.clock.rtt * 1000.0)}))
	_status.text = "\n".join(lines)


func _practice_lines() -> PackedStringArray:
	var health: HealthComponent = client.commander.get(&"health")
	var lines := PackedStringArray(["%s  %d/%d" % [client.player_name, health.hp, health.max_hp]])
	var revive := client.commander.get(&"revive_state") as CommanderRevive
	if revive != null and revive.counting:
		lines.append(tr("coop.revive_in").format({"seconds": ceili(revive.countdown_left)}))
	return lines


## The end of the run, else who the first wave still waits for.
func _notice_text() -> String:
	if client.problem != "":
		return "%s\n%s" % [client.problem, tr("coop.esc_leaves")]
	if client.run == null or client.run.world.is_empty() or client.run.world["started"] or client.names.size() < 2:
		return ""
	var ready: Array = client.run.world["ready"]
	if ready.has(client.slot):
		return tr("coop.wait_ally")
	return tr("coop.ally_ready") if not ready.is_empty() else tr("coop.press_start")


func _point_at(ally: CoopAlly, calls: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or ally.is_away:
		return
	var size := get_viewport().get_visible_rect().size
	var at := camera.unproject_position(ally.global_position + Vector3.UP)
	if Rect2(Vector2.ZERO, size).has_point(at):
		return
	var middle := size * 0.5
	var way := (at - middle).normalized()
	var room := middle - Vector2.ONE * EDGE
	var reach := minf(room.x / maxf(absf(way.x), 0.001), room.y / maxf(absf(way.y), 0.001))
	_arrow.visible = true
	_arrow.modulate = call_color if calls else calm_color
	_arrow.rotation = way.angle()
	_arrow.pivot_offset = _arrow.size * 0.5
	_arrow.position = middle + way * reach - _arrow.size * 0.5
