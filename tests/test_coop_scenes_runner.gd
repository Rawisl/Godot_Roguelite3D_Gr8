extends Node3D
## Automated test runner for the moments a co-op fight stands still, with the server and a player's machine in one
## process, one after the other, and what the server sends passed on as the bytes it sent:
## - the server's last word of a standing fight is a snapshot of that moment, after everything else of it, also to a
##   line that has fallen behind
## - a player's machine runs what is due while its own tree stands, so the boss is there to be shown
## - a boss whose armour gives way stops the server for as long as the shot, which draws and sounds nothing there
## - the player's machine films it once, stands as long, and its boss, clock and view are the server's after it
## - so for every boss of the four maps, and for one without armour
## - what players send meanwhile waits; a late word, somebody who comes in or back, and a run given up are seen to
## - the length the server counts is how long the shot of a game of one really takes

const BULWARK := preload("res://entities/enemy/bulwark.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const ENTRANCE := preload("res://entities/enemy/cutscene/boss_entrance.gd")
const INFERNO_RUN := preload("res://levels/inferno/inferno_run.tscn")
const Rise := preload("res://levels/inferno/bosses/breaks/dragon_rise.gd")
const Fall := preload("res://levels/inferno/bosses/breaks/dragon_fall.gd")
const DRAGON := "res://levels/inferno/bosses/dragon_boss.tscn"
const MAPS: Array[StringName] = [GameModeData.CAMPAIGN, GameModeData.CAVE, GameModeData.DARK_POINT, GameModeData.INFERNO]
const MemorySave := preload("res://tests/memory_save.gd")
const Cutscene := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
const BreakFx := preload("res://levels/cave/enemies/break_fx.gd")
## Where a boss is put: clear of the gate and of the players.
const BOSS_AT := Vector3(14.0, 0.0, 0.0)
## A wave whose boss comes with armour.
const ARMOURED_WAVE := 9
const SEAT := 7

var passes := 0
var fails := 0
var _errors := ErrorCounter.new()


## The line of a server: what went out, decoded and as the bytes a player would get.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += int(error_type == ERROR_TYPE_SCRIPT and not code.is_empty())


class Line extends CoopTransport:
	var sent: Array[Dictionary] = []
	var raw: Array[PackedByteArray] = []

	func is_open() -> bool:
		return true

	func backlog(_peer: int) -> int:
		return 0

	## A player's machine says goodbye as it leaves the tree.
	func close_at_exit(_bytes: PackedByteArray) -> void:
		pass

	func send(_peer: int, bytes: PackedByteArray) -> void:
		sent.append(CoopProtocol.decode(bytes))
		raw.append(bytes)


## A real server on a map with one player, without a port.
class Server extends CoopServer:
	func _ready() -> void:
		transport.free()
		transport = Line.new()
		add_child(transport)
		get_tree().node_added.connect(_on_node_added)
		EventBus.pause_changed.connect(_on_pause_changed)
		TimeManager.boss_scene_finished.connect(_on_scene_finished)
		run = CoopHostRun.new()
		run_seed = 77
		_on_peer_joined(SEAT)
		var hero := CoopHeroProxy.new()
		hero.slot = 0
		hero.health.max_hp = 1000
		hero.health.hp = 1000
		add_child(hero)
		_peers[SEAT]["proxy"] = hero
		_has_begun = true
		_open_run()


func _ready() -> void:
	MemorySave.use()
	OS.add_logger(_errors)
	await test_entrance()
	await test_break()
	await test_every_boss()
	await test_armourless()
	await test_two_and_none()
	await test_hits_wait()
	await test_late_word()
	await test_come_back()
	await test_in_any_state()
	await test_given_up()
	await test_timing()
	OS.remove_logger(_errors)
	assert_true(_errors.count == 0, "without a script that stops on the way (%d)" % _errors.count)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Helpers
func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _open_server(map: StringName) -> Server:
	var server := Server.new()
	server.map = map
	add_child(server)
	await _frames(6)
	return server


func _open_guest(map: StringName) -> CoopClient:
	var client := CoopClient.new()
	client.slot = 0
	client.state = CoopClient.State.PLAYING
	client.map = map
	client.transport.free()
	client.transport = Line.new()
	# As a run that has begun counts them.
	client.stats = CoopClient.NOTHING_MEASURED.duplicate(true)
	client.run = CoopGuestRun.new()
	client.run.stats = client.stats
	client.run.scenery.unit_of = func(id: int) -> Node: return client.units[id].enemy if client.units.has(id) else null
	add_child(client.run)
	client.run.open(client, 0, 77, map)
	client.commander = client.run.commander
	# In the tree, so that the units it makes come alive, and stepped by nothing but the test.
	# A map it loads on a thread would be cut off in the middle when the test ends.
	client.loader.uses_thread = false
	add_child(client)
	client.set_physics_process(false)
	return client


func _close(node: Node) -> void:
	node.queue_free()
	await _frames(3)


## Place in what was sent of the first packet that fits, -1 without one.
func _find(sent: Array[Dictionary], fits: Callable) -> int:
	for i in sent.size():
		if fits.call(sent[i]):
			return i
	return -1


## A boss on the server's field, known to the players, with its armour on.
func _boss(server: Server, path: String, wave := ARMOURED_WAVE, at := BOSS_AT) -> StagedBoss:
	var boss := (load(path) as PackedScene).instantiate() as StagedBoss
	boss.spawn_wave = wave
	boss.position = at
	server.run.waves.enemy_container.add_child(boss)
	boss.apply_wave_scale(1.0, 1.0, 1.0, wave)
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	EventBus.enemy_spawned.emit(boss)
	await _frames(4)
	return boss


## Frames until the tree runs again.
func _sit_out() -> int:
	var frames := 0
	while get_tree().paused and frames < 900:
		await get_tree().process_frame
		frames += 1
	return frames


func _shows(sent: Array[Dictionary], name_of: String) -> Array:
	return sent.filter(func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SHOW and packet["what"][0] == name_of)


## What the server's run told to be drawn, shaken or sounded.
func _noises(sent: Array[Dictionary]) -> Array:
	var loud: Array = [&"screen_shake_requested", &"bulwark_sfx", &"camera_kick_requested"]
	var said := sent.filter(func(packet: Dictionary) -> bool:
		return packet["kind"] == CoopProtocol.Kind.SIGNAL and CoopRelay.SIGNALS[packet["index"]] in loud)
	return said.map(func(packet: Dictionary) -> String: return "%s %s" % [CoopRelay.SIGNALS[packet["index"]], packet["args"]]) \
			+ _shows(sent, "fx").map(func(packet: Dictionary) -> String: return str(packet["what"].slice(1, 3)))


## Those told from the call to stand on: what the blow itself set off came before it.
func _noises_of_the_shot(sent: Array[Dictionary]) -> Array:
	var call := _find(sent, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SHOW and packet["what"][0] == "boss_break")
	return _noises(sent.slice(call + 1)) if call >= 0 else []


## Breaks a boss's armour as the blow that empties it does.
func _break(boss: StagedBoss) -> void:
	boss.current_armor_hp = maxi(boss.current_armor_hp, 1)
	boss._start_armor_break_transition()


## Lets a standing end at once: the clock is still behind by the whole of it.
func _cut_scene() -> void:
	TimeManager.set(&"_scene_left", 0.02)


## What a player should find of a boss after its change.
func _state_of(boss: StagedBoss) -> Dictionary:
	return {"phase": boss.current_phase, "gear": boss.get(&"_gear_broken"), "stage": boss.get(&"stage"), "at": boss.global_position,
			"yaw": boss.rotation.y, "clip": String(boss.anim_player.current_animation) if boss.anim_player != null and not boss is DemonBoss else "",
			"shape": boss.get(&"shape"), "hp": float(boss.health.hp) / boss.health.max_hp}


## The server's side of one break, from the boss as it comes on to the first words after: {number, spawn, during, left,
## length, state, shown, after}. Watched to its end, or cut short.
func _record(server: Server, path: String, watched: bool, wave := ARMOURED_WAVE, breaks := Callable()) -> Dictionary:
	var line := server.transport as Line
	line.sent.clear()
	line.raw.clear()
	var boss := await _boss(server, path, wave)
	var born := _find(line.sent, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SPAWN and packet["unit"]["id"] == boss.coop_number())
	var record := {"number": boss.coop_number(), "spawn": line.raw[born] if born >= 0 else PackedByteArray(), "length": 0.0}
	line.sent.clear()
	line.raw.clear()
	if breaks.is_valid():
		await breaks.call(boss)
	else:
		_break(boss)
	for i in 240:
		if get_tree().paused:
			break
		await get_tree().process_frame
	await _frames(2)
	var called := _shows(line.sent, "boss_break")
	record["stood"] = get_tree().paused
	record["length"] = called[0]["what"][2] if called.size() == 1 else 0.0
	record["during"] = line.raw.duplicate()
	record["noises"] = _noises_of_the_shot(line.sent)
	record["last_is_snapshot"] = not line.sent.is_empty() and line.sent[-1]["kind"] == CoopProtocol.Kind.SNAPSHOT
	record["shown"] = line.sent[-1]["at"] if not line.sent.is_empty() else server.now
	record["true_length"] = Cutscene.timing_of(boss).length if get_tree().paused and boss.has_node(^"Model") else 0.0
	line.sent.clear()
	line.raw.clear()
	if not watched:
		_cut_scene()
	var frames := await _sit_out()
	await _frames(3)
	record["frames"] = frames
	record["noises"] += _noises(line.sent)
	record["left"] = line.raw.duplicate()
	record["state"] = _state_of(boss)
	boss.queue_free()
	await _frames(3)
	return record


## A player's machine is told of the boss and of its break. True when it then stands.
func _replay(client: CoopClient, record: Dictionary) -> bool:
	client._last_seq = -1
	client._events.clear()
	client._snapshots.clear()
	var shown: float = record["shown"]
	client.clock.start(shown)
	client._shown = shown
	client._on_packet(record["spawn"])
	client._run_events(shown)
	client.set_meta(&"before", client.clock.server_now())
	client.set_meta(&"started", CoopClock.real_now())
	for packet: PackedByteArray in record["during"]:
		client._on_packet(packet)
	client._run_events(shown)
	return get_tree().paused


## How far off the clock is from one that lost exactly what the server stood, since _replay.
func _clock_off(client: CoopClient, length: float) -> float:
	return client.clock.server_now() - float(client.get_meta(&"before")) - (CoopClock.real_now() - float(client.get_meta(&"started"))) + length


## The words the server sent after the standing, up to the last of them, are shown.
func _catch_up(client: CoopClient, record: Dictionary) -> void:
	for packet: PackedByteArray in record["left"]:
		client._on_packet(packet)
	if client._snapshots.is_empty():
		return
	client._shown = client._snapshots[-1]["at"]
	client._run_events(client._shown)
	client._show(client._shown)


func _clear_copies(client: CoopClient) -> void:
	for puppet: CoopPuppet in client.units.values():
		puppet.enemy.queue_free()
	client.units.clear()
	await _frames(3)


## Whether it is a boss of that map with an entrance of its own.
func _comes_on(path: String, map: StringName) -> bool:
	var home := "/cave/" if map == GameModeData.CAVE else "/demon/boss/" if map == GameModeData.DARK_POINT else "/inferno/" if map == GameModeData.INFERNO else "/enemy/"
	if not path.contains(home) or map == GameModeData.CAMPAIGN and path.contains("/demon/"):
		return false
	var unit := (load(path) as PackedScene).instantiate()
	# The Demon Lord's end is a scene of its own, which is not one of these.
	var is_one: bool = unit is StagedBoss and unit.data != null and ENTRANCE.has_entrance(unit) and not path.contains("demon_lord")
	unit.free()
	return is_one


func _stage() -> Node:
	return get_tree().get_first_node_in_group(StagedBoss.BREAK_STAGE)


func _is_boss_intro(packet: Dictionary) -> bool:
	if packet["kind"] != CoopProtocol.Kind.SIGNAL or packet["index"] != CoopRelay.SIGNALS.find(&"state_changed"):
		return false
	return packet["args"][0] == &"BOSS_INTRO"
#endregion


func test_entrance() -> void:
	print("[TEST] the fight stands for a boss that comes in")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var line := server.transport as Line
	# A line that has not answered for a while gets no more snapshots, but for this one.
	var behind: Array = range(50).map(func(_i: int) -> float: return server.now)
	server._peers[SEAT]["sent_at"] = behind
	line.sent.clear()
	line.raw.clear()
	server.run.waves.start_boss_intro()
	var boss := BULWARK.instantiate() as Enemy
	server.run.waves.enemy_container.add_child(boss)
	EventBus.enemy_spawned.emit(boss)
	await _frames(20)
	var standing := server.now
	assert_true(get_tree().paused, "the server stands")
	var sent: Array[Dictionary] = line.sent.duplicate()
	var raw: Array[PackedByteArray] = line.raw.duplicate()
	var intro := _find(sent, _is_boss_intro)
	var spawn := _find(sent, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SPAWN)
	var last: Dictionary = sent[-1] if not sent.is_empty() else {}
	assert_true(intro >= 0 and spawn >= 0, "it tells that the boss comes, and the boss (%d and %d of %d)" % [intro, spawn, sent.size()])
	assert_true(last.get("kind") == CoopProtocol.Kind.SNAPSHOT and absf(float(last.get("at", -1.0)) - standing) < 0.001,
			"and last a snapshot of the moment it stands at (%s, now %.3f)" % [last.get("at"), standing])
	await _frames(10)
	assert_true(server.now == standing and line.sent.size() == sent.size(), "after which nothing goes out while it stands")
	await TimeManager.boss_intro_finished
	await _frames(3)
	assert_true(server.now > standing, "then the fight goes on")
	await _close(server)

	var client := _open_guest(GameModeData.CAMPAIGN)
	await _frames(6)
	# A player's screen gets as far as the last snapshot, whose moment is as the packets carry it.
	var shown: float = last.get("at", standing)
	client.clock.start(shown)
	client._shown = shown
	if intro >= 0 and spawn >= 0:
		client._on_packet(raw[intro])
		client._run_events(client._shown)
		assert_true(get_tree().paused and client.units.is_empty(), "a player's machine stands on the word of it")
		client._on_packet(raw[spawn])
		var stage := get_tree().get_first_node_in_group(&"boss_entrance_stage")
		assert_true(client.units.size() == 1 and stage.playing, "and shows the boss that comes while it stands")
		# Without a pause there is no end to wait for.
		if get_tree().paused:
			await TimeManager.boss_intro_finished
		await _frames(2)
		assert_true(not get_tree().paused and not stage.playing, "to the end")
	await _close(client.run)
	client.run = null
	await _close(client)


func test_break() -> void:
	print("[TEST] a boss's armour gives way")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var line := server.transport as Line
	line.sent.clear()
	line.raw.clear()
	var boss := await _boss(server, "res://entities/enemy/bulwark.tscn")
	var born := _find(line.sent, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SPAWN)
	var spawn: PackedByteArray = line.raw[born] if born >= 0 else PackedByteArray()
	line.sent.clear()
	line.raw.clear()
	var number := boss.coop_number()
	assert_true(born >= 0 and number > 0 and not boss.armorless, "it is on the field with armour (%d)" % number)
	boss.take_damage(DamageInfo.new(boss.max_armor_hp, Enums.DamageType.PHYSICAL, null))
	await _frames(2)
	var standing := server.now
	var called := _shows(line.sent, "boss_break")
	var length: float = called[0]["what"][2] if called.size() == 1 else 0.0
	var timing := Cutscene.timing_of(boss)
	assert_true(get_tree().paused and called.size() == 1 and length > 3.0, "the server stands and says how long (%.2f s)" % length)
	var stage := get_tree().get_first_node_in_group(StagedBoss.BREAK_STAGE)
	assert_true(not stage.playing, "filming nothing itself")
	var during: Array[Dictionary] = line.sent.duplicate()
	var raw: Array[PackedByteArray] = line.raw.duplicate()
	assert_true(during[-1]["kind"] == CoopProtocol.Kind.SNAPSHOT and absf(during[-1]["at"] - standing) < 0.001
			and _find(during, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SHOW and packet["what"][0] == "boss_break") < during.size() - 1,
			"its last word is a snapshot of that moment, after the call to stand")
	line.sent.clear()
	var frames := await _sit_out()
	await _frames(3)
	assert_true(absf(frames / 60.0 - length) <= 0.1 and server.now > standing, "it stands as long and goes on (%.2f s)" % (frames / 60.0))
	assert_true(boss._gear_broken and not boss._gear.held_visible() and boss.current_phase != Enums.BossPhase.ARMORED,
			"the armour and the weapon are gone, the phase turned (%d)" % boss.current_phase)
	var clip_at: float = boss.anim_player.current_animation_position if String(boss.anim_player.current_animation).ends_with("/Break") else -1.0
	var left: Array[Dictionary] = line.sent.duplicate()
	var left_raw: Array[PackedByteArray] = line.raw.duplicate()
	var after := _find(left, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SNAPSHOT)
	assert_true(after >= 0 and absf(left[after]["at"] - standing) < 0.001, "one more snapshot of that moment leaves before the clock moves")
	assert_true(_noises_of_the_shot(during).is_empty() and _noises(left).is_empty(),
			"it tells no effect, shake or sound of the shot (%s, %s)" % [_noises_of_the_shot(during), _noises(left)])
	var there := {"at": boss.global_position, "yaw": boss.rotation.y, "clip": String(boss.anim_player.current_animation), "phase": boss.current_phase}
	await _close(server)

	var client := _open_guest(GameModeData.CAMPAIGN)
	await _frames(6)
	var shown: float = during[-1]["at"]
	client.clock.start(shown)
	client._shown = shown
	client._on_packet(spawn)
	client._run_events(shown)
	assert_true(client.units.has(number), "the player has the boss")
	var copy := client.units[number].enemy as StagedBoss
	var stood_yaw := copy.rotation.y
	var before := client.clock.server_now()
	var started := CoopClock.real_now()
	for i in raw.size():
		client._on_packet(raw[i])
	client._run_events(shown)
	stage = get_tree().get_first_node_in_group(StagedBoss.BREAK_STAGE)
	assert_true(get_tree().paused and stage.playing, "the player's machine stands and films it")
	await _frames(20)
	var bursts := get_tree().root.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node is BreakFx)
	assert_true(bursts.size() == 1, "with one effect of the break (%d)" % bursts.size())
	var press := InputEventKey.new()
	press.keycode = KEY_ESCAPE
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(60)
	assert_true(stage.playing and get_tree().paused, "no key ends it")
	var more := await _sit_out()
	assert_true(not stage.playing and not get_tree().paused, "it ends in the frame the room moves again")
	assert_true(absf((20 + 60 + more) / 60.0 - length) <= 0.15, "after as long as the server (%.2f s)" % ((20 + 60 + more) / 60.0))
	assert_true(absf(client.clock.server_now() - before - (CoopClock.real_now() - started) + length) <= 0.05,
			"its clock behind by what the server stood (%.3f)" % (client.clock.server_now() - before - (CoopClock.real_now() - started) + length))
	await _frames(40)
	assert_true(copy._gear_broken and not copy._gear.held_visible() and copy.current_phase == there["phase"],
			"its boss has lost the same (%d)" % copy.current_phase)
	assert_true(absf(angle_difference(copy.rotation.y, stood_yaw)) < 0.05, "and is turned back the way it stood before")
	# What the server sent from then on, up to the last of it.
	for packet in left_raw:
		client._on_packet(packet)
	client._shown = client._snapshots[-1]["at"]
	client._run_events(client._shown)
	client._show(client._shown)
	assert_true(copy.global_position.distance_to(there["at"]) < 0.5 and absf(angle_difference(copy.rotation.y, there["yaw"])) < 0.05,
			"then stands where the server's does, turned the same way (%.2f m, %.2f)" % [copy.global_position.distance_to(there["at"]), angle_difference(copy.rotation.y, there["yaw"])])
	await _close(client.run)
	client.run = null
	await _close(client)


