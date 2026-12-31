extends Node
## Automated test runner for co-op rooms:
## - when a room closes: at once after everybody left, kept for a broken line, open after the end of a run until
##   the last one has gone
## - what the server does not believe: a leap across the field, impossible health, names with line breaks
## - everybody stands in the place the room service gave them, whoever reaches the server first
## - the room service with real rooms at once: public and private ones, codes, the last place, names it vouches
##   for, and a room that crashes. Needs Python 3. About a minute.

const PORT := 8798
const SERVICE_PORT := 8799
const LOAD_LIMIT := 60.0

var passes: int = 0
var fails: int = 0
var _pid := -1


## Counts the closing instead of ending the test with it.
class TestServer extends CoopServer:
	var closed := false

	func _close_room() -> void:
		closed = true


## One player's line, without a game behind it.
class Guest extends CoopTransport:
	var heard: Array[Dictionary] = []
	var is_in := false
	var is_gone := false
	var refused := -1
	var said := "Guest"
	var ticket := 0

	func _ready() -> void:
		super()
		opened.connect(func() -> void: send(SERVER, CoopProtocol.hello(said, "", ticket)))
		closed.connect(func() -> void: is_gone = true)
		packet_received.connect(func(_peer: int, bytes: PackedByteArray) -> void:
			var packet := CoopProtocol.decode(bytes)
			heard.append(packet)
			is_in = is_in or packet.get("kind") == CoopProtocol.Kind.WELCOME
			if packet.get("kind") == CoopProtocol.Kind.REJECT:
				refused = packet["reason"])

	## The names of everybody in the room, as the server last told them.
	func names() -> Array:
		for i in range(heard.size() - 1, -1, -1):
			if heard[i].get("kind") == CoopProtocol.Kind.FULL:
				return heard[i]["names"].values()
		return []

	## The place in the room, as the welcome said it; -1 before that.
	func slot() -> int:
		for packet in heard:
			if packet.get("kind") == CoopProtocol.Kind.WELCOME:
				return packet["slot"]
		return -1


func _ready() -> void:
	await test_closing()
	await test_places()
	await test_service()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


## Also when the test is closed half way.
func _exit_tree() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _until(what: Callable, limit := 5.0) -> bool:
	while limit > 0.0:
		if what.call():
			return true
		await get_tree().create_timer(0.1).timeout
		limit -= 0.1
	return what.call()


func _guest(url: String, ticket := 0, said := "Guest") -> Guest:
	var guest := Guest.new()
	guest.ticket = ticket
	guest.said = said
	add_child(guest)
	guest.join(url)
	await _until(func() -> bool: return guest.is_in or guest.is_gone or guest.refused >= 0)
	return guest


