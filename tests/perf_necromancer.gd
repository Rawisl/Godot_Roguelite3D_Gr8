extends Node3D
## Frame-time probe for the Necromancer: casts every skill once on a fresh launch ("cold") and once
## more with a new boss ("again"), in the arena's light, and prints the worst frame of each. The gap
## between the two is what a first cast costs. A dev tool, not a test: it needs a real window.
##
##   godot --path . --rendering-driver opengl3_angle --disable-vsync res://tests/perf_necromancer.tscn -- --warmup
##
## --only=star_rain,phantom_combo runs just those. Every frame over 20 ms is printed with when it
## came and how much of it was script (process and physics) rather than drawing.
## --warmup draws the game's shader warm-up list first, as a run has by wave 30 (without it the
## first pass shows the raw compile cost). Start it with APPDATA pointing at an empty folder, or the
## shader cache of an earlier run hides the cost.

const NECRO_SCENE: PackedScene = preload("res://entities/enemy/necromancer/necromancer.tscn")
const WARMUP_LIST: ShaderWarmupList = preload("res://art/warmup/web_shader_warmup.tres")
const STAGE_SCRIPT := preload("res://tools/necromancer_preview/necro_stage.gd")
## Frames longer than this are counted as hitches.
const HITCH_MS := 33.4
const SPEED := 2.0

## name, the move to start, game seconds to watch.
const SKILLS := [
	[&"staff_laser", 3.0], [&"shield", 2.0], [&"meteor", 5.0], [&"star_rain", 5.0], [&"summon", 2.5],
	[&"phantom_combo", 5.5], [&"phantom_slam", 2.5], [&"poison_cloud", 6.0], [&"teleport", 3.0],
	[&"vortex", 3.0], [&"big_laser", 4.0], [&"stage_change", 17.0], [&"slam_stage_2", 3.5],
	[&"last_stand", 9.5], [&"death", 2.5],
]

var _stage: Node3D
var _results := {}
var _last_usec := 0
var _only := PackedStringArray()
var _watching := ""
var _pre_draw := 0
var _post_draw := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Engine.max_fps = 0
	for arg in args:
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=").split(",")
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre_draw = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: _post_draw = Time.get_ticks_usec())
	_stage = STAGE_SCRIPT.new()
	add_child(_stage)
	await _frames(10)
	if "--warmup" in args:
		var started := Time.get_ticks_usec()
		var warmup := ShaderWarmup.new()
		var list := WARMUP_LIST.duplicate() as ShaderWarmupList
		list.deferred_paths = PackedStringArray()
		list.ui_scenes = PackedStringArray()
		warmup.list = list
		warmup.items_per_frame = 8
		var seen := [0]
		warmup.progress.connect(func(done: int, total: int) -> void:
			if done - seen[0] >= 40 or done >= total:
				seen[0] = done
				print("PERF warmup %d/%d at %.1f s" % [done, total, (Time.get_ticks_usec() - started) / 1000000.0]))
		_stage.add_child(warmup)
		await warmup.finished
		print("PERF warmup took %.1f s" % ((Time.get_ticks_usec() - started) / 1000000.0))
	await _frames(60)
	Engine.time_scale = SPEED
	for pass_name in ["cold", "again"]:
		await _run_pass(pass_name)
	Engine.time_scale = 1.0
	_print_table()
	get_tree().quit()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _run_pass(pass_name: String) -> void:
	var spawn := await _measure(0.5, func() -> void: _stage.spawn_boss())
	_results[["spawn", pass_name]] = spawn
	for skill: Array in SKILLS:
		var action: StringName = skill[0]
		if not _only.is_empty() and not String(action) in _only:
			continue
		_watching = "%s %s" % [pass_name, action]
		_stage.reset_commander()
		print("PERF .. %s %s" % [pass_name, action])
		var stats := await _measure(float(skill[1]), func() -> void: _cast(action))
		_results[[String(action), pass_name]] = stats
	_stage.clear_boss()
	await _frames(60)


func _cast(action: StringName) -> void:
	var boss: Necromancer = _stage.boss
	match action:
		&"stage_change":
			boss.cancel_all_moves()
			boss.take_damage(DamageInfo.true_damage(boss.health.hp + 1))
		&"slam_stage_2":
			_stage.cast(NecromancerBrain.PHANTOM_SLAM)
		&"last_stand":
			boss.cancel_all_moves()
			boss.import_hp_state({"core": int(boss.max_core_hp * 0.52)})
			boss.take_damage(DamageInfo.true_damage(int(boss.health.max_hp * 0.03)))
		&"death":
			boss.cancel_all_moves()
			boss.take_damage(DamageInfo.true_damage(boss.health.hp + 1))
		_:
			_stage.cast(action)


## Runs trigger, then watches the frames for game_seconds.
func _measure(game_seconds: float, trigger: Callable) -> Dictionary:
	await _frames(8)
	_last_usec = Time.get_ticks_usec()
	var times: Array[float] = []
	var game := 0.0
	trigger.call()
	while game < game_seconds:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - _last_usec) / 1000.0)
		var previous := _last_usec
		_last_usec = now
		game += get_process_delta_time()
		if times.back() > 20.0:
			# The last frame: its scripts ran up to the draw, the draw ended at post_draw, and the
			# rest (physics, events, the swap) came between that and this frame.
			print("PERF hitch %s: %.1f ms at %.2f s (scripts %.1f, draw %.1f, between %.1f)" % [_watching, times.back(),
					game, (_pre_draw - previous) / 1000.0, (_post_draw - _pre_draw) / 1000.0, (now - _post_draw) / 1000.0])
	var sorted := times.duplicate()
	sorted.sort()
	var hitches := 0
	var lost := 0.0
	for t in times:
		if t > HITCH_MS:
			hitches += 1
			lost += t
	return {"worst": sorted.back(), "median": sorted[sorted.size() / 2], "hitches": hitches, "lost": lost}


func _print_table() -> void:
	print("PERF renderer=%s driver=%s gpu=%s" % [RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name()])
	print("PERF %-14s | cold worst  hitches | again worst  hitches | median" % "skill")
	var names := ["spawn"]
	for skill: Array in SKILLS:
		names.append(String(skill[0]))
	for n: String in names:
		if not _results.has([n, "cold"]):
			continue
		var cold: Dictionary = _results[[n, "cold"]]
		var again: Dictionary = _results[[n, "again"]]
		print("PERF %-14s | %7.1f ms  %3d     | %7.1f ms  %3d     | %.1f ms" % [n, cold.worst, cold.hitches,
				again.worst, again.hitches, again.median])