func test_every_boss() -> void:
	print("[TEST] every boss of the four maps")
	for map in MAPS:
		var server := await _open_server(map)
		var records: Array[Dictionary] = []
		for path in CoopProtocol.UNIT_SCENES:
			# Viêm Long's two changes have their own test.
			if not _comes_on(path, map) or path == DRAGON:
				continue
			var record := await _record(server, path, records.is_empty())
			record["name"] = path.get_file().get_basename()
			records.append(record)
		await _close(server)
		var wrong_server: Array[String] = []
		for record in records:
			if not record["stood"] or record["length"] < 3.0 or absf(record["length"] - record["true_length"]) > 0.001 \
					or not record["last_is_snapshot"] or not record["noises"].is_empty():
				wrong_server.append("%s %s" % [record["name"], [record["stood"], record["length"], record["last_is_snapshot"], record["noises"]]])
		assert_true(not records.is_empty() and wrong_server.is_empty(), "%s: the server stands for each, quiet (%d bosses) %s" % [map, records.size(), wrong_server])

		var client := _open_guest(map)
		await _frames(6)
		var wrong: Array[String] = []
		for i in records.size():
			var record := records[i]
			var stands := _replay(client, record)
			var stage := _stage()
			var filmed: bool = stage.playing
			await _frames(20)
			var effects := get_tree().root.find_children("*", "Node3D", true, false).filter(
					func(node: Node) -> bool: return node is BreakFx).size()
			if i > 0:
				_cut_scene()
			var frames := 20 + await _sit_out()
			var ended: bool = not stage.playing and not get_tree().paused
			var off := _clock_off(client, record["length"])
			_catch_up(client, record)
			await _frames(2)
			var copy := client.units[record["number"]].enemy as StagedBoss
			var mine := _state_of(copy)
			var theirs: Dictionary = record["state"]
			var same: bool = mine["phase"] == theirs["phase"] and mine["gear"] == theirs["gear"] and mine["stage"] == theirs["stage"] \
					and mine["clip"] == theirs["clip"] and mine["at"].distance_to(theirs["at"]) < 0.5 \
					and absf(angle_difference(mine["yaw"], theirs["yaw"])) < 0.1 and absf(mine["hp"] - theirs["hp"]) <= 0.02
			if not (stands and filmed and effects == 1 and ended and absf(off) <= 0.05 and same) \
					or i == 0 and absf(frames / 60.0 - record["length"]) > 0.1:
				wrong.append("%s %s" % [record["name"], [stands, filmed, effects, ended, snappedf(off, 0.001), mine, theirs, frames / 60.0, record["length"]]])
			await _clear_copies(client)
			for node in get_tree().root.find_children("*", "Node3D", true, false):
				if node is BreakFx:
					node.queue_free()
			await _frames(2)
		assert_true(wrong.is_empty(), "%s: each is filmed once on a player's machine and left as the server has it %s" % [map, wrong])
		await _close(client.run)
		client.run = null
		await _close(client)
	await _test_dragon()
	await _test_slow_frames()


