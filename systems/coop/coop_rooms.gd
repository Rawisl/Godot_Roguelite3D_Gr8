class_name CoopRooms
extends Node
## Talks to the room service (tools/coop_rooms): lists the public rooms, opens one and gets a place in one.
## Every call returns {"ok", "error", "data"}; error is one of the service's codes, or OFFLINE when it cannot be
## reached. A place is a ticket: play_url() of it is the address CoopClient connects to.
##
## One connection stays open between calls, so a call takes one trip and tells the ping.

const LIMIT := 10.0
const OFFLINE := &"OFFLINE"
const LOGIN := &"LOGIN"

## http:// or https://; the fight goes over ws:// or wss:// to match.
var url := ""
## Seconds of a trip there and back, below 0 before the first answer.
var ping := -1.0
## Tells this guest from the others; two games on one machine are two guests.
var player := "%08x%08x" % [randi(), randi()]

var _http := HTTPClient.new()
var _busy := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if url == "":
		url = GameConfig.coop_service_url


## data: {version, accounts, free, rooms: [{id, name, guest, players, places, map, wave, started}]}
func list() -> Dictionary:
	return await _call(HTTPClient.METHOD_GET, "/v1/rooms")


## data of the next three: {ticket, code, name, public, map, owner, mine, open, place, party}. The server of a new
## room is still starting: resume() tells when it is open. place is this player's colour, party who has one:
## [{place, name, in}].
func open(is_public: bool, player_name := "", map: StringName = CoopMaps.ALL[0]) -> Dictionary:
	return await _call_as_player("/v1/rooms", {"public": is_public, "name": player_name, "map": map})


func join(room_id: String, player_name := "") -> Dictionary:
	return await _call_as_player("/v1/join", {"room": room_id, "name": player_name})


func join_by_code(code: String, player_name := "") -> Dictionary:
	return await _call_as_player("/v1/join", {"code": code, "name": player_name})


## Whether the place of a player is still kept: GONE once the room has closed. data: {open, party}
func resume(ticket: String) -> Dictionary:
	return await _call(HTTPClient.METHOD_POST, "/v1/resume", {"ticket": ticket})


## Gives a place up before its player has gone in; a room nobody else has a place in closes at once.
func give_up(ticket: String) -> Dictionary:
	return await _call(HTTPClient.METHOD_POST, "/v1/leave", {"ticket": ticket})


func play_url(ticket: String) -> String:
	return url.replace("https://", "wss://").replace("http://", "ws://") + "/v1/play/" + ticket


## Whether this player goes by the name of their account: signed in, and with a line to the service that others
## cannot read. A session never crosses a network unencrypted; without TLS everybody is a guest.
func uses_account() -> bool:
	return AuthService.is_signed_in() and _is_private_line()


func _is_private_line() -> bool:
	return url.begins_with("https://") or _host() in ["127.0.0.1", "localhost", "::1"]


func _call_as_player(path: String, body: Dictionary) -> Dictionary:
	body.merge({"version": CoopProtocol.VERSION, "player": player})
	var token := ""
	if uses_account():
		token = await AuthService.access_token()
	return await _call(HTTPClient.METHOD_POST, path, body, token)


func _call(method: HTTPClient.Method, path: String, body := {}, token := "") -> Dictionary:
	while _busy and is_inside_tree():
		await get_tree().process_frame
	_busy = true
	# A connection the service has let go in the meantime only shows when it is used: once more on a new one.
	var was_open := _http.get_status() == HTTPClient.STATUS_CONNECTED
	var answer := await _ask(method, path, body, token)
	if answer["error"] == OFFLINE and was_open and is_inside_tree():
		answer = await _ask(method, path, body, token)
	_busy = false
	return answer


func _ask(method: HTTPClient.Method, path: String, body: Dictionary, token: String) -> Dictionary:
	var until := CoopClock.real_now() + LIMIT
	if _http.get_status() != HTTPClient.STATUS_CONNECTED:
		_http.close()
		var tls := TLSOptions.client() if url.begins_with("https://") else null
		if _http.connect_to_host(_host(), _port(), tls) != OK or not await _wait([HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING], until) \
				or _http.get_status() != HTTPClient.STATUS_CONNECTED:
			return _offline()
	var headers := PackedStringArray(["Content-Type: application/json"])
	if token != "":
		headers.append("Authorization: Bearer " + token)
	var asked_at := CoopClock.real_now()
	if _http.request(method, path, headers, JSON.stringify(body) if method == HTTPClient.METHOD_POST else "") != OK \
			or not await _wait([HTTPClient.STATUS_REQUESTING], until) or not _http.has_response():
		return _offline()
	ping = CoopClock.real_now() - asked_at
	var status := _http.get_response_code()
	var bytes := PackedByteArray()
	while _http.get_status() == HTTPClient.STATUS_BODY:
		if CoopClock.real_now() > until or not is_inside_tree():
			return _offline()
		_http.poll()
		var chunk := _http.read_response_body_chunk()
		if chunk.is_empty():
			await get_tree().process_frame
		bytes.append_array(chunk)
	var data: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not data is Dictionary:
		return _offline()
	return {"ok": status == 200, "error": StringName(str(data.get("error", ""))), "data": data}


## False when time is up first, or when the screen that asked has gone.
func _wait(while_in: Array, until: float) -> bool:
	while _http.get_status() in while_in:
		if CoopClock.real_now() > until or not is_inside_tree():
			return false
		_http.poll()
		await get_tree().process_frame
	return true


func _offline() -> Dictionary:
	_http.close()
	return {"ok": false, "error": OFFLINE, "data": {}}


func _host() -> String:
	return url.get_slice("://", 1).get_slice("/", 0).get_slice(":", 0)


func _port() -> int:
	var port := url.get_slice("://", 1).get_slice("/", 0).get_slice(":", 1)
	return int(port) if port.is_valid_int() else -1
