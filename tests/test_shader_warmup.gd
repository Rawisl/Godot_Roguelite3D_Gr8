extends Node
## Checks the Web shader warm-up: the list finds the run's meshes, materials, code-built effect
## shaders, sprites and canvas shaders, the warm-up draws them in front of the camera (once more
## inside an omni light that does not reach the plain group) and frees itself, and the screen
## change runs it once, for the run scene only, when it is on. UI scenes in the list are built
## under the fade and go with the warm-up, and run UI parts in its group show their late parts
## (the dropped weapon card) while it draws and hide them after.

const WEB_LIST := preload("res://art/warmup/web_shader_warmup.tres")
const RUN_SCENE := "res://main.tscn"
const ENCYCLOPEDIA := "res://ui/screens/encyclopedia.tscn"
const SWAP_CELL := preload("res://ui/hud/parts/weapon_swap_cell.tscn")


## A run UI part that counts the warm-up calls it gets.
class WarmPart extends Control:
	var warmed := 0
	var ended := 0

	func _ready() -> void:
		add_to_group(ShaderWarmup.UI_GROUP)

	func warm_up() -> void:
		warmed += 1

	func end_warm_up() -> void:
		ended += 1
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
	test_web_list_builds_the_guide_book()
	test_rampage_blade_samples()
	test_scene_copy_samples_collected()
	test_code_built_scripts()
	await test_ui_scene_built_under_the_fade()
	await test_ui_parts_in_the_run_only()
	await test_weapon_card_shown_then_hidden()
	test_preload_paths()
	await test_preload_a_few_a_frame_then_finish()
	await test_preload_hook()
	test_stage_reads_the_run_light()
	await test_stage_draws_and_frees()
	await test_boot_hook()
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
	_check(not (found["materials"] + found["canvas"]).any(func(m: Material) -> bool: return m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.contains("intro_film")),
			"web_list: the shaders of the intro film, seen once, stay out")
	_check(found["meshes"].size() > 50, "web_list_finds_the_run: %d meshes from the scenes" % found["meshes"].size())
	var shaders := []
	var all_spatial := true
	for material in found["materials"]:
		if material is ShaderMaterial:
			shaders.append(material.shader.resource_path)
			all_spatial = all_spatial and material.shader.get_mode() == Shader.MODE_SPATIAL
	for path in ["res://art/shaders/skill_whirlwind.gdshader", "res://systems/build/slot_ring.gdshader"]:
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
	_check(sprites.size() >= 4 and not sprites.values().has(false),
			"web_list_finds_the_run: the code-built sprites and labels are copied without scripts (%s)" % [sprites.keys()])
	for node in found["particles"]:
		node.free()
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
	var faded := {}
	for group in groups:
		for child in group.get_children():
			if child is GeometryInstance3D and is_equal_approx((child as GeometryInstance3D).transparency, ShaderWarmup.FADE):
				faded[group] = faded.get(group, 0) + 1
	var plain_group: Node = groups.filter(func(g: Node) -> bool:
			return not g.get_children().any(func(n: Node) -> bool: return n is OmniLight3D))[0]
	_check(faded.size() == 1 and faded.has(plain_group) and faded[plain_group] > 0,
			"draws_in_front_and_frees: each scene mesh drawn once more half faded, in the plain group")
	await warmup.finished
	await get_tree().process_frame
	_check(not is_instance_valid(warmup), "draws_in_front_and_frees: frees itself after drawing")
	stage.queue_free()


func test_web_list_builds_the_guide_book() -> void:
	_check(ENCYCLOPEDIA in WEB_LIST.ui_scenes, "web_list_builds_the_guide_book: the encyclopedia is in the UI scenes")