func _test_dragon() -> void:
	print("[TEST] Viêm Long's two changes")
	var server := await _open_server(GameModeData.INFERNO)
	var line := server.transport as Line
	line.sent.clear()
	line.raw.clear()
	var hero := server._peers[SEAT]["proxy"] as CoopHeroProxy
	hero.global_position = Vector3(8.0, 0.0, 3.0)
	var boss := (load(DRAGON) as PackedScene).instantiate() as StagedBoss
	boss.position = Vector3(30.0, 0.0, 0.0)
	server.run.waves.apply_wave_scale_to(boss, 30)
	server.run.waves.enemy_container.add_child(boss)
	EventBus.enemy_spawned.emit(boss)
	await _frames(4)
	var number := boss.coop_number()
	var born := _find(line.sent, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SPAWN and packet["unit"]["id"] == number)
	var spawn: PackedByteArray = line.raw[born] if born >= 0 else PackedByteArray()
	for i in 900:
		if boss.can_be_targeted():
			break
		await get_tree().physics_frame
	var records: Array[Dictionary] = []
	for scene: GDScript in [Rise, Fall]:
		line.sent.clear()
		line.raw.clear()
		var record := {"number": number, "spawn": spawn, "scene": scene}
		if scene == Rise:
			boss.take_damage(DamageInfo.new(9999999, Enums.DamageType.PHYSICAL, hero))
		else:
			# The stone that brings it down.
			for i in 1200:
				if boss.flying and not boss.untouchable:
					break
				await get_tree().physics_frame
			line.sent.clear()
			line.raw.clear()
			boss.mind.set(&"stones", boss.mind.STONES - 1)
			boss.mind.call(&"_on_stone")
		for i in 240:
			if get_tree().paused:
				break
			await get_tree().process_frame
		await _frames(2)
		var called := _shows(line.sent, "boss_break")
		record["length"] = called[0]["what"][2] if called.size() == 1 else 0.0
		record["plan"] = called[0]["what"][3] if called.size() == 1 else {}
		record["during"] = line.raw.duplicate()
		record["noises"] = _noises_of_the_shot(line.sent)
		record["shown"] = line.sent[-1]["at"]
		record["yaw"] = boss.rotation.y
		record["stood"] = get_tree().paused and absf(float(record["length"]) - scene.LENGTH) < 0.001
		line.sent.clear()
		line.raw.clear()
		var frames := await _sit_out()
		await _frames(3)
		record["frames"] = frames
		record["noises"] += _noises(line.sent)
		record["left"] = line.raw.duplicate()
		record["state"] = _state_of(boss)
		records.append(record)
	var rest: Vector3 = records[1]["plan"].get("rest", Vector3.INF)
	assert_true(records[0]["stood"] and records[1]["stood"] and records[0]["noises"].is_empty() and records[1]["noises"].is_empty(),
			"the server stands as long as each, quiet (%s %s)" % [records[0]["noises"], records[1]["noises"]])
	assert_true(records[0]["state"]["shape"] == 1 and records[0]["state"]["at"].y > 10.0, "it is up in its second shape after the first (%s)" % records[0]["state"]["at"])
	assert_true(records[1]["state"]["shape"] == 2 and rest != Vector3.INF and records[1]["state"]["at"].distance_to(rest) < 0.5,
			"and lies where the server said after the second (%s, %s)" % [records[1]["state"]["at"], rest])
	await _close(server)

	var client := _open_guest(GameModeData.INFERNO)
	await _frames(6)
	for i in records.size():
		var record := records[i]
		if i > 0:
			record["spawn"] = PackedByteArray()
		client._last_seq = -1
		client._events.clear()
		client._snapshots.clear()
		var shown: float = record["shown"]
		client.clock.start(shown)
		client._shown = shown
		if i == 0:
			client._on_packet(record["spawn"])
			client._run_events(shown)
		var before := client.clock.server_now()
		var started := CoopClock.real_now()
		for packet: PackedByteArray in record["during"]:
			client._on_packet(packet)
		client._run_events(shown)
		client._show(shown)
		var stage := _stage()
		assert_true(get_tree().paused and stage.playing, "the player's machine films change %d" % (i + 1))
		var frames := await _sit_out()
		var copy := client.units[number].enemy as StagedBoss
		var off := client.clock.server_now() - before - (CoopClock.real_now() - started) + float(record["length"])
		assert_true(not stage.playing and absf(frames / 60.0 - float(record["length"])) <= 0.1 and absf(off) <= 0.05,
				"for as long as the server stands (%.2f s, clock %.3f)" % [frames / 60.0, off])
		var ended_at := copy.global_position
		var ended_yaw := copy.rotation.y
		assert_true(copy.get(&"shape") == record["state"]["shape"] and ended_at.distance_to(record["state"]["at"]) < 0.5
				and absf(angle_difference(ended_yaw, record["state"]["yaw"] if i > 0 else record["yaw"])) < 0.05,
				"and leaves it in the server's shape, place and turn (%s %s %.2f, server %s %s %.2f)" % [copy.get(&"shape"), ended_at,
				ended_yaw, record["state"]["shape"], record["state"]["at"], record["state"]["yaw"]])
		# Every snapshot from the standing on, frame by frame: it never shows between the old place and the new.
		for packet: PackedByteArray in record["left"]:
			client._on_packet(packet)
		client._shown = shown
		var between := 0.0
		while not client._snapshots.is_empty() and client._shown <= client._snapshots[-1]["at"]:
			client._run_events(client._shown)
			client._show(client._shown)
			between = maxf(between, copy.global_position.distance_to(record["state"]["at"]))
			client._shown += 1.0 / 60.0
		assert_true(between < 1.5, "the words after it move it nowhere else (%.2f m)" % between)
		await _frames(10)
	await _close(client.run)
	client.run = null
	await _close(client)


