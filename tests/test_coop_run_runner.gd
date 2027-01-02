extends Node
## Automated test runner for a real co-op run over a real connection: a headless server and two bots as
## processes of their own play wave 5. The line of the second bot breaks once and comes back.
## Somebody with a wrong room code is sent away first. About a minute.

const PORT := 8797
const SECONDS := 34
const LIMIT := 75.0
## The bots fight with a plain sword: against units this weak they earn the gold for a card in time.
const UNIT_HP := 0.3

var passes: int = 0
var fails: int = 0
var _pids: Array[int] = []
var _reason := -1


func _ready() -> void:
	var folder := OS.get_user_data_dir().path_join("coop_run_test")
	DirAccess.make_dir_recursive_absolute(folder)
	var paths: Array[String] = []
	for who: String in ["server", "a", "b"]:
		paths.append(folder.path_join(who + ".json"))
		DirAccess.remove_absolute(paths[-1])
	_start("res://levels/coop/coop_server.tscn", ["--port=%d" % PORT, "--seed=11", "--wave=5", "--unit-hp=%.1f" % UNIT_HP, "--code=fox5", "--seconds=%d" % SECONDS, "--out=" + paths[0]])
	await _knock_with_wrong_code()
	assert_true(_reason == CoopProtocol.Reject.CODE, "a wrong room code is refused, and says so")
	for i in 2:
		var arguments := ["--connect=ws://127.0.0.1:%d" % PORT, "--name=Bot%d" % i, "--code=FOX5", "--bot", "--delay=50", "--loss=1", "--out=" + paths[i + 1]]
		if i == 1:
			arguments.append("--cut=10")
		_start("res://levels/coop/coop_game.tscn", arguments)
	var waited := 0.0
	while waited < LIMIT and not paths.all(func(path: String) -> bool: return FileAccess.file_exists(path)):
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	await get_tree().create_timer(0.5).timeout
	_judge(_read(paths[0]), [_read(paths[1]), _read(paths[2])])
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _judge(server: Dictionary, clients: Array) -> void:
	assert_true(not server.is_empty(), "the server plays to the end")
	if server.is_empty():
		return
	var run: Dictionary = server["run"]
	assert_true(run["wave"] >= 5 and run["phase"] != "PREP", "the players' call brought the first wave")
	assert_true(run["towers"].size() == 2, "each player placed one tower")
	assert_true(server["kills"][0] + server["kills"][1] > 0, "the players killed units (%s)" % [server["kills"]])
	assert_true(server["refused"] <= server["hits"] * 0.02, "their hits count (%d of %d refused)" % [server["refused"], server["hits"]])
	for i in 2:
		var client: Dictionary = clients[i]
		var who := "player %d" % (i + 1)
		assert_true(not client.is_empty(), "%s plays to the end" % who)
		if client.is_empty():
			continue
		var mine: Dictionary = client["run"]
		assert_true(mine["wave"] == run["wave"] and mine["cleared"] == run["cleared"], "%s stands at the wave of the server" % who)
		assert_true(absf(mine["fort"] - run["fort"]) < 1.0, "%s sees the Fortress at %d HP, as the server does" % [who, run["fort"]])
		assert_true(mine["towers"].hash() == run["towers"].hash(), "%s sees both towers" % who)
		assert_true(client["units"] == server["units"] and client["units_wrong"] <= 1, "%s sees the units of the server" % who)
		assert_true(mine["earned"] > 0 and mine["picks"][0] > 0, "%s earned gold and bought a card" % who)
		assert_true(client["breaks"] == i, "%s lost the line %d times" % [who, i])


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


func _knock_with_wrong_code() -> void:
	for attempt in 80:
		var line := CoopTransport.new()
		add_child(line)
		var open := [false]
		line.opened.connect(func() -> void: open[0] = true)
		line.packet_received.connect(func(_peer: int, got: PackedByteArray) -> void: _reason = CoopProtocol.decode(got).get("reason", -1))
		line.join("ws://127.0.0.1:%d" % PORT)
		await get_tree().create_timer(0.5).timeout
		if open[0]:
			line.send(CoopTransport.SERVER, CoopProtocol.hello("Knock", "WOLF"))
			await get_tree().create_timer(0.7).timeout
			line.queue_free()
			return
		# The server is still loading.
		line.queue_free()


func _read(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}
