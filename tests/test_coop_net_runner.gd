extends Node
## Automated test runner for the co-op prototype over a real connection. It starts a headless server
## and two bot clients as processes of their own, first knocks on the server with bad packets, lets
## the bots fight, then reads what each of them measured. About 45 seconds.
## Extra delay and packet loss come from the clients (CoopTransport): 100 ms round trip and 1% each way.

const PORT := 8795
const UNITS := 12
const SECONDS := 20
const LIMIT := 60.0

var passes: int = 0
var fails: int = 0
var _pids: Array[int] = []
var _heard: Array[Dictionary] = []
var _left := false


func _ready() -> void:
	var folder := OS.get_user_data_dir().path_join("coop_test")
	DirAccess.make_dir_recursive_absolute(folder)
	var paths: Array[String] = []
	for who: String in ["server", "a", "b"]:
		paths.append(folder.path_join(who + ".json"))
		DirAccess.remove_absolute(paths[-1])
	_start("res://levels/coop/coop_server.tscn", ["--port=%d" % PORT, "--units=%d" % UNITS, "--seconds=%d" % SECONDS, "--players=2", "--out=" + paths[0]])

	await _knock("a packet of rubbish", PackedByteArray([77, 1, 2, 3]), false)
	assert_true(_left, "a client that sends rubbish is dropped")
	await _knock("another version", PackedByteArray([CoopProtocol.Kind.HELLO, 99, 0, 1, 0, 0, 0, 65]), false)
	assert_true(_heard.any(func(p: Dictionary) -> bool: return p.get("reason") == CoopProtocol.Reject.VERSION), "a client of another version is told so")
	await _knock("a hero nowhere", CoopProtocol.taunt(1, NAN), true)
	assert_true(_left, "a player who sends a number that is not finite is dropped")

	for i in 2:
		_start("res://levels/coop/coop_game.tscn", ["--connect=ws://127.0.0.1:%d" % PORT, "--name=Bot%d" % i, "--bot", "--delay=50", "--loss=1", "--out=" + paths[i + 1]])
	var waited := 0.0
	while waited < LIMIT and not paths.all(func(path: String) -> bool: return FileAccess.file_exists(path)):
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	await get_tree().create_timer(0.5).timeout
	var server := _read(paths[0])
	assert_true(not server.is_empty(), "the server fights on after the bad clients and ends by itself")
	if not server.is_empty():
		assert_true(server["hits"] > 5 and server["swings"] > 5, "both sides fought (%d hits, %d swings)" % [server["hits"], server["swings"]])
		assert_true(server["aimless"] <= server["aimed"] * 0.03, "units kept after the players (%d of %d looks found one that did not)" % [server["aimless"], server["aimed"] + server["aimless"]])
		assert_true(server["refused"] <= server["hits"] * 0.01, "at most 1%% of the players' hits were refused (%d)" % server["refused"])
	for i in 2:
		var client := _read(paths[i + 1])
		assert_true(not client.is_empty(), "client %d finished" % (i + 1))
		if client.is_empty():
			continue
		assert_true(client["units_wrong"] == 0, "client %d ends with the units and HP of the server" % (i + 1))
		assert_true(client["gaps"] == 0, "client %d missed no event" % (i + 1))
		assert_true(client["jumps"] <= 1, "client %d saw no unit leap (%d)" % [i + 1, client["jumps"]])
		assert_true(client["swings_hit"] > 0 and client["swings_outside"] > 0 and client["shots"] > 0,
				"client %d was hit, was missed and was shot at (%d, %d, %d)" % [i + 1, client["swings_hit"], client["swings_outside"], client["shots"]])
		assert_true(client["swings_too_late"] == 0 and client["late_events"] <= 2, "client %d saw events in time (%d late)" % [i + 1, client["late_events"]])
		assert_true(client["swing_shown_error_max"] < 0.1, "client %d saw every wind-up all but whole (at most %d ms short)" % [i + 1, roundi(client["swing_shown_error_max"] * 1000.0)])
		assert_true(client["starved"] < client["frames"] * 0.05, "client %d waited for data under 5%% of the time (%.1f%%)" % [i + 1, 100.0 * client["starved"] / maxf(client["frames"], 1.0)])
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


## Also when the test is closed half way: the server and the bots would go on without it.
func _exit_tree() -> void:
	for pid in _pids:
		if OS.is_process_running(pid):
			OS.kill(pid)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


func _start(scene: String, arguments: Array) -> void:
	var all: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), scene, "--"]
	all.append_array(PackedStringArray(arguments))
	_pids.append(OS.create_process(OS.get_executable_path(), all))


## Connects, says hello first when asked to, sends bytes and notes what comes back.
func _knock(what: String, bytes: PackedByteArray, hello: bool) -> void:
	_heard.clear()
	_left = false
	for attempt in 40:
		var line := CoopTransport.new()
		add_child(line)
		var open := [false]
		line.opened.connect(func() -> void: open[0] = true)
		line.closed.connect(func() -> void: _left = open[0])
		line.packet_received.connect(func(_peer: int, got: PackedByteArray) -> void: _heard.append(CoopProtocol.decode(got)))
		line.join("ws://127.0.0.1:%d" % PORT)
		await get_tree().create_timer(0.5).timeout
		if open[0]:
			if hello:
				line.send(CoopTransport.SERVER, CoopProtocol.hello("Knock"))
				await get_tree().create_timer(0.3).timeout
			line.send(CoopTransport.SERVER, bytes)
			await get_tree().create_timer(1.0).timeout
			line.queue_free()
			return
		# The server is still loading.
		line.queue_free()
	print("  nobody answered: %s" % what)


func _read(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}