func _test_slow_frames() -> void:
	print("[TEST] a player's machine at thirty frames a second")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var record := await _record(server, BULWARK.resource_path, false)
	await _close(server)
	var client := _open_guest(GameModeData.CAMPAIGN)
	await _frames(6)
	var stood: Array[float] = []
	for step: float in [1.0 / 60.0, 1.0 / 30.0]:
		TimeManager.set_process(false)
		_replay(client, record)
		var seconds := 0.0
		while get_tree().paused and seconds < 12.0:
			TimeManager.tick_boss_scene(step)
			seconds += step
			await get_tree().process_frame
		TimeManager.set_process(true)
		stood.append(seconds)
		await _clear_copies(client)
	assert_true(absf(stood[0] - stood[1]) <= 0.05 and absf(stood[0] - float(record["length"])) <= 0.05,
			"it stands the same seconds at sixty and at thirty frames (%s, %.2f)" % [stood, record["length"]])
	await _close(client.run)
	client.run = null
	await _close(client)


func test_armourless() -> void:
	print("[TEST] a boss without armour changes too")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var enraged := await _record(server, BULWARK.resource_path, false, 3, _enrage)
	assert_true(enraged["stood"] and enraged["length"] > 3.0, "one that loses its temper: the server stands (%.2f s)" % enraged["length"])
	await _close(server)
	server = await _open_server(GameModeData.DARK_POINT)
	var demon := ""
	for path in CoopProtocol.UNIT_SCENES:
		if demon.is_empty() and _comes_on(path, GameModeData.DARK_POINT):
			demon = path
	var turned := await _record(server, demon, false, 3, _wound)
	assert_true(turned["stood"] and turned["length"] > 3.0 and turned["state"]["stage"] == 2,
			"a demon at its mark: the server stands, and it turns (%.2f s, stage %s, %s)" % [turned["length"], turned["state"]["stage"], demon.get_file()])
	await _close(server)