func test_rampage_blade_samples() -> void:
	var rampage := (load("res://contents/assets/weapons/weapon_rampage.tscn") as PackedScene).instantiate()
	var samples: Array[Node] = rampage.get_warmup_nodes()
	var glowing := false
	var mark := false
	var particles := false
	for sample in samples:
		particles = particles or sample is GPUParticles3D or sample is CPUParticles3D
		mark = mark or (sample is Label3D and (sample as Label3D).no_depth_test and not (sample as Label3D).text.is_empty())
		if sample is MeshInstance3D:
			var mesh := sample as MeshInstance3D
			for i in mesh.mesh.get_surface_count():
				var mat := mesh.get_surface_override_material(i) as StandardMaterial3D
				glowing = glowing or (mat != null and mat.emission_enabled)
		sample.free()
	_check(particles and glowing and mark, "rampage_blade_samples: particles, the glowing blade and the band mark")
	rampage.free()
	var frost := (load("res://contents/assets/weapons/weapon_frost.tscn") as PackedScene).instantiate()
	samples = frost.get_warmup_nodes()
	_check(samples.size() == 1 and (samples[0] is GPUParticles3D or samples[0] is CPUParticles3D),
			"rampage_blade_samples: other weapons hand over their particles only")
	for sample in samples:
		sample.free()
	frost.free()


func test_scene_copy_samples_collected() -> void:
	var list := ShaderWarmupList.new()
	list.scenes = PackedStringArray(["res://contents/assets/weapons/weapon_rampage.tscn"])
	var found := ShaderWarmup.collect(list)
	var glowing := false
	for entry in found["meshes"]:
		for mat in entry[1]:
			glowing = glowing or (mat is StandardMaterial3D and (mat as StandardMaterial3D).emission_enabled
					and String((mat as StandardMaterial3D).resource_name).ends_with("_blade"))
	_check(glowing, "scene_copy_samples_collected: the glowing blade is drawn before Rampage is held")
	# CPU particles draw through a multimesh: they come as an instanced mesh, GPU ones as particles.
	var instanced: bool = found["meshes"].any(func(entry: Array) -> bool: return entry[2] != null)
	_check(found["particles"].size() > 0 or instanced, "scene_copy_samples_collected: with its blade particles")
	_check(found["sprites"].any(func(n: Node) -> bool: return n is Label3D), "scene_copy_samples_collected: and its band mark")
	_free_found(found)


func test_code_built_scripts() -> void:
	_check(WEB_LIST.code_built_scripts.has("res://entities/hazard/stun_stars.gd")
			and WEB_LIST.code_built_scripts.has("res://entities/hazard/hazard_pillar.gd"),
			"code_built_scripts: the game's list has the stun stars and the hazard pillar")
	var list := ShaderWarmupList.new()
	list.code_built_scripts = PackedStringArray(["res://entities/hazard/stun_stars.gd"])
	var found := ShaderWarmup.collect(list)
	var star: bool = found["meshes"].any(func(entry: Array) -> bool: return entry[0] is PrismMesh)
	_check(star, "code_built_scripts: the stars built in code are drawn")
	_free_found(found)
	list.code_built_scripts = PackedStringArray(["res://entities/hazard/hazard_pillar.gd"])
	found = ShaderWarmup.collect(list)
	var beam: bool = found["meshes"].any(func(entry: Array) -> bool: return entry[0] is BoxMesh)
	var warning: bool = found["meshes"].any(func(entry: Array) -> bool: return entry[0] is PlaneMesh)
	_check(beam and warning, "code_built_scripts: the pillar's beam and floor warning are drawn")
	_check(get_tree().get_nodes_in_group(&"hazard_pillar").is_empty(), "code_built_scripts: the built copy never joins the run")
	ShaderWarmup.keep(found)
	var beam_entry: Array = found["meshes"].filter(func(entry: Array) -> bool: return entry[0] is BoxMesh)[0]
	var beam_material: Material = (beam_entry[0] as Mesh).surface_get_material(0)
	_check(beam_material != null and ShaderWarmup.kept.has(beam_material),
			"code_built_scripts: their materials are kept, so their shaders stay compiled")
	_free_found(found)


