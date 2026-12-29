extends Node
## Frame-time probe of the dark point map, along the way a player takes: the boot warm-up, the run opening behind its fade,
## then every demon and every move of a boss, each once ("cold") and once more ("again"). The gap between the two is what a
## first time costs. A dev tool, not a test: it needs a real window.
##
##   godot --path . --rendering-driver opengl3_angle --disable-vsync res://tests/perf_dark_point.tscn -- --only=demons,black_dragon
##
## --only=a,b      just those: demons, the id of a boss, load (what a frame costs with a crowd), or lamp (a crowd's shells
##                 torn by a soul lamp and the lamp burst, on the dark map)
## --once          leaves the second go out
## --wave=5        plays the intro of that boss wave first, as the run does before its boss
## --allatboot     draws the map's own files at boot, as if it had no RunWarmup
## --noboot        takes the boot warm-up as done: quicker, but what every map shares then compiles in the fight
## --nowarm        warms nothing at all, for load, where only the steady frame counts
##
## Every frame over HITCH_MS is printed with what was on and what had just come. Start it with APPDATA pointing at an empty
## folder, or the shader cache of an earlier run hides the cost. The driver may keep a cache of its own on top; ANGLE
## (opengl3_angle) compiles anew each time, so its numbers are the ones to compare.

const HITCH_MS := 33.4
const SPEED := 2.0
## Game seconds a demon is watched.
const DEMON_SECONDS := 6.0
## Most game seconds a move is watched.
const MOVE_SECONDS := 12.0


func _ready() -> void:
	# It has to outlive the scene change that opens the run.
	var probe := Probe.new()
	get_tree().root.add_child.call_deferred(probe)


