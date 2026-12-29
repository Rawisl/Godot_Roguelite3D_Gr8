extends "res://tests/skill_player.gd"
## Checks ShaderWarmupList.skill_files: casts every active skill for real, on both tiers, and looks at
## what is drawn. A skill file a skill draws must be listed under that skill, or be shared (named by no
## skill, so the boot draws it); one that is neither would compile in the middle of a fight, since a
## run only warms the skills of its pool. Also checks which skills a run warms.
## -- --part <i> <n> casts only every n-th skill from the i-th, to run it in parts side by side.

const WEB_LIST := preload("res://art/warmup/web_shader_warmup.tres")
## Game seconds each cast is watched.
const WATCH := 4.0

var passes := 0
var fails := 0


func _ready() -> void:
	super()
	print("\n=== SKILL WARMUP ===")
	for i in 10:
		await get_tree().process_frame
	_test_lists()
	_test_run_skills()
	await _test_warm_skills()
	var args := OS.get_cmdline_user_args()
	var at := args.find("--part")
	var first := args[at + 1].to_int() if at >= 0 else 0
	var step := args[at + 2].to_int() if at >= 0 else 1
	for i in range(first, _skill_ids.size(), step):
		# Its effect reads its shaders' own numbers, which only a drawn game has.
		if _skill_ids[i] == &"blade_rain" and DisplayServer.get_name() == "headless":
			print("  [SKIP] blade_rain: needs a window")
			continue
		await _test_cast(_skill_ids[i])
	print("\nSUMMARY: %d PASSED / %d FAILED" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _check(ok: bool, text: String) -> void:
	passes += int(ok)
	fails += int(not ok)
	print("  [%s] %s" % ["PASS" if ok else "FAIL", text])


## The skill files named by a list: its files, and the shaders of its materials.
func _files_of(list: ShaderWarmupList) -> Dictionary:
	var files := {}
	for path: String in list._listed_files()[1]:
		if list.skips(path) or list.defers(path) or not path.get_file().begins_with("skill_"):
			continue
		files[path] = true
		var material := load(path) as ShaderMaterial
		if material != null and material.shader != null:
			files[material.shader.resource_path] = true
	return files


func _test_lists() -> void:
	var named := _files_of(WEB_LIST.skill_list(WEB_LIST.skill_files.keys()))
	for boot: ShaderWarmupList in [WEB_LIST.shared_list(), WEB_LIST.boot_list(), WEB_LIST.menu_list()]:
		var leaked := _files_of(boot).keys().filter(func(path: String) -> bool:
			return path in named and path.ends_with(".tres"))
		_check(leaked.is_empty(), "no material of a single skill is left in the boot or the menu list %s" % [leaked])
	for id: StringName in WEB_LIST.skill_files:
		_check(_skill_ids.has(id) and not WEB_LIST.skill_list([id]).shader_files.is_empty(), "%s names files that exist" % id)


func _test_run_skills() -> void:
	var config := RunLoader.build_config({})
	config.skill_pool = [&"whirlwind:C", &"whirlwind:B", &"eclipse:S"] as Array[StringName]
	RunLoader.hand_over(config)
	_check(RunLoader.next_run_skills() == [&"whirlwind", &"eclipse"], "a run takes the skills of its pool, each once")
	config.skill_pool = [] as Array[StringName]
	_check(RunLoader.next_run_skills().is_empty(), "a run without a pool names none")
	RunLoader.hand_over(null)
	var saved: Dictionary = ScreenManager._warmed_skills
	ScreenManager._warmed_skills = {&"eclipse": true}
	var both: Array[StringName] = [&"whirlwind", &"eclipse"]
	var none: Array[StringName] = []
	_check(ScreenManager._skills_to_warm(both) == [&"whirlwind"], "a skill drawn before is not drawn again")
	_check(ScreenManager._skills_to_warm(none).size() == WEB_LIST.skill_files.size() - 1, "without a pool every skill is drawn")
	ScreenManager._warmed_skills = saved


func _test_warm_skills() -> void:
	var saved: Dictionary = ScreenManager._warmed_skills
	var was: bool = ScreenManager.warm_shaders_on_first_run
	ScreenManager._warmed_skills = {}
	ScreenManager.warm_shaders_on_first_run = true
	var lists: Array[ShaderWarmupList] = []
	var record := func(node: Node) -> void:
		if node is ShaderWarmup:
			lists.append((node as ShaderWarmup).list)
	get_tree().current_scene.child_entered_tree.connect(record)
	var one: Array[StringName] = [&"chain_bolt"]
	await ScreenManager._warm_skills(RunLoader.RUN_SCENE, one)
	await ScreenManager._warm_skills(RunLoader.RUN_SCENE, one)
	_check(lists.size() == 1 and _files_of(lists[0]).keys().all(func(path: String) -> bool: return path.contains("chain_bolt")),
			"a run draws only its own skills, once a launch")
	var two: Array[StringName] = [&"chain_bolt", &"eclipse"]
	await ScreenManager._warm_skills(RunLoader.CAVE_SCENE, two)
	_check(lists.size() == 2 and not _files_of(lists[1]).keys().any(func(path: String) -> bool: return path.contains("chain_bolt")),
			"a pool changed between two runs adds only the new skill")
	get_tree().current_scene.child_entered_tree.disconnect(record)
	ScreenManager.warm_shaders_on_first_run = was
	ScreenManager._warmed_skills = saved


func _test_cast(id: StringName) -> void:
	var allowed := _files_of(WEB_LIST.skill_list([id]))
	allowed.merge(_files_of(WEB_LIST.shared_list()))
	var seen := {}
	for high in [false, true]:
		_high_tier.button_pressed = high
		_play_skill(id)
		var left := WATCH
		while left > 0.0:
			# Every fourth frame: nothing shows for less.
			for i in 4:
				await get_tree().process_frame
				left -= get_process_delta_time()
			_look(get_tree().root, seen)
	var missing := seen.keys().filter(func(path: String) -> bool: return not allowed.has(path))
	_check(missing.is_empty(), "%s: %d skill files drawn, all warmed %s" % [id, seen.size(), missing])
	for fx in get_tree().get_nodes_in_group(&"skill_fx"):
		fx.call(&"clear")
	# A trap waits for as long as nothing steps on it.
	get_tree().call_group(&"ice_lotus_trap", &"queue_free")
	# What it leaves behind goes before the next one is cast.
	var single := _files_of(WEB_LIST.skill_list(WEB_LIST.skill_files.keys()))
	var clear := 0
	for i in 90:
		var left_over := {}
		_look(get_tree().root, left_over)
		if not left_over.keys().any(func(path: String) -> bool: return path in single):
			# Some hide for a moment and come back.
			clear += 1
			if clear > 15:
				break
		else:
			clear = 0
		for frame in 10:
			await get_tree().process_frame


func _look(node: Node, seen: Dictionary) -> void:
	if node is CanvasItem or node is CanvasLayer:
		return
	var item := node as GeometryInstance3D
	if item != null and item.is_visible_in_tree():
		var mesh: Mesh = null
		if item is MeshInstance3D:
			mesh = (item as MeshInstance3D).mesh
		elif item is CPUParticles3D:
			mesh = (item as CPUParticles3D).mesh
		elif item is MultiMeshInstance3D and (item as MultiMeshInstance3D).multimesh != null:
			mesh = (item as MultiMeshInstance3D).multimesh.mesh
		if mesh != null:
			for material: Material in ShaderWarmup._materials_of(item, mesh):
				_record_material(material, seen)
	for child in node.get_children():
		_look(child, seen)


func _record_material(material: Material, seen: Dictionary) -> void:
	if material == null:
		return
	if material.resource_path.begins_with("res://art/materials/skill_"):
		seen[material.resource_path] = true
	var custom := material as ShaderMaterial
	if custom != null and custom.shader != null and custom.shader.resource_path.get_file().begins_with("skill_"):
		seen[custom.shader.resource_path] = true