func _free_found(found: Dictionary) -> void:
	for key in ["sprites", "particles"]:
		for node in found[key]:
			node.free()


func test_ui_scene_built_under_the_fade() -> void:
	var stage := _stage()
	var list := ShaderWarmupList.new()
	list.ui_scenes = PackedStringArray([ENCYCLOPEDIA])
	var warmup := ShaderWarmup.new()
	warmup.list = list
	stage.add_child(warmup)
	var layers := warmup.get_children().filter(func(n: Node) -> bool: return n is CanvasLayer)
	_check(layers.size() == 1 and layers[0].layer < 0, "ui_scene_built_under_the_fade: one layer under the screen")
	var book: Control = layers[0].get_child(0) if layers.size() == 1 and layers[0].get_child_count() > 0 else null
	_check(book != null and book.scene_file_path == ENCYCLOPEDIA, "ui_scene_built_under_the_fade: the encyclopedia is built")
	if book != null:
		_check(book.sheet.visible and book.sheet.group == "panel.weapon.title" and book.sheet.page == "weapon.frost.name",
				"ui_scene_built_under_the_fade: a dropped weapon's page is laid out (%s)" % book.sheet.page)
		_check(book.sheet.content.get_child_count() > 0, "ui_scene_built_under_the_fade: the page has its content")
		_check(not book.moving and book.target.is_empty(), "ui_scene_built_under_the_fade: no slide, sound or read mark starts")
		_check(get_viewport().gui_get_focus_owner() == null, "ui_scene_built_under_the_fade: the book does not keep the focus")
	await warmup.finished
	await get_tree().process_frame
	_check(not is_instance_valid(book), "ui_scene_built_under_the_fade: the book goes with the warm-up")
	stage.queue_free()


func test_ui_parts_in_the_run_only() -> void:
	var stage := _stage()
	var inside := WarmPart.new()
	stage.add_child(inside)
	var outside := WarmPart.new()
	add_child(outside)
	var warmup := ShaderWarmup.new()
	warmup.list = ShaderWarmupList.new()
	warmup.live_root = stage
	stage.add_child(warmup)
	_check(inside.warmed == 1 and inside.ended == 0, "ui_parts_in_the_run_only: a part in the run shows its late parts while drawing")
	await warmup.finished
	_check(inside.ended == 1, "ui_parts_in_the_run_only: and hides them once drawn")
	_check(outside.warmed == 0 and outside.ended == 0, "ui_parts_in_the_run_only: a part outside the run is left alone")
	var plain := ShaderWarmup.new()
	plain.list = ShaderWarmupList.new()
	stage.add_child(plain)
	await plain.finished
	_check(inside.warmed == 1, "ui_parts_in_the_run_only: without a run tree no part is asked")
	outside.queue_free()
	stage.queue_free()


func test_weapon_card_shown_then_hidden() -> void:
	var cell := SWAP_CELL.instantiate() as WeaponSwapCell
	add_child(cell)
	_check(cell.is_in_group(ShaderWarmup.UI_GROUP), "weapon_card_shown_then_hidden: the weapon cell joins the warm-up group")
	cell.warm_up()
	var card: Control = cell.get_node("%Card")
	_check(card.visible and cell.get_node("%CardFace").visible and cell.get_node("%CardBack").visible,
			"weapon_card_shown_then_hidden: the card shows both sides")
	_check(not (cell.get_node("%CardName") as Label).text.is_empty(), "weapon_card_shown_then_hidden: with a dropped weapon's name")
	_check((cell.get_node("%CardLayer") as CanvasLayer).layer < ScreenManager.layer, "weapon_card_shown_then_hidden: under the screen fade")
	cell.end_warm_up()
	_check(not cell.is_card_shown(), "weapon_card_shown_then_hidden: end_warm_up hides it again")
	_check((cell.get_node("%CardLayer") as CanvasLayer).visible == cell.is_visible_in_tree(),
			"weapon_card_shown_then_hidden: the card layer follows the cell again")
	cell.queue_free()
	await get_tree().process_frame