class Probe extends Node:
	const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")

	var _only := PackedStringArray()
	var _last_usec := 0
	var _what := ""
	var _worst := 0.0
	var _over := 0
	var _lost := 0.0
	var _frames_ms: PackedFloat32Array = []
	var _watch := false
	var _level: Node3D
	var _hero: CharacterBody3D
	var _rows: Array[String] = []
	## What was drawn anew this frame and the one before, to name what a slow frame waited for.
	var _came := [[], []]


	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		Engine.max_fps = 0
		SaveManager.can_write = false
		var args := OS.get_cmdline_user_args()
		var intro := 0
		var turns: Array[String] = ["cold"]
		if not "--once" in args:
			turns.append("again")
		for arg in args:
			if arg.begins_with("--only="):
				_only = arg.trim_prefix("--only=").split(",")
			elif arg.begins_with("--wave="):
				intro = int(arg.trim_prefix("--wave="))
		if "--nowarm" in args:
			ScreenManager._shaders_warmed = true
			ScreenManager.late_warmup.list = null
		if "--allatboot" in args:
			ScreenManager.shader_warmup_list.run_warmups = []
		for i in 5:
			await get_tree().process_frame
		var began := Time.get_ticks_usec()
		ScreenManager.start_preload()
		ScreenManager.finish_preload()
		_say("preload %.1f s" % _since(began))
		if "--noboot" in args:
			ScreenManager._boot_warmed_shadow = int(QualitySettings.current(&"shadow_quality"))
			ScreenManager._boot_warmed_scaled = ScreenManager._is_scaled()
		if not ("--noboot" in args or "--nowarm" in args):
			began = Time.get_ticks_usec()
			await ScreenManager.warm_at_boot()
			_say("boot warm-up %.1f s" % _since(began))
		began = Time.get_ticks_usec()
		var packed := load(RunLoader.DARK_POINT_SCENE) as PackedScene
		await ScreenManager.change_scene(RunLoader.DARK_POINT_SCENE, packed)
		_say("run opened %.1f s" % _since(began))
		await _set_up()
		if intro > 0:
			await _play_intro(intro)
		_watch = true
		get_tree().node_added.connect(_note)
		for node in get_tree().root.find_children("*", "", true, false):
			_watch_shown(node)
		if "load" in _only:
			await _load()
		if "lamp" in _only:
			for turn in turns:
				await _lamp(turn)
		if _wants("demons"):
			for id: StringName in DarkPointGame.DEMONS:
				for turn in turns:
					await _demon(id, turn)
		for id: StringName in DarkPointGame.BOSSES:
			if _wants(id):
				began = Time.get_ticks_usec()
				await ScreenManager.late_warmup._draw_boss(id)
				_say("%s drawn ahead in %.1f s" % [id, _since(began)])
				for turn in turns:
					await _boss(id, turn)
		_watch = false
		for row in _rows:
			print(row)
		_say("done")
		get_tree().quit()


	func _wants(what: String) -> bool:
		return _only.is_empty() or what in _only


	static func _since(usec: int) -> float:
		return (Time.get_ticks_usec() - usec) / 1000000.0


	func _say(text: String) -> void:
		print("PERF ", text)


	func _set_up() -> void:
		var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
		waves.process_mode = Node.PROCESS_MODE_DISABLED
		_hero = get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
		for i in 300:
			if _hero != null:
				break
			await get_tree().process_frame
			_hero = get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
		_level = DarknessRule.find(get_tree()).get_parent() as Node3D
		# The lamps rest on a lit map.
		if not "lamp" in _only:
			DarknessRule.find(get_tree()).light_map()
		_hero.global_position = _at(30.0, 85.0)
		await get_tree().create_timer(2.0, true, false, true).timeout


	func _play_intro(wave: int) -> void:
		var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
		waves.current_wave = wave
		TimeManager.begin_boss_intro()
		EventBus.boss_intro_started.emit(waves.get_boss_id(wave), wave)
		_begin("intro %d" % wave)
		var began := Time.get_ticks_usec()
		await get_tree().create_timer(1.0, true, false, true).timeout
		while TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO) or TimeManager.has_pause_reason(TimeManager.REASON_WARMUP):
			await get_tree().process_frame
		_say("intro of wave %d took %.1f s, boss %s" % [wave, _since(began), waves.get_boss_id(wave)])


	static func _at(metres: float, degrees: float) -> Vector3:
		return Vector3(cos(deg_to_rad(degrees)), 0.0, sin(deg_to_rad(degrees))) * metres


	func _heal() -> void:
		_hero.health.max_hp = 100000
		_hero.health.hp = 100000


	## What a frame costs with ever more demons in the fight: the map alone, then one, two and three of each kind.
	func _load() -> void:
		var screen := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(screen, true)
		for crowd in 4:
			if crowd > 0:
				for id: StringName in DarkPointGame.DEMONS:
					var unit := DarkPointGame.DEMONS[id].instantiate() as Enemy
					unit.position = _at(33.0, randf_range(60.0, 110.0))
					unit.lane_path = _level.get_node(^"LaneCurve3") as Path3D
					_level.add_child(unit)
					unit.apply_wave_scale(50.0, 1.0, 1.0, 1)
					unit.spawn_grace = false
					unit.is_in_spawn_zone = false
				Enemy.invalidate_node_cache()
			_heal()
			for i in 60:
				await get_tree().process_frame
			var sums := [0.0, 0.0, 0.0, 0.0, 0.0]
			var began := Time.get_ticks_usec()
			for i in 300:
				await get_tree().process_frame
				_heal()
				sums[0] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
				sums[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
				sums[2] += RenderingServer.viewport_get_measured_render_time_cpu(screen)
				sums[3] += RenderingServer.viewport_get_measured_render_time_gpu(screen)
				sums[4] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			_say("load %d demons: frame %.1f ms, process %.1f, physics tick %.1f, render cpu %.1f, render gpu %.1f, %d draw calls, %d nodes" % [crowd * 12,
					_since(began) * 1000.0 / 300.0, sums[0] / 300.0, sums[1] / 300.0, sums[2] / 300.0, sums[3] / 300.0, sums[4] / 300.0,
					get_tree().get_node_count()])
		get_tree().call_group(&"enemy", &"queue_free")


	## A soul lamp catches with 24 demons round it, then bursts.
	func _lamp(turn: String) -> void:
		var lamp := SoulLamps.find(get_tree()).lamps()[0]
		_hero.global_position = lamp.global_position + Vector3(2.0, 0.1, 0.0)
		var ids := DarkPointGame.DEMONS.keys()
		var units: Array[Enemy] = []
		for i in 24:
			var unit := DarkPointGame.DEMONS[ids[i % 10]].instantiate() as Enemy
			unit.position = lamp.global_position + Vector3(4.0 + (i % 6) * 1.6, 0.0, -3.0 + (i / 6) * 1.6)
			_level.add_child(unit)
			unit.apply_wave_scale(50.0, 1.0, 1.0, 1)
			unit.spawn_grace = false
			unit.is_in_spawn_zone = false
			units.append(unit)
		Enemy.invalidate_node_cache()
		_heal()
		await _run_for(2.0)
		_begin("lamp idle %s" % turn)
		await _run_for(1.0)
		_end()
		_begin("lamp catches %s" % turn)
		lamp.add_fire(32.0)
		await _run_for(1.5)
		_end()
		_hero.global_position = lamp.global_position + Vector3(2.0, 0.1, 0.0)
		await get_tree().process_frame
		await get_tree().process_frame
		_begin("lamp bursts %s" % turn)
		if not lamp.burst():
			_say("the lamp did not burst")
		await _run_for(4.0)
		_end()
		for unit in units:
			if is_instance_valid(unit):
				unit.queue_free()
		await _run_for(1.0)


	func _demon(id: StringName, turn: String) -> void:
		_heal()
		_begin("%s %s" % [id, turn])
		var unit := DarkPointGame.DEMONS[id].instantiate() as Enemy
		unit.position = _hero.global_position + Vector3(5.0, 0.0, 0.0)
		_level.add_child(unit)
		unit.apply_wave_scale(1.0, 1.0, 1.0, 1)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		Enemy.invalidate_node_cache()
		await _run_for(DEMON_SECONDS)
		if is_instance_valid(unit) and not unit.is_dead:
			unit.health.died.emit()
		await _run_for(2.0)
		_end()


	func _boss(id: StringName, turn: String) -> void:
		_begin("%s spawn %s" % [id, turn])
		var boss := DarkPointGame.BOSSES[id].instantiate() as DemonBoss
		boss.position = _at(30.0, 72.0)
		boss.lane_path = _level.get_node(^"LaneCurve3") as Path3D
		boss.set_ai_seed(7)
		_level.add_child(boss)
		boss.apply_wave_scale(1.0, 1.0, 1.0, 15)
		boss.spawn_grace = false
		boss.is_in_spawn_zone = false
		boss.change_state(Enums.EnemyState.ADVANCE)
		boss._rest = 100000.0
		Enemy.invalidate_node_cache()
		await _run_for(1.5)
		_end()
		for m: DemonBossMove in boss.boss().moves:
			_heal()
			_hero.global_position = _at(30.0, 85.0)
			_begin("%s %s %s" % [id, m.id, turn])
			boss.stage = maxi(boss.stage, m.first_stage)
			if boss.start_move_id(m.id, _hero):
				var left := MOVE_SECONDS
				while boss.move != null and left > 0.0:
					Engine.time_scale = SPEED if not TimeManager.is_hit_stopped() else Engine.time_scale
					await get_tree().process_frame
					left -= get_process_delta_time()
				boss.stop_attack_sequence()
			await _run_for(0.6)
			_end()
		_begin("%s death %s" % [id, turn])
		boss.kill_as_commander()
		await _run_for(6.0)
		_end()
		if is_instance_valid(boss):
			boss.queue_free()
		get_tree().call_group(&"enemy", &"queue_free")
		await _run_for(0.5)


	func _run_for(seconds: float) -> void:
		var left := seconds
		while left > 0.0:
			if not TimeManager.is_hit_stopped():
				Engine.time_scale = SPEED
			await get_tree().process_frame
			left -= get_process_delta_time()


	func _begin(what: String) -> void:
		_what = what
		_worst = 0.0
		_over = 0
		_lost = 0.0
		_frames_ms = []


	func _end() -> void:
		var sorted := Array(_frames_ms)
		sorted.sort()
		var middle: float = sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0
		_rows.append("ROW|%s|%.1f|%d|%.0f|%.1f" % [_what, _worst, _over, _lost, middle])
		_what = ""


	func _process(_delta: float) -> void:
		var now := Time.get_ticks_usec()
		var ms := (now - _last_usec) / 1000.0
		_last_usec = now
		var came := ", ".join(_came[1] + _came[0])
		_came = [[], _came[0]]
		if not _watch or _what.is_empty():
			return
		_frames_ms.append(ms)
		_worst = maxf(_worst, ms)
		if ms > HITCH_MS:
			_over += 1
			_lost += ms
			print("HITCH %.0f ms during %s (process %.0f, physics %.0f): %s" % [ms, _what, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
					Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, came.left(400)])


	## Notes a node each time it shows after it was hidden.
	func _watch_shown(node: Node) -> void:
		if (node is VisualInstance3D or node is CanvasItem) and not node.visibility_changed.is_connected(_note_shown.bind(node)):
			node.visibility_changed.connect(_note_shown.bind(node))


	func _note_shown(node: Node) -> void:
		if node.is_visible_in_tree():
			_came[0].append("+" + node.name)


	func _note(node: Node) -> void:
		_watch_shown(node)
		if node is Light3D or node is GeometryInstance3D:
			var look: Material = (node as GeometryInstance3D).material_override if node is GeometryInstance3D else null
			_came[0].append(String(node.name) + ("" if look == null else ":" + look.resource_path.get_file()))