func _enrage(boss: StagedBoss) -> void:
	boss.enter_enrage()


## Down to where a demon turns, once it is on the field.
func _wound(boss: StagedBoss) -> void:
	assert_true(boss.armorless, "the demon of wave 3 has no armour")
	for i in 900:
		if boss.current_state != Enums.EnemyState.SPAWN:
			break
		await get_tree().physics_frame
	boss.current_armor_hp = 0
	boss.current_core_hp = maxi(1, int((boss.max_armor_hp + boss.max_core_hp) * 0.2))


func test_two_and_none() -> void:
	print("[TEST] two bosses at once, and one that dies of it")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var line := server.transport as Line
	line.sent.clear()
	line.raw.clear()
	var one := await _boss(server, BULWARK.resource_path)
	var two := await _boss(server, BULWARK.resource_path, ARMOURED_WAVE, BOSS_AT + Vector3(0.0, 0.0, 6.0))
	var born: Array[PackedByteArray] = []
	for i in line.sent.size():
		if line.sent[i]["kind"] == CoopProtocol.Kind.SPAWN:
			born.append(line.raw[i])
	var numbers := [one.coop_number(), two.coop_number()]
	line.sent.clear()
	line.raw.clear()
	_break(one)
	_break(two)
	await _frames(3)
	var called := _shows(line.sent, "boss_break").map(func(packet: Dictionary) -> Array: return [packet["what"][1], packet["what"][2] > 0.0])
	assert_true(get_tree().paused and called == [[numbers[0], true], [numbers[1], false]], "one shot for the first, none for the second (%s)" % [called])
	var during: Array[PackedByteArray] = line.raw.duplicate()
	var shown: float = line.sent[-1]["at"]
	_cut_scene()
	await _sit_out()
	line.sent.clear()
	line.raw.clear()
	await _frames(240)
	var phases := [one.current_phase, two.current_phase]
	assert_true(two._gear_broken and not two._gear.held_visible() and one._gear_broken, "the second breaks where it is once the fight goes on")
	var left: Array[PackedByteArray] = line.raw.duplicate()
	one.queue_free()
	two.queue_free()
	await _frames(3)

	var dying := await _boss(server, BULWARK.resource_path)
	line.sent.clear()
	_break(dying)
	dying._on_died()
	await _frames(5)
	assert_true(not get_tree().paused and _shows(line.sent, "boss_break").all(func(packet: Dictionary) -> bool: return packet["what"][2] == 0.0),
			"a boss that dies in the frame it breaks stops nothing")
	await _close(server)

	var client := _open_guest(GameModeData.CAMPAIGN)
	await _frames(6)
	client.clock.start(shown)
	client._shown = shown
	client._last_seq = -1
	for packet in born:
		client._on_packet(packet)
	client._run_events(shown)
	for packet in during:
		client._on_packet(packet)
	client._run_events(shown)
	_cut_scene()
	await _sit_out()
	_catch_up(client, {"left": left})
	await _frames(3)
	var copies := [client.units[numbers[0]].enemy as StagedBoss, client.units[numbers[1]].enemy as StagedBoss]
	assert_true([copies[0].current_phase, copies[1].current_phase] == phases and copies[0]._gear_broken and copies[1]._gear_broken,
			"on a player's machine each copy turns with its own boss (%s, %s)" % [[copies[0].current_phase, copies[1].current_phase], phases])
	await _close(client.run)
	client.run = null
	await _close(client)