func _preload_list() -> ShaderWarmupList:
	var list := ShaderWarmupList.new()
	list.preload_folders = PackedStringArray(["res://data/weapons"])
	list.ui_scenes = PackedStringArray([ENCYCLOPEDIA])
	list.scenes = PackedStringArray(["res://data/weapons/frost.tres"])
	return list


func test_preload_paths() -> void:
	_check(RunPreload.paths_of(null).is_empty(), "preload_paths: no list loads nothing")
	var paths := RunPreload.paths_of(_preload_list())
	_check("res://data/weapons/frost.tres" in paths and "res://data/weapons/burn.tres" in paths,
			"preload_paths: every file of a preload folder")
	_check(ENCYCLOPEDIA in paths, "preload_paths: the UI scenes too")
	var unique := {}
	for path in paths:
		unique[path] = true
	_check(unique.size() == paths.size(), "preload_paths: each file once (%d)" % paths.size())
	var web := RunPreload.paths_of(WEB_LIST)
	_check(web.has("res://entities/enemy/enemy.tscn") and web.has("res://ui/screens/encyclopedia.tscn")
			and web.any(func(p: String) -> bool: return p.begins_with("res://audio/")),
			"preload_paths: the game's list reaches entities, screens and sounds (%d files)" % web.size())
	_check(not web.any(func(p: String) -> bool: return p.begins_with("res://tests/") or p.begins_with("res://tools/")),
			"preload_paths: tests and tools stay out")
	_check(not web.any(func(p: String) -> bool: return p.contains("intro_film")),
			"preload_paths: the intro film, seen once, stays out")
	_check(not web.any(func(p: String) -> bool: return p.get_extension().to_lower() in ["fbx", "gltf", "glb", "obj"]),
			"preload_paths: model files come only with the scenes that use them")


func test_preload_a_few_a_frame_then_finish() -> void:
	var loader := RunPreload.new()
	loader.list = _preload_list()
	loader.files_per_frame = 1
	var emitted := [false]
	loader.finished.connect(func() -> void: emitted[0] = true)
	add_child(loader)
	var total := RunPreload.paths_of(loader.list).size()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(loader.held.size() >= 1 and loader.held.size() < total and not loader.is_done(),
			"preload_a_few_a_frame_then_finish: a small share loads each frame (%d of %d)" % [loader.held.size(), total])
	loader.finish()
	_check(loader.is_done() and emitted[0] and loader.held.size() == total and is_equal_approx(loader.progress(), 1.0),
			"preload_a_few_a_frame_then_finish: finish() loads the rest at once")
	_check(loader.held.any(func(r: Resource) -> bool: return r.resource_path == "res://data/weapons/frost.tres"),
			"preload_a_few_a_frame_then_finish: and keeps them loaded")
	loader.queue_free()


func test_preload_hook() -> void:
	var saved_list: ShaderWarmupList = ScreenManager.shader_warmup_list
	ScreenManager.shader_warmup_list = _preload_list()
	ScreenManager.preload_on_boot = false
	ScreenManager.start_preload()
	_check(ScreenManager.run_preload == null, "preload_hook: off, boot loads nothing extra")
	ScreenManager.preload_on_boot = true
	ScreenManager.start_preload()
	var first := ScreenManager.run_preload
	ScreenManager.start_preload()
	_check(first != null and ScreenManager.run_preload == first, "preload_hook: on, it starts once per launch")
	ScreenManager.finish_preload()
	_check(first != null and first.is_done(), "preload_hook: the run waits for the rest before it opens")
	if first != null:
		first.queue_free()
	ScreenManager.run_preload = null
	ScreenManager.preload_on_boot = false
	ScreenManager.shader_warmup_list = saved_list
	await get_tree().process_frame


