extends Node
## Automated test runner for the moments a co-op fight stands still, over a real connection: a headless server and two
## bots as processes of their own play the wave of the first boss, and each notes when its tree stood. The server makes
## that boss lose its temper once it has come in, so that both kinds of standing are seen. All are on one
## machine, so their clocks of the system compare. Runs in real time, so never with --fixed-fps. About a minute.
## - the players stand shortly after the server, as long as it, and see the boss come in and change
## - nothing moves or is hurt on the server meanwhile, and their clock of it is right the moment they go on
## A frame heavier than its physics steps may cover is not told to the game whole, so what each process lost that way
## is taken off the times of the system clock before they are compared.

const SCENE := "res://tests/test_coop_scenes_net_runner.tscn"
const PORT := 8931
const SEED := 12
const SECONDS := 26
## Seconds of the fight between the boss's entrance and its change.
const BREAKS_AFTER := 2.0
const DELAY := 30
const LIMIT := 100.0

var passes := 0
var fails := 0
var _pids: Array[int] = []


## What one process saw of the fight standing, written to a file for the runner.
class Watch extends Node:
	var role := ""
	var path := ""
	## {from, to, changed} for each time the tree stood, in seconds of the system clock.
	var stands: Array = []
	## Server: [time, its clock] of every frame.
	var ticks: Array = []
	## A player: [time, what it takes the server's clock for, round trip, when it heard what it goes by] the moment it
	## goes on.
	var goes: Array = []
	## [time, seconds so far that the frames took longer than the game was told] of every frame.
	var drops: Array = []
	var _dropped := 0.0
	var _last := 0.0
	## A player: when each answer to a ping came, by its offset, and when the one the clock goes by did.
	var _heard := {}
	var _read_at := 0.0
	var entrances := 0
	var films := 0
	var _is_staged := false
	var _is_filmed := false
	var _has_broken := false
	var _digest: Array = []
	var _wrote := 0.0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		if role != "server":
			# Deferred: after the client has set its clock going again, before any answer to a ping is read.
			TimeManager.boss_intro_finished.connect(func() -> void: _read_clock.call_deferred())
			TimeManager.boss_scene_finished.connect(func() -> void: _read_clock.call_deferred())

	func _process(delta: float) -> void:
		var time := Time.get_unix_time_from_system()
		var scene := get_tree().current_scene
		if _last > 0.0:
			_dropped += time - _last - delta
		_last = time
		drops.append([time, _dropped])
		if scene is CoopClient and not get_tree().paused:
			var clock := (scene as CoopClient).clock
			for sample: Dictionary in clock._samples:
				_heard.get_or_add(sample["offset"], time)
			_read_at = _heard.get(clock._wanted_offset, _read_at)
		var stands_now := get_tree().paused
		var was_standing: bool = not stands.is_empty() and stands[-1]["to"] == 0.0
		if role == "server" and scene is CoopServer:
			ticks.append([time, (scene as CoopServer).now])
			if stands_now and not was_standing:
				_digest = _look(scene as CoopServer)
			elif stands_now and _digest != _look(scene as CoopServer):
				stands[-1]["changed"] = true
		if role == "server" and not _has_broken and not stands_now and not stands.is_empty() and stands[0]["to"] > 0.0 and time - stands[0]["to"] >= BREAKS_AFTER:
			var boss := get_tree().get_first_node_in_group(&"boss") as StagedBoss
			if boss != null and not boss.is_dead:
				_has_broken = true
				boss.enter_enrage()
		if stands_now and not was_standing:
			stands.append({"from": time, "to": 0.0, "changed": false})
		elif was_standing and not stands_now:
			stands[-1]["to"] = time
		var stage := get_tree().get_first_node_in_group(&"boss_entrance_stage")
		var is_staged: bool = stage != null and stage.playing
		entrances += int(is_staged and not _is_staged)
		_is_staged = is_staged
		var shot := get_tree().get_first_node_in_group(StagedBoss.BREAK_STAGE)
		var is_filmed: bool = shot != null and shot.playing
		films += int(is_filmed and not _is_filmed)
		_is_filmed = is_filmed
		if time - _wrote > 1.0:
			_wrote = time
			_write()

	func _exit_tree() -> void:
		_write()

	## Where every unit stands and how whole it and the Fortress are.
	func _look(server: CoopServer) -> Array:
		var rows := []
		for id: int in server._units:
			var unit := server._units[id]
			if is_instance_valid(unit):
				rows.append([id, unit.global_position, unit.health.hp])
		var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
		rows.append(fortress.health.hp if fortress != null else -1)
		return rows

	func _read_clock() -> void:
		var client := get_tree().current_scene as CoopClient
		if client != null:
			goes.append([Time.get_unix_time_from_system(), client.clock.server_now(), client.clock.rtt, _read_at])

	func _write() -> void:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"stands": stands, "ticks": ticks, "goes": goes, "drops": drops, "entrances": entrances,
					"films": films}, "", true, true))


func _ready() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	if args.has("role"):
		_play(args["role"], args["watch"])
		return
	await _run()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


## One of the processes: the game's own scene, with a watcher beside it.
func _play(role: String, watch_path: String) -> void:
	var watch := Watch.new()
	watch.role = role
	watch.path = watch_path
	get_tree().root.add_child.call_deferred(watch)
	get_tree().change_scene_to_file.call_deferred("res://levels/coop/coop_server.tscn" if role == "server" else "res://levels/coop/coop_game.tscn")


