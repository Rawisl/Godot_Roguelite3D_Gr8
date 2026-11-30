extends Node
## Checks the Web shader warm-up: the list finds the run's meshes, materials, code-built effect
## shaders, sprites and canvas shaders, the warm-up draws them in front of the camera (once more
## inside an omni light that does not reach the plain group) and frees itself, and the screen
## change runs it once, for the run scene only, when it is on.

const WEB_LIST := preload("res://art/warmup/web_shader_warmup.tres")
const RUN_SCENE := "res://main.tscn"
## Materials the effect scripts load instead of building in code, so the warm-up draws them.
const CODE_BUILT_MATERIALS := [
	"bomb_glow", "knight_glow", "undead_bone", "undead_ring", "boss_core_sphere", "boss_armor_plate",
	"boss_steam_puff", "energy_orb_spark", "skill_fx_particle", "weapon_blade_particle",
	"weapon_chain_orb", "weapon_chain_line", "weapon_frost_tint", "weapon_particle_alpha",
	"weapon_particle_add", "projectile_fallback", "range_ring", "range_ring_ghost",
]

var passes := 0
var fails := 0


func _ready() -> void:
	test_empty_list()
	test_web_list_finds_the_run()
	await test_draws_in_front_and_frees()
	await test_hook_off_does_nothing()
	await test_hook_runs_once_for_the_run()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


func _small_list() -> ShaderWarmupList:
	var list := ShaderWarmupList.new()
	list.scenes = PackedStringArray(["res://art/vfx/sword_hit.tscn", "res://art/warmup/web_warmup_sprites.tscn"])
	list.shader_folders = PackedStringArray(["res://art/shaders", "res://art/materials"])
	return list


## A Node3D stand-in with a current camera, used as the scene the warm-up is added to. As the
## current scene it has to sit under the root.
func _stage(under_root: bool = false) -> Node3D:
	var stage := Node3D.new()
	var camera := Camera3D.new()
	stage.add_child(camera)
	(get_tree().root if under_root else self).add_child(stage)
	camera.make_current()
	return stage