func test_stage_reads_the_run_light() -> void:
	var arena := load(WarmupStage.ARENA_SCENE) as PackedScene
	var level := load(WarmupStage.LEVEL_SCENE) as PackedScene
	var env: Environment = WarmupStage.node_properties(arena, &"Environment").get(&"environment")
	_check(env != null and env.fog_enabled, "stage_reads_the_run_light: the arena's environment, fog on")
	var sun := WarmupStage.node_properties(level, &"DirectionalLight3D")
	_check(sun.get(&"shadow_enabled", false) == true, "stage_reads_the_run_light: the run level's sun casts shadows")
	_check(WarmupStage.node_properties(level, &"NoSuchNode").is_empty(), "stage_reads_the_run_light: a missing node gives nothing")


func test_stage_draws_and_frees() -> void:
	var root := Node3D.new()
	get_tree().root.add_child(root)
	var stage := WarmupStage.new()
	stage.list = _small_list()
	root.add_child(stage)
	var camera := root.get_viewport().get_camera_3d()
	var lights := stage.find_children("*", "DirectionalLight3D", true, false)
	var envs := stage.find_children("*", "WorldEnvironment", true, false)
	_check(camera != null and stage.is_ancestor_of(camera) and lights.size() == 1 and envs.size() == 1,
			"stage_draws_and_frees: a camera, the sun and the environment of the run")
	_check(stage.find_children("*", "ShaderWarmup", true, false).size() == 1, "stage_draws_and_frees: the list is drawn there")
	await stage.finished
	await get_tree().process_frame
	_check(not is_instance_valid(stage), "stage_draws_and_frees: the stage goes once drawn")
	root.queue_free()
	await get_tree().process_frame


func test_boot_hook() -> void:
	var stage := _stage(true)
	var saved_scene := get_tree().current_scene
	var saved_list: ShaderWarmupList = ScreenManager.shader_warmup_list
	get_tree().current_scene = stage
	ScreenManager.shader_warmup_list = _small_list()
	ScreenManager.warm_shaders_on_first_run = false
	ScreenManager._shaders_warmed = false
	ScreenManager._boot_warmed_shadow = -1
	await ScreenManager.warm_at_boot()
	_check(ScreenManager._boot_warmed_shadow == -1, "boot_hook: off, boot draws nothing")
	ScreenManager.warm_shaders_on_first_run = true
	await ScreenManager.warm_at_boot()
	var shadow := int(QualitySettings.current(&"shadow_quality"))
	_check(ScreenManager._boot_warmed_shadow == shadow, "boot_hook: on, boot draws the list and keeps its shadow row")
	var lists: Array[ShaderWarmupList] = []
	var record := func(node: Node) -> void:
		if node is ShaderWarmup:
			lists.append((node as ShaderWarmup).list)
	stage.child_entered_tree.connect(record)
	await ScreenManager._warm_shaders(RUN_SCENE)
	_check(lists.size() == 1 and lists[0] != ScreenManager.shader_warmup_list and lists[0].scenes.is_empty(),
			"boot_hook: the first run then warms only its own tree")
	ScreenManager._shaders_warmed = false
	ScreenManager._boot_warmed_shadow = shadow + 1
	await ScreenManager._warm_shaders(RUN_SCENE)
	_check(lists.size() == 2 and lists[1] == ScreenManager.shader_warmup_list,
			"boot_hook: a shadow row changed since boot draws the whole list again")
	stage.child_entered_tree.disconnect(record)
	ScreenManager.warm_shaders_on_first_run = false
	ScreenManager._boot_warmed_shadow = -1
	ScreenManager.shader_warmup_list = saved_list
	get_tree().current_scene = saved_scene
	stage.queue_free()
	await get_tree().process_frame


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