func test_hits_wait() -> void:
	print("[TEST] what players send while the fight stands")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var line := server.transport as Line
	var hero := server._peers[SEAT]["proxy"] as CoopHeroProxy
	var boss := await _boss(server, BULWARK.resource_path)
	var grunt := GRUNT.instantiate() as Enemy
	grunt.position = BOSS_AT + Vector3(0.0, 0.0, 2.0)
	server.run.waves.enemy_container.add_child(grunt)
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	EventBus.enemy_spawned.emit(grunt)
	await _frames(4)
	var number: int = server._id_of(grunt)
	# As one who has said it is in the fight.
	hero.flags = 0
	hero.silent = 0.0
	hero.global_position = grunt.global_position + Vector3(-1.0, 0.0, 0.0)
	_break(boss)
	await _frames(3)
	var had := [grunt.health.hp, boss.health.hp, hero.health.hp]
	var blow := DamageInfo.new(7, Enums.DamageType.PHYSICAL, hero)
	server._on_packet(SEAT, CoopProtocol.hit(number, server.now, server.now, hero.global_position, blow, false))
	server._on_packet(SEAT, CoopProtocol.effect(number, CoopProtocol.Effect.WOUND, 0.5, 5.0))
	await _frames(20)
	assert_true(get_tree().paused and [grunt.health.hp, boss.health.hp, hero.health.hp] == had and grunt.wound_timer <= 0.0,
			"nobody is hurt, wounded or otherwise, while it stands (%s)" % [[grunt.health.hp, had, grunt.wound_timer]])
	_cut_scene()
	await _sit_out()
	await _frames(2)
	var lost: int = had[0] - grunt.health.hp
	var wounded := grunt.wound_timer > 0.0
	await _frames(30)
	assert_true(wounded, "and the wound is laid then")
	assert_true(lost > 0 and had[0] - grunt.health.hp == lost, "the blow lands once as the fight goes on (%d, refused %s)" % [lost, server.stats["refused_why"]])
	line.sent.clear()
	await _close(server)


func test_late_word() -> void:
	print("[TEST] a word of the break that comes late")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var record := await _record(server, BULWARK.resource_path, false)
	await _close(server)
	var client := _open_guest(GameModeData.CAMPAIGN)
	await _frames(6)
	var length: float = record["length"]
	for late: float in [0.2, 1.0, length + 1.0]:
		client._last_seq = -1
		client._events.clear()
		client._snapshots.clear()
		client._shown = record["shown"]
		client.clock.start(record["shown"])
		client._on_packet(record["spawn"])
		client._run_events(client._shown)
		# The machine's clock is that much past the moment it was sent.
		client.clock.start(float(record["shown"]) + client.clock.buffer + late)
		var before := client.clock.server_now()
		var started := CoopClock.real_now()
		for packet: PackedByteArray in record["during"]:
			client._on_packet(packet)
		client._run_events(client._shown)
		var stands := get_tree().paused
		var filmed: bool = _stage().playing
		var frames := await _sit_out()
		var off := client.clock.server_now() - before - (CoopClock.real_now() - started) + length
		var copy := client.units[record["number"]].enemy as StagedBoss
		await _frames(2)
		var rest := maxf(0.0, length - late)
		assert_true(stands == (rest > 0.0) and filmed == (late <= CoopClient.TOO_LATE) and absf(frames / 60.0 - rest) <= 0.15,
				"%.1f s late: %s, %s (stands %.2f s)" % [late, "stands for the rest" if rest > 0.0 else "stands not at all",
				"filmed" if filmed else "not filmed", frames / 60.0])
		assert_true(absf(off) <= 0.05 and copy._gear_broken, "the clock is right and the armour gone (%.3f)" % off)
		await _clear_copies(client)
	await _close(client.run)
	client.run = null
	await _close(client)


