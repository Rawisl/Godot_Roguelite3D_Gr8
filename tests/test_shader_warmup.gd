extends Node
## Checks the Web shader warm-up: the list finds the run's meshes, materials and code-built effect
## shaders, the warm-up viewport draws them and frees itself, and the menu hook runs once behind
## the spinner only when it is switched on.

const WEB_LIST := preload("res://art/warmup/web_shader_warmup.tres")

var passes := 0
var fails := 0
var _seen_shown := false


func _ready() -> void:
	test_empty_list()
	test_web_list_finds_the_run()
	await test_viewport_draws_and_frees()
	await test_hook_off_does_nothing()
	await test_hook_runs_once_behind_spinner()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _process(_delta: float) -> void:
	_seen_shown = _seen_shown or ScreenManager.is_loading_shown()


func _small_list() -> ShaderWarmupList:
	var list := ShaderWarmupList.new()
	list.scenes = PackedStringArray(["res://art/vfx/sword_hit.tscn"])
	list.shader_folders = PackedStringArray(["res://art/warmup_missing_folder"])
	return list


func _shader_paths(materials: Array) -> Array:
	var paths := []
	for material in materials:
		if material is ShaderMaterial and material.shader != null:
			paths.append(material.shader.resource_path)
	return paths


func test_empty_list() -> void:
	var found := ShaderWarmup.collect(null)
	_check(found["meshes"].is_empty() and found["materials"].is_empty(),
			"empty_list: no list finds nothing")


func test_web_list_finds_the_run() -> void:
	var found := ShaderWarmup.collect(WEB_LIST)
	_check(found["meshes"].size() > 50, "web_list_finds_the_run: %d meshes from the scenes" % found["meshes"].size())
	_check(found["environment"] is Environment, "web_list_finds_the_run: the run's environment is used")
	var shaders := _shader_paths(found["materials"])
	for path in ["res://art/shaders/skill_whirlwind.gdshader", "res://systems/build/slot_ring.gdshader"]:
		_check(path in shaders, "web_list_finds_the_run: code-built shader %s is drawn" % path.get_file())
	var all_spatial := true
	for material in found["materials"]:
		if material is ShaderMaterial:
			all_spatial = all_spatial and material.shader.get_mode() == Shader.MODE_SPATIAL
	_check(all_spatial, "web_list_finds_the_run: particle and canvas shaders are left out")
	var unique := {}
	for entry in found["meshes"]:
		unique[entry] = true
	_check(unique.size() == found["meshes"].size(), "web_list_finds_the_run: each mesh and material pair once")


func test_viewport_draws_and_frees() -> void:
	var warmup := ShaderWarmup.new()
	warmup.list = _small_list()
	add_child(warmup)
	_check(warmup.get_child_count() > 5, "viewport_draws_and_frees: camera, lights and meshes added (%d)" % warmup.get_child_count())
	await warmup.finished
	await get_tree().process_frame
	_check(not is_instance_valid(warmup), "viewport_draws_and_frees: frees itself after drawing")


func test_hook_off_does_nothing() -> void:
	GameState.warm_shaders_at_menu = false
	_seen_shown = false
	var before := GameState.get_child_count()
	await GameState.warm_shaders()
	await get_tree().process_frame
	_check(not _seen_shown and GameState.get_child_count() == before,
			"hook_off_does_nothing: off the Web build the menu draws nothing extra")


func test_hook_runs_once_behind_spinner() -> void:
	var saved: ShaderWarmupList = GameState.shader_warmup_list
	GameState.shader_warmup_list = _small_list()
	GameState.warm_shaders_at_menu = true
	GameState._shaders_warmed = false
	_seen_shown = false
	await GameState.warm_shaders()
	_check(_seen_shown and not ScreenManager.is_loading_shown(),
			"hook_runs_once_behind_spinner: spinner on while drawing, off afterwards")
	# The finished viewport frees itself at the end of this frame.
	await get_tree().process_frame
	_seen_shown = false
	var before := GameState.get_child_count()
	await GameState.warm_shaders()
	await get_tree().process_frame
	_check(not _seen_shown and GameState.get_child_count() == before,
			"hook_runs_once_behind_spinner: a second menu visit does not draw again")
	GameState.warm_shaders_at_menu = false
	GameState.shader_warmup_list = saved
