extends Node
## What a frame costs with ever more units around the commander, on the arena map: with every pose shown each frame
## and every unit thinking each tick ("before"), with CrowdAnimator at work ("poses"), and with CrowdTicks as well
## ("now"), in turns, so a machine that slows down slows all. A dev tool, not a test: it needs a real window.
##
##   godot --path . --rendering-driver opengl3_angle --disable-vsync --fixed-fps 60 res://tests/perf_crowd.tscn
##
## --counts=0,35,70,120   how many units, one after the other
## --frames=110           frames measured for each row
## --turns=2              times each of the three is measured
##
## opengl3_angle is what a browser on Windows draws with. --fixed-fps 60 makes every frame one physics tick, so the
## rows add up to the cost of one frame of a game that runs at 60. Compare rows of one run on mains power only: on
## battery the processor runs at a fraction of its speed.

const KINDS: Array[String] = ["grunt", "grunt", "grunt", "grunt", "archer", "archer", "brute", "knight", "undead", "undead"]
const RADIUS_MIN := 3.0
const RADIUS_MAX := 15.0


## Takes the run's saves and forgets them, so neither the real save nor a notice about it comes into this.
class NoSave extends SaveRepository:
	func save_data(_envelope: Dictionary) -> Error:
		return OK


func _ready() -> void:
	# It has to outlive the scene change that opens the run.
	get_tree().root.add_child.call_deferred(Probe.new())


## Notes when it is reached in a tick or in a frame.
class Mark extends Node:
	var tick := 0
	var frame := 0

	func _init(priority: int) -> void:
		process_mode = PROCESS_MODE_ALWAYS
		process_priority = priority
		process_physics_priority = priority

	func _physics_process(_delta: float) -> void:
		tick = Time.get_ticks_usec()

	func _process(_delta: float) -> void:
		frame = Time.get_ticks_usec()


class Probe extends Node:
	var _counts: Array[int] = [0, 35, 70, 120]
	var _frames := 110
	var _turns := 2
	var _first := Mark.new(-100000)
	var _last := Mark.new(100000)
	var _hero: CharacterBody3D
	var _holder: Node3D
	var _units: Array[Enemy] = []
	var _homes: Dictionary[Enemy, Vector3] = {}
	var _random := RandomNumberGenerator.new()
	## Of the frame drawn last, in ms.
	var _tick_ms := 0.0
	var _process_ms := 0.0


	func _ready() -> void:
		process_mode = PROCESS_MODE_ALWAYS
		Engine.max_fps = 0
		SaveManager.set_repository(NoSave.new())
		_random.seed = 7
		for arg in OS.get_cmdline_user_args():
			var parts := arg.trim_prefix("--").split("=", true, 1)
			var value := parts[1] if parts.size() > 1 else ""
			match parts[0]:
				"counts": _counts.assign(Array(value.split(",")).map(func(text: String) -> int: return int(text)))
				"frames": _frames = int(value)
				"turns": _turns = int(value)
		add_child(_first)
		add_child(_last)
		# All marks belong to the same frame here.
		RenderingServer.frame_pre_draw.connect(func() -> void:
			_tick_ms = (_first.frame - _first.tick) / 1000.0
			_process_ms = (_last.frame - _first.frame) / 1000.0)
		for i in 5:
			await get_tree().process_frame
		await _open_run()
		for count in _counts:
			for turn in _turns:
				for what: String in ["before", "poses", "now"]:
					_set_spread(what != "before", what == "now")
					# Some die on the way; every row gets the same number.
					await _fill(count)
					await _go_home()
					await _measure(what, count)
		get_tree().quit()


	func _open_run() -> void:
		ScreenManager.warm_shaders_on_first_run = false
		RunLoader.hand_over(RunLoader.build_config({}, 1))
		get_tree().change_scene_to_file(RunLoader.RUN_SCENE)
		for i in 60:
			await get_tree().process_frame
		get_tree().get_first_node_in_group(&"wave_manager").process_mode = PROCESS_MODE_DISABLED
		_hero = get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
		_holder = get_tree().current_scene.get_node(^"Gameplay/Enemy") as Node3D
		var lane := get_tree().get_first_node_in_group(&"lane_curve") as Path3D
		_hero.global_position = lane.to_global(lane.curve.sample_baked(lane.curve.get_baked_length() * 0.55)) + Vector3.UP * 0.2
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		await _wait(120)


	func _wait(count: int) -> void:
		for i in count:
			_hero.health.max_hp = 1000000
			_hero.health.hp = 1000000
			await get_tree().process_frame


	func _fill(count: int) -> void:
		_units.assign(_units.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and not unit.is_dead))
		while _units.size() < count:
			var unit := (load("res://entities/enemy/%s.tscn" % KINDS[_units.size() % KINDS.size()]) as PackedScene).instantiate() as Enemy
			var way := Vector3.FORWARD.rotated(Vector3.UP, _random.randf() * TAU) * _random.randf_range(RADIUS_MIN, RADIUS_MAX)
			unit.position = NavigationServer3D.map_get_closest_point(_hero.get_world_3d().navigation_map, _hero.global_position + way)
			_homes[unit] = unit.position
			_holder.add_child(unit)
			# They live through every row and do next to no harm.
			unit.apply_wave_scale(500.0, 0.01, 1.0, 5)
			unit.spawn_grace = false
			unit.is_in_spawn_zone = false
			unit.change_state(Enums.EnemyState.ADVANCE)
			_units.append(unit)
			if _units.size() % 6 == 0:
				await get_tree().process_frame
		Enemy.invalidate_node_cache()


	## The animator set to show every pose is the engine's own pace; a crowd nobody can reach never takes turns.
	func _set_spread(poses: bool, ticks: bool) -> void:
		for applier: QualityApplier in get_tree().root.find_children("*", "QualityApplier", true, false):
			var animator := applier.get_node(^"CrowdAnimator") as CrowdAnimator
			var usual := CrowdAnimator.new()
			animator.acting_wait = usual.acting_wait if poses else 1
			animator.mid_wait = usual.mid_wait if poses else 1
			animator.far_wait = usual.far_wait if poses else 1
			usual.free()
			var crowd := applier.get_node(^"CrowdTicks") as CrowdTicks
			crowd.min_units = 1 if ticks else 1000000


	func _go_home() -> void:
		for unit in _units:
			if is_instance_valid(unit):
				unit.global_position = _homes[unit]
		await _wait(25)


	func _measure(what: String, count: int) -> void:
		var screen := get_viewport().get_viewport_rid()
		var tick := 0.0
		var process := 0.0
		var draw := 0.0
		var began := Time.get_ticks_usec()
		for i in _frames:
			await _wait(1)
			tick += _tick_ms
			process += _process_ms
			draw += RenderingServer.viewport_get_measured_render_time_cpu(screen) + RenderingServer.get_frame_setup_time_cpu()
		var frame := (Time.get_ticks_usec() - began) / 1000.0 / _frames
		print("PERF %3d units %-6s frame %5.1f ms: physics tick %4.1f, process %4.1f, draw cpu %4.1f, %d draw calls" % [count, what, frame,
				tick / _frames, process / _frames, draw / _frames,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
