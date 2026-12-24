class_name CoopHud
extends CanvasLayer
## Screen of the co-op prototype: where to connect, then both players' HP, the line's delay and an
## arrow to the other player when it is off screen.

const DEFAULT_URL := "ws://127.0.0.1:8770"
const EDGE := 60.0

@export var client: CoopClient

@onready var _panel: Control = %ConnectPanel
@onready var _address: LineEdit = %Address
@onready var _name: LineEdit = %PlayerName
@onready var _delay: SpinBox = %Delay
@onready var _message: Label = %Message
@onready var _button: Button = %ConnectButton
@onready var _status: Label = %Status
@onready var _arrow: Label = %AllyArrow


func _ready() -> void:
	_address.text = DEFAULT_URL
	_button.pressed.connect(_on_connect)
	_address.text_submitted.connect(_on_connect.unbind(1))
	client.state_changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and client.state == CoopClient.State.PLAYING:
		client.leave()
		get_viewport().set_input_as_handled()


func _on_connect() -> void:
	client.player_name = _name.text.strip_edges() if _name.text.strip_edges() != "" else "Cáo"
	client.transport.fake_delay = _delay.value / 2000.0
	var url := _address.text.strip_edges()
	if not url.contains("://"):
		url = "ws://" + url
	client.connect_to(url)


func _refresh() -> void:
	_panel.visible = client.state != CoopClient.State.PLAYING
	_status.visible = client.state == CoopClient.State.PLAYING
	_button.disabled = client.state == CoopClient.State.CONNECTING
	match client.state:
		CoopClient.State.CONNECTING: _message.text = "Đang kết nối..."
		CoopClient.State.LOST: _message.text = client.problem
		_: _message.text = ""


func _process(_delta: float) -> void:
	_arrow.visible = false
	if client.state != CoopClient.State.PLAYING or client.commander == null:
		return
	var health: HealthComponent = client.commander.get(&"health")
	var lines := PackedStringArray()
	lines.append("Bạn (%s): %d/%d máu, hạ %d" % [client.player_name, health.hp, health.max_hp, client.kills.get(client.slot, 0)])
	var revive := client.commander.get(&"revive_state") as CommanderRevive
	if revive != null and revive.counting:
		lines.append("Bạn đã gục, trở lại sau %d giây" % ceili(revive.countdown_left))
	if client.ally != null:
		var ally := client.ally
		var how := "đã gục" if ally.is_dead else ("vắng mặt" if ally.is_away else "%d/%d máu" % [ally.hp, ally.max_hp])
		lines.append("%s: %s, hạ %d" % [client.names.get(ally.slot, "?"), how, client.kills.get(ally.slot, 0)])
		_point_at(ally)
	else:
		lines.append("Chờ người chơi thứ hai")
	lines.append("Ping %d ms, vẽ trễ %d ms, quái %d" % [roundi(client.clock.rtt * 1000.0),
			roundi((client.clock.rtt * 0.5 + client.clock.buffer) * 1000.0), client.units.size()])
	lines.append("Esc: rời trận")
	_status.text = "\n".join(lines)


func _point_at(ally: CoopAlly) -> void:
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
	_arrow.rotation = way.angle()
	_arrow.pivot_offset = _arrow.size * 0.5
	_arrow.position = middle + way * reach - _arrow.size * 0.5