func test_come_back() -> void:
	print("[TEST] somebody who comes in, or back, in the middle of a shot")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var line := server.transport as Line
	var boss := await _boss(server, BULWARK.resource_path)
	_break(boss)
	await _frames(60)
	line.sent.clear()
	line.raw.clear()
	server._on_packet(SEAT, CoopProtocol.resync())
	var kinds := line.sent.map(func(packet: Dictionary) -> int: return packet["kind"])
	var world := kinds.find(CoopProtocol.Kind.WORLD)
	var left: float = line.sent[world]["state"]["standing"] if world >= 0 else 0.0
	assert_true(CoopProtocol.Kind.FULL in kinds and left > 1.0 and CoopProtocol.Kind.SNAPSHOT in kinds,
			"who asks then is told everything at once, and for how long it still stands (%.2f s)" % left)
	var told: Array[PackedByteArray] = line.raw.duplicate()
	line.sent.clear()
	server._on_packet(SEAT, CoopProtocol.resync())
	assert_true(line.sent.is_empty(), "once a standing")
	_cut_scene()
	await _sit_out()
	boss.queue_free()
	await _close(server)

	var client := _open_guest(GameModeData.CAMPAIGN)
	await _frames(6)
	for again in 2:
		client._forget_fight()
		for packet in told:
			client._on_packet(packet)
		assert_true(get_tree().paused and client.units.size() >= 1 and not _stage().playing,
				"%s stands for the rest, with the units there and nothing filmed (%d)" % ["a newcomer" if again == 0 else "one whose line broke and is back", client.units.size()])
		if again == 0:
			await _frames(30)
			continue
		var frames := await _sit_out()
		assert_true(absf(frames / 60.0 - left) <= 0.15, "as long as the server still did (%.2f s)" % (frames / 60.0))
	client._forget_fight()
	await _frames(3)
	await _close(client.run)
	client.run = null
	await _close(client)
	await _test_word_before_world()


## Somebody who comes in just as the room begins to stand gets the word of it first, and then the world, which says how
## long it still stands.
func _test_word_before_world() -> void:
	for what: String in ["armour that gives way", "a boss that comes"]:
		var server := await _open_server(GameModeData.CAMPAIGN)
		var line := server.transport as Line
		var boss := await _boss(server, BULWARK.resource_path)
		line.sent.clear()
		line.raw.clear()
		var at_word := -1
		if what == "a boss that comes":
			server.run.waves.start_boss_intro()
			await _frames(60)
			at_word = _find(line.sent, _is_boss_intro)
		else:
			_break(boss)
			await _frames(60)
			at_word = _find(line.sent, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SHOW and packet["what"][0] == "boss_break")
		var word: PackedByteArray = line.raw[at_word]
		line.sent.clear()
		line.raw.clear()
		server._on_packet(SEAT, CoopProtocol.resync())
		var world := _find(line.sent, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.WORLD)
		var at: float = line.sent[world]["at"]
		var left: float = line.sent[world]["state"]["standing"]
		var told: Array[PackedByteArray] = line.raw.duplicate()
		TimeManager.set(&"_intro_left", minf(0.02, float(TimeManager.get(&"_intro_left"))))
		TimeManager.set(&"_scene_left", minf(0.02, float(TimeManager.get(&"_scene_left"))))
		await _sit_out()
		await _close(server)

		var client := _open_guest(GameModeData.CAMPAIGN)
		await _frames(6)
		client._forget_fight()
		client._on_packet(word)
		var started := CoopClock.real_now()
		for packet in told:
			client._on_packet(packet)
		assert_true(get_tree().paused and TimeManager._pause_requests.size() == 1 and not _stage().playing,
				"%s, told before the world: one standing, nothing filmed (%s)" % [what, TimeManager._pause_requests.keys()])
		var frames := await _sit_out()
		assert_true(not get_tree().paused and absf(frames / 60.0 - left) <= 0.15,
				"and goes on when the server does (%.2f s, the server %.2f)" % [frames / 60.0, left])
		var off := client.clock.server_now() - at - (CoopClock.real_now() - started) + left
		assert_true(absf(off) <= 0.05, "with its clock right (%.3f)" % off)
		TimeManager.reset()
		client._forget_fight()
		await _frames(3)
		await _close(client.run)
		client.run = null
		await _close(client)


func test_in_any_state() -> void:
	print("[TEST] whatever the player is doing")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var record := await _record(server, BULWARK.resource_path, false)
	await _close(server)
	var client := _open_guest(GameModeData.CAMPAIGN)
	await _frames(6)
	var table := CanvasLayer.new()
	table.layer = 60
	client.run.add_child(table)
	var commander := client.commander
	var camera := get_viewport().get_camera_3d()
	_replay(client, record)
	var stage := _stage()
	assert_true(stage.playing and not table.visible, "a table of cards is put away for the shot")
	var errors := _errors.count
	await _frames(40)
	var presses: Array[InputEvent] = []
	for action: StringName in [&"pause", &"interact", &"toggle_hud"]:
		var press := InputEventAction.new()
		press.action = action
		press.pressed = true
		presses.append(press)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	presses.append(touch)
	for press in presses:
		Input.parse_input_event(press)
		await _frames(3)
	assert_true(stage.playing and get_tree().paused and not table.visible and not ScreenManager.has_dialog(), "no key or touch ends it or opens anything")
	_cut_scene()
	await _sit_out()
	await _frames(2)
	assert_true(table.visible and get_viewport().get_camera_3d() == camera and _errors.count == errors, "then the table and the view are back as they were")
	await _clear_copies(client)
	var town := commander.get(&"town_state") as TownState
	var revive := commander.get(&"revive_state") as CommanderRevive
	for state: String in ["down", "in town", "held"]:
		commander.set(&"is_dead", state == "down")
		town.in_town = state == "in town"
		if state == "down":
			revive.counting = true
			revive.countdown_left = 10.0
		elif state == "held":
			commander.call(&"grab", commander)
		_replay(client, record)
		await _frames(120)
		if state == "down":
			assert_true(revive.counting and revive.countdown_left > 9.8, "the time until the fox is up stands too (%.2f s left)" % revive.countdown_left)
			revive.counting = false
		_cut_scene()
		await _sit_out()
		await _frames(2)
		assert_true(not stage.playing and not get_tree().paused and _errors.count == errors, "with the fox %s it plays all the same" % state)
		await _clear_copies(client)
	await _close(client.run)
	client.run = null
	await _close(client)