func test_closing() -> void:
	print("[TEST] when a room closes")
	var server := TestServer.new()
	server.port = PORT
	add_child(server)
	var here := "ws://127.0.0.1:%d" % PORT
	var early := await _guest(here, 10)
	assert_true(early.is_in and not server.run.is_open, "a player can come in while the map is still being loaded")
	assert_true(await _until(func() -> bool: return server.run.is_open, LOAD_LIMIT) and server._heroes()[0].position == server._middle,
			"and stands at the gate once it is")
	early.close_with(CoopProtocol.leave())
	await _until(func() -> bool: return server.closed)
	early.queue_free()
	server.queue_free()
	await get_tree().process_frame
	server = TestServer.new()
	server.port = PORT
	add_child(server)
	await _until(func() -> bool: return server.run.is_open, LOAD_LIMIT)
	var a := await _guest(here, 11, "An\n\tBinh")
	assert_true(a.is_in and await _until(func() -> bool: return a.names() == ["AnBinh"]), "a name has no line breaks (%s)" % [a.names()])
	var b := await _guest(here, 22)
	assert_true(b.is_in, "a second player comes in")
	var more: Array = []
	for i in CoopServer.PLAYERS_MAX - 2:
		more.append(await _guest(here, 100 + i))
	assert_true(more.all(func(each: Node) -> bool: return each.is_in), "and as many as there are places")
	var c := await _guest(here, 33)
	assert_true(c.refused == CoopProtocol.Reject.FULL, "one more does not")
	c.queue_free()
	for each: Node in more:
		each.close_with(CoopProtocol.leave())
	await _until(func() -> bool: return server._heroes().size() == 2)
	for each: Node in more:
		each.queue_free()

	var hero := server._heroes()[0]
	var pose := {"pos": server._middle, "velocity": Vector3.ZERO, "yaw": 0.0, "clip": 0, "phase": 0.0, "hp": 100, "max_hp": 100, "flags": 0,
		"aim": Vector3.ZERO, "lift": Vector3.ZERO, "weapon": 0}
	hero.report(pose)
	hero.report(pose)
	pose["pos"] += Vector3(200.0, 0.0, 0.0)
	pose["hp"] = 60000
	hero.report(pose)
	assert_true(hero.global_position.distance_to(server._middle) <= CoopHeroProxy.STRIDE_MAX + 0.1 and hero.strayed == 1,
			"nobody leaps across the field (%.0f m)" % hero.global_position.distance_to(server._middle))
	assert_true(hero.health.hp <= hero.health.max_hp, "nor has more health than there is")

	a.close()
	await _until(func() -> bool: return server._heroes().size() == 1)
	assert_true(server._absent.has(11), "the place of a broken line is kept")
	a.queue_free()
	a = await _guest(here, 11)
	assert_true(a.is_in and server._absent.is_empty(), "and found again")
	a.close_with(CoopProtocol.leave())
	await _until(func() -> bool: return server._heroes().size() == 1)
	assert_true(server._heroes().size() == 1 and server._absent.is_empty() and not server.closed, "leaving keeps no place, and the other plays on")
	a.queue_free()

	server.run._on_run_ended()
	await get_tree().create_timer(0.5).timeout
	assert_true(not server.closed and not b.is_gone, "after the end of a run the room stays for whoever looks at it")
	c = await _guest(here, 44)
	assert_true(c.refused == CoopProtocol.Reject.OVER, "but takes nobody in")
	b.close_with(CoopProtocol.leave())
	assert_true(await _until(func() -> bool: return server.closed), "and closes when the last one has gone")
	b.queue_free()
	c.queue_free()
	server.queue_free()
	await get_tree().process_frame

	server = TestServer.new()
	server.port = PORT
	add_child(server)
	a = await _guest(here, 11)
	a.close()
	await _until(func() -> bool: return server._heroes().is_empty())
	assert_true(not server.closed, "a room with only broken lines waits for them")
	server.now += CoopServer.KEEP_PLACE + 1.0
	assert_true(await _until(func() -> bool: return server.closed), "and closes when their time is up")
	a.queue_free()
	server.queue_free()
	await get_tree().process_frame


## The address a guest asks for, as the room service writes it.
func test_places() -> void:
	print("[TEST] places")
	var server := TestServer.new()
	server.port = PORT
	server.serves_room = true
	add_child(server)
	await _until(func() -> bool: return server.run.is_open, LOAD_LIMIT)
	var here := "ws://127.0.0.1:%d/play?" % PORT
	# The second one's line is the first to reach the room.
	var b := await _guest(here + "seat=2&place=1&name=Binh")
	var a := await _guest(here + "seat=1&place=0&name=An")
	assert_true(b.slot() == 1 and a.slot() == 0, "each stands in the place the service gave, whoever comes first (%d, %d)" % [a.slot(), b.slot()])
	assert_true(server._owner().slot == 0, "and the room is still the first one's")

	a.close()
	await _until(func() -> bool: return server._heroes().size() == 1)
	var c := await _guest(here + "seat=3&place=0&name=Chi")
	assert_true(c.slot() == 0 and not server._absent.has(1), "a place the service has given to somebody else is not kept any longer")
	var d := await _guest(here + "seat=4&place=1&name=Dung")
	assert_true(d.slot() == 1 and await _until(func() -> bool: return b.is_gone) and server._heroes().size() == 2 and server._absent.is_empty(),
			"nor does whoever still stands in it stay")
	var e := await _guest(here + "seat=5&name=Em")
	var f := await _guest(here + "seat=6&place=9&name=Phi")
	assert_true(e.slot() == 2 and f.slot() == 3, "without a place, or with one there is not, the first free one (%d, %d)" % [e.slot(), f.slot()])
	for each: Guest in [a, b, c, d, e, f]:
		each.close()
		each.queue_free()
	server.queue_free()
	await get_tree().process_frame

	server = TestServer.new()
	server.port = PORT
	add_child(server)
	await _until(func() -> bool: return server.run.is_open, LOAD_LIMIT)
	a = await _guest(here + "place=3")
	assert_true(a.slot() == 0, "without the service nobody picks their own place")
	a.close()
	a.queue_free()
	server.queue_free()
	await get_tree().process_frame


