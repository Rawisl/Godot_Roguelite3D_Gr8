class_name CoopTransport
extends Node
## Carries co-op packets over WebSocket. The rest of the game only sees packets come and go, so another
## carrier (WebRTC) can take its place later. It sends raw packets, never RPCs, and never decodes objects.
## For tests it can add delay, and stalls like the ones a lost packet causes on TCP: everything behind
## the lost packet waits for it.

signal peer_joined(peer: int)
signal peer_left(peer: int)
signal packet_received(peer: int, bytes: PackedByteArray)
## The client side only: connected to the server, or not able to.
signal opened
signal closed

const SERVER := 1
const IN_BUFFER := 1 << 18
const OUT_BUFFER := 1 << 18
## A slow machine may load for seconds between two polls, longer than the 3 s the engine gives by default.
const HANDSHAKE_TIME := 12.0

## Seconds added each way.
var fake_delay := 0.0
## Share of packets lost each way; a lost one arrives after RESEND_TIME more, and holds back the rest.
var fake_loss := 0.0
const RESEND_TIME := 0.2

var bytes_in := 0
var bytes_out := 0
var _peer: WebSocketMultiplayerPeer
var _is_server := false
var _was_open := false
## Server side: who is connected now.
var _here: Dictionary[int, bool] = {}
## Held packets, oldest first: {due, peer, bytes}.
var _held_out: Array[Dictionary] = []
var _held_in: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func host(port: int, address := "*") -> Error:
	_is_server = true
	_peer = _new_peer()
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(func(id: int) -> void:
		_here.erase(id)
		peer_left.emit(id))
	return _peer.create_server(port, address)


func join(url: String) -> Error:
	_is_server = false
	_peer = _new_peer()
	return _peer.create_client(url)


func close() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	_held_in.clear()
	_held_out.clear()
	_here.clear()
	_was_open = false


func is_open() -> bool:
	return _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func kick(peer: int) -> void:
	if _peer != null and _here.has(peer):
		_peer.disconnect_peer(peer)


func send(peer: int, bytes: PackedByteArray) -> void:
	bytes_out += bytes.size()
	if fake_delay > 0.0 or fake_loss > 0.0:
		_hold(_held_out, peer, bytes)
	else:
		_put(peer, bytes)


## Bytes waiting to leave for this peer: they pile up when its line is blocked.
func backlog(peer: int) -> int:
	var socket := _socket(peer)
	return socket.get_current_outbound_buffered_amount() if socket != null else 0


func _new_peer() -> WebSocketMultiplayerPeer:
	var peer := WebSocketMultiplayerPeer.new()
	peer.inbound_buffer_size = IN_BUFFER
	peer.outbound_buffer_size = OUT_BUFFER
	peer.handshake_timeout = HANDSHAKE_TIME
	return peer


func _socket(peer: int) -> WebSocketPeer:
	return _peer.get_peer(peer) if is_open() and (not _is_server or _here.has(peer)) else null


func _on_peer_connected(id: int) -> void:
	_here[id] = true
	var socket := _socket(id)
	if socket != null and not OS.has_feature("web"):
		socket.set_no_delay(true)
	peer_joined.emit(id)


## Called as often as frames allow, so packets do not wait for a physics tick.
func _process(_delta: float) -> void:
	poll()


func poll() -> void:
	if _peer == null:
		return
	_peer.poll()
	if _is_server == false:
		var open := is_open()
		if open and not _was_open:
			_was_open = true
			opened.emit()
		elif not open and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			close()
			closed.emit()
			return
	while _peer != null and _peer.get_available_packet_count() > 0:
		var from := _peer.get_packet_peer()
		var bytes := _peer.get_packet()
		bytes_in += bytes.size()
		if fake_delay > 0.0 or fake_loss > 0.0:
			_hold(_held_in, from, bytes)
		else:
			packet_received.emit(from, bytes)
	for due in _take_due(_held_out):
		_put(due["peer"], due["bytes"])
	for due in _take_due(_held_in):
		packet_received.emit(due["peer"], due["bytes"])


func _put(peer: int, bytes: PackedByteArray) -> void:
	var socket := _socket(peer)
	if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_peer.set_target_peer(peer)
	_peer.put_packet(bytes)


func _hold(queue: Array[Dictionary], peer: int, bytes: PackedByteArray) -> void:
	var due := CoopClock.real_now() + fake_delay
	if fake_loss > 0.0 and _rng.randf() < fake_loss:
		due += RESEND_TIME
	if not queue.is_empty():
		due = maxf(due, queue[-1]["due"])
	queue.append({"due": due, "peer": peer, "bytes": bytes})


func _take_due(queue: Array[Dictionary]) -> Array[Dictionary]:
	var now := CoopClock.real_now()
	var due: Array[Dictionary] = []
	while not queue.is_empty() and queue[0]["due"] <= now:
		due.append(queue.pop_front())
	return due