func _run() -> void:
	var folder := OS.get_user_data_dir().path_join("coop_scenes_net_test")
	DirAccess.make_dir_recursive_absolute(folder)
	var watches: Array[String] = []
	var outs: Array[String] = []
	for who: String in ["server", "a", "b"]:
		watches.append(folder.path_join(who + "_watch.json"))
		outs.append(folder.path_join(who + ".json"))
		DirAccess.remove_absolute(watches[-1])
		DirAccess.remove_absolute(outs[-1])
	var wave: int = BossSchedule.build(SEED, GameModeData.load_mode(GameModeData.CAMPAIGN)).keys().min()
	_start("server", watches[0], ["--port=%d" % PORT, "--map=%s" % GameModeData.CAMPAIGN, "--seed=%d" % SEED,
			"--wave=%d" % wave, "--seconds=%d" % SECONDS, "--out=" + outs[0]])
	# A bot gives up when nobody answers.
	await get_tree().create_timer(12.0).timeout
	for bot in 2:
		_start("bot", watches[bot + 1], ["--connect=ws://127.0.0.1:%d" % PORT, "--name=Bot%d" % bot, "--bot", "--party=2",
				"--delay=%d" % DELAY, "--out=" + outs[bot + 1]])
	var waited := 12.0
	while waited < LIMIT and _pids.any(func(pid: int) -> bool: return OS.is_process_running(pid)):
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	var server := _read(watches[0])
	assert_true(not server.is_empty() and (server["stands"] as Array).size() == 2 and int(server.get("films", 0)) == 0,
			"the server stands for the boss of wave %d twice, and films nothing" % wave)
	if server.is_empty():
		return
	for bot in 2:
		_judge("player %d" % (bot + 1), server, _read(watches[bot + 1]))


func _judge(who: String, server: Dictionary, client: Dictionary) -> void:
	var theirs: Array = server["stands"]
	var mine: Array = client.get("stands", [])
	assert_true(mine.size() == theirs.size(), "%s stands as often as the server (%d and %d)" % [who, mine.size(), theirs.size()])
	assert_true(int(client.get("entrances", 0)) >= 1 and int(client.get("films", 0)) == 1, "%s sees the boss come in, and change" % who)
	for i in mini(mine.size(), theirs.size()):
		var at: Dictionary = theirs[i]
		var here: Dictionary = mine[i]
		var late: float = here["from"] - at["from"]
		var longer_by_the_clock: float = (here["to"] - here["from"]) - (at["to"] - at["from"])
		var longer: float = longer_by_the_clock - _dropped(client, here["from"], here["to"]) + _dropped(server, at["from"], at["to"])
		var after: float = here["to"] - at["to"]
		assert_true(at["to"] > 0.0 and here["to"] > 0.0 and late > -0.05 and late <= 0.5, "%s stands %.3f s after the server" % [who, late])
		assert_true(absf(longer) <= 0.1, "%s stands %.3f s longer than the server (%.3f s; %.3f s by the system clock)"
				% [who, longer, at["to"] - at["from"], longer_by_the_clock])
		assert_true(not at["changed"] and after <= 0.5, "nothing changes on the server while it stands, and %s goes on %.3f s after it" % [who, after])
	var goes: Array = client.get("goes", [])
	assert_true(goes.size() == theirs.size(), "%s reads its clock as it goes on (%d)" % [who, goes.size()])
	for i in mini(goes.size(), theirs.size()):
		var go: Array = goes[i]
		# The server may go on after the player does: both are read at the later of the two.
		var time := maxf(go[0], theirs[i]["to"])
		var off_by_the_clock: float = go[1] + (time - go[0]) - _server_clock(server["ticks"], time)
		# What the server lost since the answer the player goes by is not for the player to know before the next one.
		var off := off_by_the_clock - _dropped(server, go[3], time)
		assert_true(absf(off) <= 0.1 + go[2] * 0.5, "%s has the server's clock %.3f s off before any answer to a ping (round trip %.3f s; %.3f s by the system clock)"
				% [who, off, go[2], off_by_the_clock])


## The server's clock at a moment of the system clock, between the two frames around it.
func _server_clock(ticks: Array, time: float) -> float:
	for i in range(1, ticks.size()):
		if ticks[i][0] >= time:
			var share := clampf(inverse_lerp(ticks[i - 1][0], ticks[i][0], time), 0.0, 1.0)
			return lerpf(ticks[i - 1][1], ticks[i][1], share)
	return -INF


## Seconds between two moments of the system clock that a process did not tell its game about.
func _dropped(watched: Dictionary, from: float, to: float) -> float:
	return _dropped_by(watched["drops"], to) - _dropped_by(watched["drops"], from)


func _dropped_by(drops: Array, time: float) -> float:
	var sum := 0.0
	var nearest := INF
	for frame: Array in drops:
		if absf(frame[0] - time) < nearest:
			nearest = absf(frame[0] - time)
			sum = frame[1]
	return sum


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


func _start(role: String, watch_path: String, arguments: Array) -> void:
	var all: PackedStringArray = ["--headless", "--path", ProjectSettings.globalize_path("res://"), SCENE, "--",
			"--role=" + role, "--watch=" + watch_path]
	all.append_array(PackedStringArray(arguments))
	_pids.append(OS.create_process(OS.get_executable_path(), all))


func _read(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}