func _is_open(rooms: CoopRooms, ticket: String) -> bool:
	for i in int(LOAD_LIMIT * 2.0):
		var answer := await rooms.resume(ticket)
		if not answer["ok"] or answer["data"]["open"]:
			return answer["ok"]
		await get_tree().create_timer(0.5).timeout
	return false


func _rooms_of(player: String) -> CoopRooms:
	var rooms := CoopRooms.new()
	rooms.url = "http://127.0.0.1:%d" % SERVICE_PORT
	rooms.player = player
	add_child(rooms)
	return rooms


func test_service() -> void:
	print("[TEST] the room service")
	var python := ""
	for each: String in ["python3", "python"]:
		var said := []
		if python == "" and OS.execute(each, ["--version"], said, true) == 0 and str(said[0]).begins_with("Python 3"):
			python = each
	if python == "":
		print("  [SKIP] no Python 3 here")
		return
	_pid = OS.create_process(python, [ProjectSettings.globalize_path("res://tools/coop_rooms/rooms.py"), "--no-accounts",
			"--port=%d" % SERVICE_PORT, "--rooms=2", "--godot", OS.get_executable_path()])
	var a := _rooms_of("a")
	var b := _rooms_of("b")
	var c := _rooms_of("c")
	var up := false
	for attempt in 40:
		up = (await a.list())["ok"]
		if up:
			break
		await get_tree().create_timer(0.25).timeout
	assert_true(up and a.ping >= 0.0, "the service answers")
	if not up:
		return

	# Two at once: neither waits for the other.
	var opened := {}
	var asked_at := CoopClock.real_now()
	for each: Array in [[a, true], [c, false]]:
		(func() -> void: opened[each[1]] = await each[0].open(each[1], "Owner" + each[0].player)).call()
	await _until(func() -> bool: return opened.size() == 2)
	assert_true(opened.size() == 2 and opened[true]["ok"] and opened[false]["ok"], "a public and a private room open side by side")
	assert_true(CoopClock.real_now() - asked_at < 2.0 and not opened[true]["data"]["open"] and opened[true]["data"]["mine"],
			"at once, while their servers still start (%.1f s)" % (CoopClock.real_now() - asked_at))
	if fails > 0:
		return
	var shared: Dictionary = opened[true]["data"]
	var hidden: Dictionary = opened[false]["data"]
	var seen: Dictionary = (await b.list())["data"]
	assert_true(seen["rooms"].size() == 1 and seen["rooms"][0]["name"] == "Ownera", "only the public one is listed")
	var left := _rooms_of("left")
	var heard := []
	(func() -> void: heard.append(await left.list())).call()
	remove_child(left)
	await get_tree().create_timer(0.5).timeout
	assert_true(heard.size() == 1 and heard[0]["error"] == CoopRooms.OFFLINE, "a screen that goes away in the middle of a call ends the call")
	left.free()
	assert_true(seen["rooms"][0]["guest"], "and says it is a guest's")
	assert_true(int(seen["free"]) == 0 and (await _rooms_of("d").open(true))["error"] == &"BUSY", "a third room finds no space")
	assert_true((await b.join_by_code("ZZZZZZ"))["error"] == &"CODE", "a wrong code leads nowhere")

	var place_b := await b.join(seen["rooms"][0]["id"], "Binh")
	assert_true(place_b["ok"] and place_b["data"]["owner"] == "Ownera" and not place_b["data"]["mine"], "a click on the listed room gives a place")
	assert_true(await _is_open(a, shared["ticket"]) and await _is_open(c, hidden["ticket"]), "both servers come up")

	assert_true(int(place_b["data"]["place"]) == 1 and place_b["data"]["party"].map(func(each: Dictionary) -> String: return each["name"]) == ["Ownera", "Binh"],
			"and says at once which colour it is and who else has one")
	# The one who came later is the first to reach the server.
	var line_b := await _guest(b.play_url(place_b["data"]["ticket"]), 0, "Impostor")
	var line_a := await _guest(a.play_url(shared["ticket"]), 0, "Impostor")
	assert_true(line_a.is_in and line_b.is_in, "both reach the fight through the service")
	assert_true(line_a.slot() == 0 and line_b.slot() == 1, "each in the colour of their place (%d, %d)" % [line_a.slot(), line_b.slot()])
	await _until(func() -> bool: return line_a.names().size() == 2)
	var names := line_a.names()
	names.sort()
	assert_true(names == ["Binh", "Ownera"], "under the names the service vouches for (%s)" % [names])
	var stranger := await _guest(a.play_url("made-up"))
	assert_true(not stranger.is_in and stranger.is_gone, "a made-up ticket reaches nothing")

	var place_e := await _rooms_of("e").join_by_code(hidden["code"].to_lower(), "Em")
	assert_true(place_e["ok"], "the code opens the private room")
	for i in CoopServer.PLAYERS_MAX - 2:
		await _rooms_of("more%d" % i).join_by_code(hidden["code"])
	assert_true((await _rooms_of("late").join_by_code(hidden["code"]))["error"] == &"FULL", "and then it is full, also before they are in")
	var line_c := await _guest(c.play_url(hidden["ticket"]))
	assert_true(line_c.is_in, "and it runs next to the other")

	line_b.close()
	await get_tree().create_timer(1.0).timeout
	assert_true((await b.resume(place_b["data"]["ticket"]))["ok"], "a broken line keeps its place")
	line_b.queue_free()
	line_b = await _guest(b.play_url(place_b["data"]["ticket"]))
	assert_true(line_b.is_in, "and comes back to it with the same ticket")

	line_a.close_with(CoopProtocol.leave())
	await _until(func() -> bool: return line_b.names().size() == 1)
	# The players hear of it before the service has read it from the room.
	for i in 40:
		seen = (await b.list())["data"]
		if seen["rooms"].size() != 1 or int(seen["rooms"][0]["players"]) == 1:
			break
		await get_tree().create_timer(0.25).timeout
	assert_true(seen["rooms"].size() == 1 and int(seen["rooms"][0]["players"]) == 1, "after one has left the room is still there, with a place")
	var f := _rooms_of("f")
	var place_f := await f.join(seen["rooms"][0]["id"], "Phi")
	var line_f := await _guest(f.play_url(place_f["data"]["ticket"]))
	assert_true(int(place_f["data"]["place"]) == 0 and line_f.slot() == 0 and line_b.slot() == 1, "who comes next gets the free colour")
	line_f.close_with(CoopProtocol.leave())
	await _until(func() -> bool: return line_b.names().size() == 1)
	line_b.close_with(CoopProtocol.leave())
	var room_gone := [false]
	for i in 40:
		room_gone[0] = (await b.list())["data"]["rooms"].is_empty()
		if room_gone[0]:
			break
		await get_tree().create_timer(0.25).timeout
	assert_true(room_gone[0] and (await b.resume(place_b["data"]["ticket"]))["error"] == &"GONE", "after both have left it is gone")
	assert_true(not line_c.is_gone, "and the other room plays on")
	line_c.close_with(CoopProtocol.leave())
	await get_tree().create_timer(1.0).timeout
	OS.kill(_pid)