func _warmups_in(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child is ShaderWarmup:
			count += 1
	return count


func test_empty_list() -> void:
	var found := ShaderWarmup.collect(null)
	var empty := true
	for key in ["meshes", "materials", "canvas", "sprites"]:
		empty = empty and found[key].is_empty()
	_check(empty, "empty_list: no list finds nothing")


func test_web_list_finds_the_run() -> void:
	var found := ShaderWarmup.collect(WEB_LIST)
	_check(found["meshes"].size() > 50, "web_list_finds_the_run: %d meshes from the scenes" % found["meshes"].size())
	var shaders := []
	var all_spatial := true
	for material in found["materials"]:
		if material is ShaderMaterial:
			shaders.append(material.shader.resource_path)
			all_spatial = all_spatial and material.shader.get_mode() == Shader.MODE_SPATIAL
	for path in ["res://art/shaders/skill_whirlwind.gdshader", "res://systems/build/slot_ring.gdshader",
			"res://ui/world/outline.gdshader"]:
		_check(path in shaders, "web_list_finds_the_run: code-built shader %s is drawn" % path.get_file())
	_check(all_spatial, "web_list_finds_the_run: particle and canvas shaders are left out of the 3D draw")
	var canvas := []
	for material in found["canvas"]:
		canvas.append(material.resource_path)
	_check("res://art/materials/round_icon.tres" in canvas, "web_list_finds_the_run: the canvas shader of the reward icons is drawn")
	var sprites := {}
	for node in found["sprites"]:
		sprites[node.name] = node.get_script() == null
		node.free()
	_check(sprites.size() == 4 and not sprites.values().has(false),
			"web_list_finds_the_run: the four code-built sprites and labels are copied without scripts (%s)" % [sprites.keys()])
	var listed := {}
	for material in found["materials"]:
		listed[material.resource_path] = true
	for name in CODE_BUILT_MATERIALS:
		var path := "res://art/materials/%s.tres" % name
		_check(listed.has(path), "web_list_finds_the_run: %s is drawn" % path.get_file())
	var instanced := 0
	for entry in found["meshes"]:
		instanced += 1 if entry[2] != null else 0
	_check(instanced > 0, "web_list_finds_the_run: %d multimesh or particle meshes keep their instancing" % instanced)
	var unique := {}
	for entry in found["meshes"]:
		unique[entry] = true
	_check(unique.size() == found["meshes"].size(), "web_list_finds_the_run: each mesh and material pair once")


func test_draws_in_front_and_frees() -> void:
	var stage := _stage()
	var warmup := ShaderWarmup.new()
	warmup.list = _small_list()
	stage.add_child(warmup)
	var camera := stage.get_viewport().get_camera_3d()
	var ahead := -camera.global_basis.z.dot(warmup.global_position - camera.global_position)
	_check(is_equal_approx(ahead, ShaderWarmup.DISTANCE), "draws_in_front_and_frees: %.1f m in front of the camera" % ahead)
	var groups := warmup.get_children()
	var lit := 0
	for group in groups:
		lit += 1 if group.get_children().any(func(n: Node) -> bool: return n is OmniLight3D) else 0
	var layers := groups.filter(func(n: Node) -> bool: return n is CanvasLayer)
	groups = groups.filter(func(n: Node) -> bool: return n is Node3D)
	_check(groups.size() == 2 and lit == 1, "draws_in_front_and_frees: one plain group and one inside an omni light")
	_check(groups[0].get_child_count() > 0, "draws_in_front_and_frees: meshes added (%d)" % groups[0].get_child_count())
	var gap: float = groups[0].position.distance_to(groups[1].position)
	_check(gap - ShaderWarmup.OMNI_RANGE - ShaderWarmup.MESH_SIZE > 0.0,
			"draws_in_front_and_frees: the omni light does not reach the plain group (%.1f m apart)" % gap)
	var sprite_count := 0
	for group in groups:
		sprite_count += group.get_children().filter(func(n: Node) -> bool: return n is SpriteBase3D or n is Label3D).size()
	_check(sprite_count == 8, "draws_in_front_and_frees: each sprite drawn in both groups (%d)" % sprite_count)
	var particle := preload("res://art/materials/weapon_particle_add.tres")
	var instanced := 0
	for child in groups[0].get_children():
		if child is MultiMeshInstance3D and (child as MultiMeshInstance3D).material_override == particle:
			instanced += 1
	_check(instanced == 1, "draws_in_front_and_frees: particle materials are drawn instanced too")
	_check(layers.size() == 1 and layers[0].layer < 0 and layers[0].get_child_count() > 0,
			"draws_in_front_and_frees: canvas shaders drawn on a layer under the screen")
	await warmup.finished
	await get_tree().process_frame
	_check(not is_instance_valid(warmup), "draws_in_front_and_frees: frees itself after drawing")
	stage.queue_free()


func test_hook_off_does_nothing() -> void:
	var stage := _stage(true)
	var saved_scene := get_tree().current_scene
	get_tree().current_scene = stage
	ScreenManager.warm_shaders_on_first_run = false
	ScreenManager._shaders_warmed = false
	await ScreenManager._warm_shaders(RUN_SCENE)
	_check(_warmups_in(stage) == 0 and not ScreenManager._shaders_warmed,
			"hook_off_does_nothing: off the Web build the run opens without drawing extra")
	get_tree().current_scene = saved_scene
	stage.queue_free()


func test_hook_runs_once_for_the_run() -> void:
	var stage := _stage(true)
	var saved_scene := get_tree().current_scene
	var saved_list: ShaderWarmupList = ScreenManager.shader_warmup_list
	get_tree().current_scene = stage
	ScreenManager.shader_warmup_list = _small_list()
	ScreenManager.warm_shaders_on_first_run = true
	ScreenManager._shaders_warmed = false
	await ScreenManager._warm_shaders("res://ui/screens/main_menu.tscn")
	_check(not ScreenManager._shaders_warmed, "hook_runs_once_for_the_run: other screens do not draw it")
	await ScreenManager._warm_shaders(RUN_SCENE)
	_check(ScreenManager._shaders_warmed, "hook_runs_once_for_the_run: the run scene draws it")
	await get_tree().process_frame
	await ScreenManager._warm_shaders(RUN_SCENE)
	_check(_warmups_in(stage) == 0, "hook_runs_once_for_the_run: a second run does not draw it again")
	ScreenManager.warm_shaders_on_first_run = false
	ScreenManager.shader_warmup_list = saved_list
	get_tree().current_scene = saved_scene
	stage.queue_free()