func test_given_up() -> void:
	print("[TEST] a run given up, and left, in the middle of a shot")
	var server := await _open_server(GameModeData.CAMPAIGN)
	var line := server.transport as Line
	var record := await _record(server, BULWARK.resource_path, false)
	var boss := await _boss(server, BULWARK.resource_path)
	_break(boss)
	await _frames(20)
	line.sent.clear()
	server._on_packet(SEAT, CoopProtocol.ask(CoopProtocol.Ask.ABANDON, 0.0, &"", &""))
	var ends := _find(line.sent, func(packet: Dictionary) -> bool: return packet["kind"] == CoopProtocol.Kind.SIGNAL and packet["index"] == CoopRelay.SIGNALS.find(&"run_ended"))
	assert_true(get_tree().paused and server.run.ended and ends >= 0, "the owner may give the run up while the room stands")
	_cut_scene()
	await _sit_out()
	await _close(server)

	var client := _open_guest(GameModeData.CAMPAIGN)
	await _frames(6)
	var camera := get_viewport().get_camera_3d()
	_replay(client, record)
	var stage := _stage()
	var hidden := client.run.find_children("*", "CanvasLayer", true, false).filter(func(layer: CanvasLayer) -> bool: return not layer.visible).size()
	var at_end: Array = []
	var ended := func(_result: StringName, _summary: Dictionary) -> void:
		at_end.append([stage.playing, get_tree().paused, get_viewport().get_camera_3d() == camera])
	EventBus.run_ended.connect(ended)
	client._on_packet(CoopProtocol.relayed((client._last_seq + 1) & 0xFFFF, record["shown"], CoopRelay.SIGNALS.find(&"run_ended"), [&"ABANDONED"]))
	EventBus.run_ended.disconnect(ended)
	assert_true(at_end == [[false, false, true]], "the shot is gone and the view back before the end is shown (%s, %d hidden before)" % [at_end, hidden])
	await _close(client.run)
	client.run = null
	await _close(client)
	client = _open_guest(GameModeData.CAMPAIGN)
	await _frames(6)
	_replay(client, record)
	assert_true(get_tree().paused, "standing again")
	await _close(client.run)
	client.run = null
	assert_true(not get_tree().paused, "leaving for the menu leaves nothing standing")
	await _close(client)


func test_timing() -> void:
	print("[TEST] the length counted is the length of a game of one")
	var field := Node3D.new()
	add_child(field)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(160.0, 1.0, 160.0)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	field.add_child(floor_body)
	field.add_child((load("res://entities/projectile/projectile_pool.tscn") as PackedScene).instantiate())
	var hero := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate() as CharacterBody3D
	field.add_child(hero)
	var manager := WaveManager.new()
	var fixed := {3: &"gatebreaker", 6: &"white_bone", 9: &"iron_wall", 12: &"stinger", 15: &"butcher", 18: &"night_blade"}
	for wave: int in fixed:
		manager.fixed_bosses[wave] = fixed[wave]
	manager.process_mode = Node.PROCESS_MODE_DISABLED
	field.add_child(manager)
	var cases: Array = []
	for path in CoopProtocol.UNIT_SCENES:
		if path == DRAGON or not MAPS.any(func(map: StringName) -> bool: return _comes_on(path, map)):
			continue
		if path.ends_with("/bulwark.tscn"):
			cases.append_array([[path, 3], [path, 9], [path, 15]])
		elif path.ends_with("/skeletal_centipede.tscn"):
			cases.append_array([[path, 6], [path, 12], [path, 18]])
		else:
			cases.append([path, 9])
	var wrong: Array[String] = []
	var worst := 0.0
	for entry: Array in cases:
		var ground := Node3D.new()
		ground.process_mode = Node.PROCESS_MODE_PAUSABLE
		field.add_child(ground)
		hero.global_position = Vector3(0.0, 0.1, 0.0)
		var boss := (load(entry[0]) as PackedScene).instantiate() as StagedBoss
		boss.spawn_wave = entry[1]
		boss.position = Vector3(14.0, 0.05, 0.0)
		ground.add_child(boss)
		boss.apply_wave_scale(1.0, 1.0, 1.0, entry[1])
		boss.spawn_grace = false
		boss.is_in_spawn_zone = false
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 14.0
		ground.add_child(camera)
		camera.global_position = Vector3(14.0, 20.0, 14.0)
		camera.look_at(Vector3(14.0, 0.0, 0.0))
		camera.make_current()
		var stage := Cutscene.new()
		stage.add_to_group(StagedBoss.BREAK_STAGE)
		ground.add_child(stage)
		await _frames(20)
		boss.armorless = false
		boss.phase_broken = false
		boss.current_phase = Enums.BossPhase.ARMORED
		_break(boss)
		for i in 10:
			if stage.playing:
				break
			await get_tree().process_frame
		var counted: float = Cutscene.timing_of(boss).length if stage.playing else 0.0
		var real := 0.0
		while stage.playing:
			real = stage._time
			await get_tree().process_frame
		worst = maxf(worst, absf(counted - real))
		if counted <= 0.0 or absf(counted - real) > 0.06:
			wrong.append("%s w%d %.3f %.3f" % [(entry[0] as String).get_file(), entry[1], counted, real])
		ground.queue_free()
		await _frames(3)
	field.queue_free()
	await _frames(3)
	assert_true(cases.size() >= 20 and wrong.is_empty(), "for %d bosses the count is within %.3f s of the shot %s" % [cases.size(), worst, wrong])
	await _test_dragon_timing()


func _test_dragon_timing() -> void:
	var run := INFERNO_RUN.instantiate()
	add_child(run)
	run.process_mode = Node.PROCESS_MODE_PAUSABLE
	await _frames(20)
	ScreenManager.close_all_dialogs()
	var stage := _stage()
	run.get_node(^"CheatPanel").fight_wave(GameConfig.victory_wave)
	for i in 1800:
		var found := get_tree().get_first_node_in_group(&"boss") as Enemy
		if found != null and found.can_be_targeted():
			break
		ScreenManager.close_all_dialogs()
		await get_tree().physics_frame
	var boss := get_tree().get_first_node_in_group(&"boss") as StagedBoss
	var hero := get_tree().get_first_node_in_group(&"commander")
	boss.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL, hero))
	for scene: GDScript in [Rise, Fall]:
		if scene == Fall:
			for i in 1200:
				if boss.get(&"flying") and not boss.get(&"untouchable"):
					break
				await get_tree().physics_frame
			boss.mind.set(&"stones", boss.mind.STONES - 1)
			boss.mind.call(&"_on_stone")
		for i in 240:
			if stage.playing:
				break
			await get_tree().process_frame
		var counted: float = Cutscene.timing_of(boss).length if stage.playing else 0.0
		var real := 0.0
		while stage.playing:
			real = stage._time
			await get_tree().process_frame
		assert_true(counted == scene.LENGTH and absf(counted - real) <= 0.06, "Viêm Long's %s: %.3f counted, %.3f filmed" % [scene.STYLE, counted, real])
	run.queue_free()
	await _frames(3)
