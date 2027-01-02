extends Node
## Automated test runner for the other maps of the campaign over a real connection: for each a headless server and two
## bots as processes of their own play the wave of its first boss. Every kind of unit, boss and boss's helper that a map
## can send is known to the protocol. Runs in real time, so never with --fixed-fps. About two minutes, as loading a map
## can take most of one.
## The boss waves of a run are drawn from its seed (BossSchedule), so the wave each map starts at is worked out here
## from the same seed: a fixed number would leave a map without a boss on the field.

const SCENE := "res://tests/test_coop_maps_runner.tscn"
const FIRST_PORT := 8801
const SECONDS := 18
const LIMIT := 150.0
const SEED := 12
const MAPS: Array[StringName] = [GameModeData.CAVE, GameModeData.DARK_POINT]

var passes: int = 0
var fails: int = 0
var _pids: Array[int] = []


## How far the server beside it has come, written to a file for the runner to read when there is no result.
class Watch extends Node:
	var path := ""
	## When the fight began, by the clock of the system; 0 until it has.
	var _began := 0.0
	var _wrote := 0.0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		var server := get_tree().current_scene as CoopServer
		if server == null:
			return
		var time := Time.get_unix_time_from_system()
		var has_just_begun := _began == 0.0 and server._has_begun
		if has_just_begun:
			_began = time
		if not has_just_begun and time - _wrote < 1.0:
			return
		_wrote = time
		var waves: WaveManager = server.run.waves if server.run != null else null
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"began": _began, "wave": waves.current_wave if waves != null else 0,
					"now": server.now}, "", true, true))


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--watch="):
			_serve(arg.trim_prefix("--watch="))
			return
	test_units_are_known()
	var folder := OS.get_user_data_dir().path_join("coop_maps_test")
	DirAccess.make_dir_recursive_absolute(folder)
	var paths: Array[String] = []
	var watches: Array[String] = []
	for map in MAPS:
		for who: String in ["server", "a", "b"]:
			paths.append(folder.path_join("%s_%s.json" % [map, who]))
			DirAccess.remove_absolute(paths[-1])
		watches.append(folder.path_join("%s_watch.json" % map))
		DirAccess.remove_absolute(watches[-1])
	var boss_waves: Array[int] = []
	for map in MAPS:
		boss_waves.append(BossSchedule.build(SEED, GameModeData.load_mode(map)).keys().min())
	var started := Time.get_unix_time_from_system()
	for i in MAPS.size():
		_start(SCENE, ["--watch=" + watches[i], "--port=%d" % (FIRST_PORT + i), "--map=%s" % MAPS[i], "--seed=%d" % SEED,
				"--wave=%d" % boss_waves[i], "--seconds=%d" % SECONDS, "--out=" + paths[i * 3]])
	# A bot gives up when nobody answers.
	await get_tree().create_timer(12.0).timeout
	for i in MAPS.size():
		for bot in 2:
			_start("res://levels/coop/coop_game.tscn", ["--connect=ws://127.0.0.1:%d" % (FIRST_PORT + i), "--name=Bot%d" % bot, "--bot",
					"--delay=30", "--out=" + paths[i * 3 + 1 + bot]])
	var waited := 12.0
	while waited < LIMIT and not paths.all(func(path: String) -> bool: return FileAccess.file_exists(path)):
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	await get_tree().create_timer(0.5).timeout
	for i in MAPS.size():
		var server := _read(paths[i * 3])
		var stopped_at := "" if not server.is_empty() else " (%s)" % _how_far(_read(watches[i]), started)
		_judge(MAPS[i], boss_waves[i], server, stopped_at, [_read(paths[i * 3 + 1]), _read(paths[i * 3 + 2])])
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func test_units_are_known() -> void:
	for map in CoopMaps.ALL:
		var run := CoopMaps.build_run(map)
		var waves := run.get_node(^"Gameplay").get_node(^"WaveManager") as WaveManager
		var unknown := (waves.enemy_scenes.values() + waves.boss_scenes.values()).filter(func(scene: PackedScene) -> bool:
			return scene != null and scene != waves.hidden_boss_scene and not scene.resource_path in CoopProtocol.UNIT_SCENES)
		assert_true(unknown.is_empty(), "the players can see every unit of %s (%s)" % [map, unknown.map(func(scene: PackedScene) -> String: return scene.resource_path)])
		run.free()
	assert_true(CoopProtocol.UNIT_SCENES.size() < 256 and CoopProtocol.UNIT_SCENES.all(func(path: String) -> bool: return ResourceLoader.exists(path)),
			"and none of the list is missing")


## The process of a server: the game's own scene, with a watcher beside it. It has to be the current scene, or the run
## does not start at the wave of --wave.
func _serve(watch_path: String) -> void:
	var watch := Watch.new()
	watch.path = watch_path
	get_tree().root.add_child.call_deferred(watch)
	get_tree().change_scene_to_file.call_deferred("res://levels/coop/coop_server.tscn")


## Tells a map that loads late from a fight that stands still.
func _how_far(heard: Dictionary, started: float) -> String:
	if heard.is_empty():
		return "nothing was heard from it"
	var begun := "the fight had not begun"
	if heard["began"] > 0.0:
		begun = "the fight began %.1f s after it was started" % (heard["began"] - started)
	return "%s, wave %d, its clock at %.1f s" % [begun, heard["wave"], heard["now"]]


func _judge(map: StringName, boss_wave: int, server: Dictionary, stopped_at: String, clients: Array) -> void:
	assert_true(not server.is_empty(), "%s: the server plays to the end%s" % [map, stopped_at])
	if server.is_empty():
		return
	var run: Dictionary = server["run"]
	assert_true(run["wave"] == boss_wave and run["phase"] == "BOSS_COMBAT" and server["units"] > 0,
			"%s: the boss of wave %d is on the field (%s at wave %d)" % [map, boss_wave, run["phase"], run["wave"]])
	for i in clients.size():
		var client: Dictionary = clients[i]
		var who := "%s: player %d" % [map, i + 1]
		assert_true(not client.is_empty(), "%s plays to the end" % who)
		if client.is_empty():
			continue
		assert_true(client["units"] == server["units"] and client["units_wrong"] <= 1, "%s sees the %d units of the server" % [who, server["units"]])
		assert_true(client["run"]["towers"].hash() == run["towers"].hash() and absf(client["run"]["fort"] - run["fort"]) < 1.0,
				"%s sees the same towers and Fortress" % who)


## Also when the test is closed half way: the servers and the bots would go on without it.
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


func _read(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}
