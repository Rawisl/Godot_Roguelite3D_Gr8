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
	"bomb_glow", "boss_core_sphere", "boss_armor_plate",
	"boss_steam_puff", "energy_orb_spark", "skill_fx_particle",
	"weapon_frost_tint", "weapon_heat_tint", "weapon_particle_alpha",
	"weapon_particle_add", "projectile_fallback", "range_ring", "range_ring_ghost",
]
## Code-built materials of units that only show from wave 6 on: LateWarmup draws them instead.
const DEFERRED_MATERIALS := ["knight_glow", "undead_bone", "undead_ring"]

var passes := 0
var fails := 0


func _ready() -> void:
	test_empty_list()
	test_web_list_finds_the_run()
	await test_draws_in_front_and_frees()
	await test_draws_in_batches()
	await test_waits_for_background_compiles()
	await test_gives_up_on_stuck_compiles()
	test_web_list_builds_the_guide_book()
	test_sword_effects_collected()
	test_boss_samples_collected()
	test_code_built_scripts()
	await test_ui_scene_built_under_the_fade()
	await test_ui_parts_in_the_run_only()
	await test_effects_asked_for_in_a_run()
	test_library_sounds()
	await test_sounds_decoded_ahead()
	test_sounds_of_one_map()
	await test_sounds_of_taken_skill()
	test_looping_sound_is_shared()
	test_preload_paths()
	await test_preload_a_few_a_frame_then_finish()
	await test_preload_reads_a_scene_ahead()
	await test_preload_one_file_on_a_thread_at_a_time()
	await test_preload_reads_run_scenes_on_the_main_thread()
	await test_preload_hook()
	test_held_parts()
	test_stage_reads_the_run_light()
	await test_stage_draws_and_frees()
	await test_boot_hook()
	await test_first_run_draws_the_held_scripts()
	await test_hook_off_does_nothing()
	await test_hook_runs_once_for_the_run()
	test_deferred_parts()
	test_warmup_order()
	test_menu_list()
	await test_warm_in_menu()
	await test_warm_menu_room()
	await test_reveal_in_steps()
	await test_late_warmup()
	test_damage_numbers_warm_up()
	test_run_warmup()
	test_dark_point_warmup()
	await test_bosses_drawn_ahead()
	await test_bosses_of_the_run()
	await test_run_rehearsal()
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
	var deferred := {}
	for part in WEB_LIST.deferred_parts():
		for path in part.shader_files:
			deferred[path] = true
	for name in DEFERRED_MATERIALS:
		var path := "res://art/materials/%s.tres" % name
		_check(not listed.has(path) and deferred.has(path),
				"web_list_finds_the_run: %s waits for the late warm-up" % path.get_file())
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


## With items_per_frame, the warm-up draws a few items at a time, each batch in groups of its own
## that go once drawn, and reports each batch until all are drawn.
func test_draws_in_batches() -> void:
	var stage := _stage()
	var warmup := ShaderWarmup.new()
	warmup.list = _small_list()
	warmup.items_per_frame = 2
	var steps: Array = []
	var most_groups := [0]
	warmup.progress.connect(func(done: int, total: int) -> void:
		steps.append([done, total])
		most_groups[0] = maxi(most_groups[0], warmup.get_children().filter(func(n: Node) -> bool:
			return n is Node3D and not n.is_queued_for_deletion()).size()))
	var finished := [false]
	warmup.finished.connect(func() -> void: finished[0] = true)
	stage.add_child(warmup)
	var deadline := Time.get_ticks_msec() + 10000
	while not finished[0] and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var total: int = steps[-1][1] if not steps.is_empty() else 0
	var rising := true
	for i in range(1, steps.size()):
		rising = rising and steps[i][0] - steps[i - 1][0] == mini(2, total - steps[i - 1][0])
	_check(finished[0] and total > 2 and steps.size() == ceili(total / 2.0) and rising and steps[-1][0] == total,
			"draws_in_batches: %d items in %d batches of up to two" % [total, steps.size()])
	_check(most_groups[0] == 2, "draws_in_batches: only the batch being drawn is in the tree")
	var boot := ShaderWarmup.new()
	boot.list = _small_list()
	boot.slice_boot_work = true
	var boot_steps: Array = []
	boot.progress.connect(func(done: int, count: int) -> void: boot_steps.append([done, count]))
	stage.add_child(boot)
	_check(boot_steps.is_empty(), "desktop boot yields before drawing")
	await boot.finished
	_check(not boot_steps.is_empty() and boot_steps[0] == [1, total] and boot_steps[-1] == [total, total],
			"desktop boot starts with one item and draws the full list")
	stage.queue_free()


## With background compiles (the patched Web template) every sample stays in the tree until the
## browser reports no program left.
func test_waits_for_background_compiles() -> void:
	var stage := _stage()
	var warmup := ShaderWarmup.new()
	warmup.list = _small_list()
	warmup.items_per_frame = 1
	var pending := [3]
	var held := [false]
	WarmupView.pending_source = func() -> int:
		return pending[0]
	var steps: Array = []
	warmup.progress.connect(func(done: int, total: int) -> void: steps.append([done, total]))
	var finished := [false]
	warmup.finished.connect(func() -> void: finished[0] = true)
	stage.add_child(warmup)
	for i in 120:
		await get_tree().process_frame
	var total: int = steps[-1][1] if not steps.is_empty() else 0
	var groups := warmup.get_children().filter(func(n: Node) -> bool:
		return n is Node3D and not n.is_queued_for_deletion()).size() if is_instance_valid(warmup) else 0
	held[0] = not finished[0] and groups > 2 and steps[-1][0] < total
	_check(held[0], "background_compiles: all %d groups stay drawn while programs compile" % groups)
	while pending[0] > 0:
		pending[0] -= 1
		await get_tree().process_frame
	# One item a frame: how long it takes grows with the number of shaders in the project.
	for i in 900:
		if finished[0]:
			break
		await get_tree().process_frame
	var rising := true
	for i in range(1, steps.size()):
		rising = rising and steps[i][0] >= steps[i - 1][0]
	_check(finished[0] and rising and steps[-1][0] == total,
			"background_compiles: finishes with a full, never falling progress")
	WarmupView.pending_source = Callable()
	stage.queue_free()


## A program the browser never reports does not hold the loading screen for good.
func test_gives_up_on_stuck_compiles() -> void:
	var before := WarmupView.stall_seconds
	WarmupView.stall_seconds = 0.2
	WarmupView.pending_source = func() -> int:
		return 2
	var returned := [false]
	var wait := func() -> void:
		await WarmupView.shaders_compiled(get_tree())
		returned[0] = true
	wait.call()
	await get_tree().create_timer(1.0, true, false, true).timeout
	_check(returned[0], "background_compiles: gives up when nothing finishes")
	_check(not WarmupView.background_allowed(), "background_compiles: off again once the warm-ups are gone")
	var uncovered := ShaderWarmup.new()
	uncovered.list = _small_list()
	uncovered.covered = false
	var stage := _stage()
	stage.add_child(uncovered)
	_check(not WarmupView.background_allowed(), "background_compiles: never asked for behind the menu")
	stage.queue_free()
	WarmupView.pending_source = Callable()
	WarmupView.stall_seconds = before


func test_web_list_builds_the_guide_book() -> void:
	_check(ENCYCLOPEDIA in WEB_LIST.ui_scenes, "web_list_builds_the_guide_book: the encyclopedia is in the UI scenes")


## What a sword shows waits for the first run's fade with the other weapons, and nothing of it is left out: it would
## be compiled in the middle of a fight.
func test_sword_effects_collected() -> void:
	var found := ShaderWarmup.collect(WEB_LIST.card_list())
	var drawn := {}
	for mat in found["materials"]:
		if mat is ShaderMaterial:
			drawn[(mat as ShaderMaterial).shader.resource_path.get_file()] = true
	for file: String in ["fire_sword_slash", "frost_sword_slash", "thunder_sword_slash", "twin_tornado_funnel",
			"twin_tornado_ground", "rampage_sword_slash", "rampage_sword_ground", "enemy_ally"]:
		_check(drawn.has(file + ".gdshader"), "sword_effects_collected: %s is drawn before the sword is held" % file)
	_free_found(found)


## The Necromancer hands over every effect it builds later, its phantoms with their skeletons.
func test_boss_samples_collected() -> void:
	var list := ShaderWarmupList.new()
	list.scenes = PackedStringArray(["res://entities/enemy/necromancer/necromancer.tscn"])
	var found := ShaderWarmup.collect(list)
	var shaders := {}
	for entry in found["meshes"]:
		for mat in entry[1]:
			if mat is ShaderMaterial:
				shaders[(mat as ShaderMaterial).shader.resource_path.get_file()] = true
	var wanted := ["necro_energy.gdshader", "necro_ghost.gdshader", "necro_ground.gdshader", "necro_pool.gdshader",
			"necro_solid.gdshader"]
	_check(wanted.all(func(file: String) -> bool: return shaders.has(file)),
			"boss_samples_collected: every spell shader is drawn (%s)" % [shaders.keys()])
	var ghosts: Array = found["sprites"].filter(func(n: Node) -> bool:
		return not n.find_children("*", "Skeleton3D", true, false).is_empty())
	_check(ghosts.size() == 2 and ghosts.all(func(n: Node) -> bool: return n.get_script() == null),
			"boss_samples_collected: both phantoms are drawn whole, skeletons kept (%d)" % ghosts.size())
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
	_check(beam_material != null and ShaderWarmup.holds_shader(beam_material),
			"code_built_scripts: their shaders are kept and stay compiled")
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


func _preload_list() -> ShaderWarmupList:
	var list := ShaderWarmupList.new()
	list.preload_folders = PackedStringArray(["res://data/weapons"])
	list.ui_scenes = PackedStringArray([ENCYCLOPEDIA])
	list.scenes = PackedStringArray(["res://data/weapons/frost.tres"])
	return list


## The page is told of the run's effects only while nothing asks for more, and no longer once the run is gone.
func test_effects_asked_for_in_a_run() -> void:
	# The warm-up of the test before goes at the end of its frame, and asks until then.
	await get_tree().process_frame
	var run := Node.new()
	var hidden := Node.new()
	var cover := Node.new()
	for node: Node in [run, hidden, cover]:
		add_child(node)
	_check(WarmupView._asked() == "false", "nothing asked for: every shader compiles as it is drawn")
	WarmupView.allow_background_effects(run)
	_check(WarmupView._asked() == "window.godotShadersEffects === true ? 3 : false", "a run lets its effects come in late")
	WarmupView.allow_background_hidden(hidden)
	_check(WarmupView._asked().ends_with("? 3 : 2"), "a hidden view of the run keeps its own way on an older page")
	WarmupView.allow_background(cover)
	_check(WarmupView._asked() == "true", "a loading screen covers everything")
	cover.free()
	hidden.free()
	run.free()
	_check(WarmupView._asked() == "false", "the run takes it with it")


func test_library_sounds() -> void:
	var library := AudioManager.library
	var sounds := SoundWarmup.library_sounds(library)
	var entry: SfxEntry = library.entries[0]
	_check(entry.stream in sounds, "the library's sounds are decoded")
	var takes := library.entries.filter(func(one: SfxEntry) -> bool: return not one.variants.is_empty())
	_check(takes.is_empty() or takes[0].variants.all(func(take: AudioStream) -> bool: return take in sounds), "with their other takes")
	_check(SoundWarmup.library_sounds(null).is_empty(), "no library, no sounds")
	for file in SoundWarmup.LOOPED:
		_check(ResourceLoader.exists("res://audio/sfx/skills/%s.ogg" % file), "looped sound %s is there" % file)


## Each sound is decoded once, long ones not at all, and finish() leaves none.
func test_sounds_decoded_ahead() -> void:
	for phone: bool in [false, true]:
		var decoded: Array[AudioStream] = []
		var warmup := SoundWarmup.new()
		warmup.library = AudioManager.library
		warmup.on_phone = phone
		warmup.decode = func(sound: AudioStream) -> void: decoded.append(sound)
		add_child(warmup)
		await get_tree().process_frame
		await get_tree().process_frame
		var in_menu := decoded.size()
		_check(in_menu > 0 and not warmup.is_done(), "a few sounds in the first frames (phone: %s)" % phone)
		warmup.covered = true
		await get_tree().process_frame
		await get_tree().process_frame
		_check(decoded.size() - in_menu > in_menu, "more behind a loading screen: %d, then %d (phone: %s)" % [in_menu, decoded.size() - in_menu, phone])
		warmup.finish()
		_check(warmup.is_done(), "finish() leaves none (phone: %s)" % phone)
		var once := {}
		var longest := 0.0
		for sound in decoded:
			once[sound] = true
			longest = maxf(longest, sound.get_length())
		_check(once.size() == decoded.size(), "each once, %d in all (phone: %s)" % [decoded.size(), phone])
		_check(longest <= (SoundWarmup.LONGEST_ON_PHONE if phone else SoundWarmup.LONGEST), "none too long (phone: %s)" % phone)
		var of_skills := decoded.any(func(sound: AudioStream) -> bool: return sound.resource_path.begins_with("res://audio/sfx/skills/whirlwind"))
		_check(of_skills != phone, "the skills' sounds on a desktop only (phone: %s)" % phone)
		var hum := load("res://audio/sfx/skills/tails_burn.ogg") as AudioStream
		_check(not hum in decoded and (WebAudio.looped(hum) in decoded) != phone, "a hum in its looping form (phone: %s)" % phone)
		warmup.free()


## The sounds only one map plays wait until a run opens on it.
func test_sounds_of_one_map() -> void:
	var decoded: Array[String] = []
	var warmup := SoundWarmup.new()
	warmup.library = AudioManager.library
	warmup.on_phone = true
	warmup.decode = func(sound: AudioStream) -> void: decoded.append(sound.resource_path)
	add_child(warmup)
	var of_inferno := func(path: String) -> bool:
		return path.begins_with("res://audio/sfx/inferno/") or path.begins_with("res://audio/sfx/siege/")
	warmup.open_map(&"arena")
	warmup.finish()
	_check(not decoded.is_empty() and not decoded.any(of_inferno), "sounds_of_one_map: a run on another map decodes none of the inferno's")
	decoded.clear()
	warmup.open_map(&"inferno")
	_check(not warmup.is_done() and warmup.is_processing(), "sounds_of_one_map: a run in the inferno asks for them")
	warmup.finish()
	_check(decoded.size() > 100 and decoded.all(of_inferno), "sounds_of_one_map: and decodes those alone (%d)" % decoded.size())
	decoded.clear()
	warmup.open_map(&"inferno")
	_check(warmup.is_done(), "sounds_of_one_map: once while the runs stay there")
	# Another map lets go of them, and of what the last run's skills had decoded.
	var kept: Array[AudioStream] = []
	warmup.keep_only = func(sounds: Array[AudioStream]) -> void: kept.assign(sounds)
	var skill := load("res://audio/sfx/skills/eclipse_burst.ogg") as AudioStream
	warmup.add_soon([skill])
	while not warmup._soon.is_empty():
		await get_tree().process_frame
	var held := warmup._held.size()
	warmup.open_map(&"arena")
	_check(not kept.is_empty() and kept.size() < held and kept == warmup._held and not skill in kept
			and not kept.any(func(sound: AudioStream) -> bool: return of_inferno.call(sound.resource_path)),
			"sounds_of_one_map: another map lets go of them (%d of %d kept)" % [kept.size(), held])
	decoded.clear()
	warmup.open_map(&"inferno")
	warmup.finish()
	_check(decoded.size() > 100 and decoded.all(of_inferno), "sounds_of_one_map: and back there they are decoded again")
	warmup.free()


## The sounds of a skill just taken are decoded during the fight too, one at a time and each once.
func test_sounds_of_taken_skill() -> void:
	var decoded: Array[String] = []
	var warmup := SoundWarmup.new()
	warmup.on_phone = true
	warmup.may_decode = func() -> bool: return false
	warmup.decode = func(sound: AudioStream) -> void: decoded.append(sound.resource_path.get_file())
	add_child(warmup)
	var sfx := preload("res://audio/skill_sfx.gd").new()
	add_child(sfx)
	var was: SoundWarmup = ScreenManager.sound_warmup
	ScreenManager.sound_warmup = warmup
	EventBus.skill_granted.emit(&"eclipse", &"ACTIVE", 1, 0)
	EventBus.reward_picked.emit(&"eclipse", &"ACTIVE", 1)
	await get_tree().process_frame
	_check(decoded.size() <= 1, "sounds_of_taken_skill: not all in one frame")
	var give_up := Time.get_ticks_msec() + 5000
	while not warmup._soon.is_empty() and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	decoded.sort()
	_check(decoded == ["eclipse_burst.ogg", "eclipse_charged.ogg", "eclipse_close.ogg", "eclipse_hit.ogg"],
			"sounds_of_taken_skill: each once, in the fight (%s)" % [decoded])
	var rain := sfx.sounds_of(&"blade_rain").map(func(sound: AudioStream) -> String: return sound.resource_path.get_file())
	_check(["blade_rain.ogg", "blade_rain_high.ogg", "blade_rain_land.ogg", "ground_pound_1.ogg"].all(rain.has),
			"sounds_of_taken_skill: Blade Rain's too, which no cue plays (%s)" % [rain])
	for id: StringName in WEB_LIST.skill_files:
		sfx.sounds_of(id)
	_check(sfx.sounds_of(&"no_such_skill").is_empty(), "sounds_of_taken_skill: a card without sounds has none")
	ScreenManager.sound_warmup = was
	sfx.free()
	warmup.free()


func test_looping_sound_is_shared() -> void:
	var ogg := load("res://audio/sfx/skills/tails_burn.ogg") as AudioStreamOggVorbis
	var copy := WebAudio.looped(ogg) as AudioStreamOggVorbis
	_check(copy != ogg and copy.loop and not ogg.loop, "a looping copy, the sound itself untouched")
	_check(WebAudio.looped(ogg) == copy, "the same copy for the next cast")
	var wav := WebAudio.looped(PoisonPool.SIZZLE) as AudioStreamWAV
	_check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_end == int(wav.get_length() * wav.mix_rate), "a wav loops to its end")
	_check(WebAudio.looped(null) == null, "no sound, no copy")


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
	_check(not web.any(func(p: String) -> bool: return p in ["res://main.tscn", "res://run_base.tscn"]),
			"preload_paths: the run's own scene is in no folder that is swept, building it on the side leaves nodes behind")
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


## With all a run scene is made of in memory, the loading thread has only the scene itself left (RunPreload.add_scene).
func test_preload_reads_a_scene_ahead() -> void:
	var scene := "res://ui/screens/run_end.tscn"
	var files := RunPreload.files_of(scene)
	_check(files.size() > 3 and not files.has(scene) and files.any(func(p: String) -> bool: return p.ends_with(".gd")),
			"preload_reads_a_scene_ahead: its %d files are listed, scripts too" % files.size())
	var early := files.filter(func(path: String) -> bool:
		return path.ends_with(".tscn") and Array(ResourceLoader.get_dependencies(path)).any(func(needed: String) -> bool:
			return files.find(RunPreload._path_of(needed)) > files.find(path)))
	_check(early.is_empty(), "preload_reads_a_scene_ahead: no scene comes before what it needs %s" % [early])
	var loader := RunPreload.new()
	loader.list = ShaderWarmupList.new()
	add_child(loader)
	await get_tree().process_frame
	_check(loader.is_done() and not loader.has_read(scene), "preload_reads_a_scene_ahead: not read until asked")
	loader.add_scene(scene)
	loader.may_read = func() -> bool: return false
	var held := loader.held.size()
	for i in 3:
		await get_tree().process_frame
	_check(not loader.is_done() and loader.held.size() == held, "preload_reads_a_scene_ahead: asked, it waits until it may read")
	loader.finish()
	_check(loader.has_read(scene) and RunPreload.files_of(scene).is_empty(),
			"preload_reads_a_scene_ahead: then nothing but the scene is left")
	loader.queue_free()


## Two scenes on their way on threads at once can hang for good: the queue and the boot warm-up take turns (RunPreload).
func test_preload_one_file_on_a_thread_at_a_time() -> void:
	var loader := RunPreload.new()
	loader.threaded = true
	loader.list = _preload_list()
	var gate := {"open": false}
	loader.may_read_scenes = func() -> bool: return gate.open
	add_child(loader)
	var first_scene := loader._paths.find_custom(RunPreload._is_scene)
	_check(first_scene > 0 and loader._paths.slice(first_scene).all(RunPreload._is_scene),
			"preload_one_at_a_time: the queue has its scenes last")
	RunPreload._is_thread_busy = true
	for i in 5:
		await get_tree().process_frame
	_check(not loader._pending, "preload_one_at_a_time: the queue asks for nothing while another file is on its way")
	RunPreload._is_thread_busy = false
	for i in 600:
		if loader._next >= first_scene:
			break
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	_check(not loader._pending and not loader.is_done() or ResourceLoader.has_cached(loader._paths[-1]),
			"preload_one_at_a_time: its scenes wait for the boot warm-up")
	var read := await RunPreload.read_alone(get_tree(), "res://ui/screens/run_end.tscn", "PackedScene")
	_check(read is PackedScene and not RunPreload._is_thread_busy and RunPreload._asking == 0,
			"preload_one_at_a_time: a file read alone comes back and lets the next one go")
	gate.open = true
	for i in 1200:
		if loader.is_done():
			break
		await get_tree().process_frame
	_check(loader.is_done() and not RunPreload._is_thread_busy, "preload_one_at_a_time: then the queue reads to its end")
	loader.queue_free()


## The loading thread hung on the scripts of the run scenes: the main thread reads those, before any other scene.
func test_preload_reads_run_scenes_on_the_main_thread() -> void:
	var scene := "res://ui/screens/run_end.tscn"
	var loader := RunPreload.new()
	loader.threaded = true
	loader.list = _preload_list()
	loader.main_scenes = [scene]
	loader.may_read_scenes = func() -> bool: return false
	add_child(loader)
	_check(loader._paths.find(scene) == loader._paths.find_custom(RunPreload._is_scene) and loader._paths.count(scene) == 1,
			"preload_main_scenes: they come once, before the other scenes")
	_check(not loader.has_read_main_scenes(), "preload_main_scenes: still to come")
	var on_thread := false
	for i in 600:
		if loader.has_read_main_scenes():
			break
		on_thread = on_thread or loader._pending and loader._paths[loader._next] == scene
		await get_tree().process_frame
	_check(loader.has_read_main_scenes() and not on_thread and loader.held.any(func(r: Resource) -> bool: return r.resource_path == scene),
			"preload_main_scenes: read and held, never on the thread, while the other scenes wait")
	loader.queue_free()
	await get_tree().process_frame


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


## What a split web build leaves out of its boot, cut up for the menu and the loading card.
func test_held_parts() -> void:
	var list := preload("res://art/warmup/web_shader_warmup.tres") as ShaderWarmupList
	var held := list.boot_files()
	_check(held.scenes.size() > 0 and held.shader_files.size() > 0 and held.scene_folders.is_empty() and held.shader_folders.is_empty(),
			"held_parts: the boot list by name, its folders read")
	held.add(list.menu_list())
	held.add(list.card_list())
	var all := {}
	for path in held.scenes + held.shader_files + held.code_built_scripts:
		all[path] = true
	var drawn := {held.scenes[0]: true, held.shader_files[0]: true}
	var parts := held.parts_without(drawn, 6)
	var seen := {}
	var small := true
	var twice := false
	for part in parts:
		var files := part.scenes + part.shader_files + part.code_built_scripts
		small = small and files.size() <= 6 and not files.is_empty()
		for path in files:
			twice = twice or seen.has(path)
			seen[path] = true
	_check(small and not twice, "held_parts: small parts, each file once")
	_check(seen.size() == all.size() - 2 and not seen.has(held.scenes[0]) and not seen.has(held.shader_files[0]),
			"held_parts: every file but the ones already drawn")


func test_stage_reads_the_run_light() -> void:
	var level := (load("res://levels/arena/arena_level.tscn") as PackedScene).instantiate() as Node3D
	var light := (load(WarmupStage.LIGHT_SCENE) as PackedScene).instantiate()
	var held := Node3D.new()
	add_child(held)
	held.add_child(level)
	var env := (light.get_node(^"Environment") as WorldEnvironment).environment
	_check(env != null and env.fog_enabled and (level.get_node(^"Environment") as WorldEnvironment).environment == env,
			"stage_reads_the_run_light: the arena's environment, fog on")
	var sun := light.get_node(^"DirectionalLight3D") as DirectionalLight3D
	var arena_sun := level.get_node(^"DirectionalLight3D") as DirectionalLight3D
	_check(sun.shadow_enabled and arena_sun.shadow_enabled and sun.directional_shadow_mode == arena_sun.directional_shadow_mode \
			and is_equal_approx(sun.directional_shadow_max_distance, arena_sun.directional_shadow_max_distance),
			"stage_reads_the_run_light: the run level's sun with its shadows")
	var camera := light.get_node(^"Camera3D") as Camera3D
	_check(camera.projection == (level.get_node(^"CameraRig/Camera3D") as Camera3D).projection, "stage_reads_the_run_light: a camera like the run's")
	light.free()
	held.free()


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
	ScreenManager._shaders_warmed = false
	ScreenManager._boot_warmed_shadow = shadow
	ScreenManager._boot_warmed_scaled = not ScreenManager._is_scaled()
	await ScreenManager._warm_shaders(RUN_SCENE)
	_check(lists.size() == 3 and lists[2] == ScreenManager.shader_warmup_list,
			"boot_hook: so does a 3D resolution that left 100% since")
	stage.child_entered_tree.disconnect(record)
	ScreenManager.warm_shaders_on_first_run = false
	ScreenManager._boot_warmed_shadow = -1
	ScreenManager.shader_warmup_list = saved_list
	get_tree().current_scene = saved_scene
	stage.queue_free()
	await get_tree().process_frame


## The scripts the Web boot leaves to the card are drawn with it: they were dropped, so a boss's entrance was drawn cold.
func test_first_run_draws_the_held_scripts() -> void:
	const STARS := "res://entities/hazard/stun_stars.gd"
	var stage := _stage(true)
	var saved := [get_tree().current_scene, ScreenManager.shader_warmup_list, ScreenManager._boot_warmed_shadow, ScreenManager._boot_warmed_scaled]
	get_tree().current_scene = stage
	var list := ShaderWarmupList.new()
	list.code_built_scripts = PackedStringArray([STARS])
	list.card_paths = PackedStringArray(["res://entities/hazard/"])
	ScreenManager.shader_warmup_list = list
	ScreenManager.warm_shaders_on_first_run = true
	ScreenManager._shaders_warmed = false
	ScreenManager._boot_warmed_shadow = int(QualitySettings.current(&"shadow_quality"))
	ScreenManager._boot_warmed_scaled = ScreenManager._is_scaled()
	ScreenManager._card_warm_left = true
	var drawn: Array[String] = []
	stage.child_entered_tree.connect(func(node: Node) -> void:
		if node is ShaderWarmup:
			drawn.append_array((node as ShaderWarmup).list.code_built_scripts))
	await ScreenManager._warm_shaders(RUN_SCENE)
	_check(drawn == [STARS] and not ScreenManager._card_warm_left, "first_run_draws_the_held_scripts: %s" % [drawn])
	ScreenManager.warm_shaders_on_first_run = false
	ScreenManager._shaders_warmed = false
	get_tree().current_scene = saved[0]
	ScreenManager.shader_warmup_list = saved[1]
	ScreenManager._boot_warmed_shadow = saved[2]
	ScreenManager._boot_warmed_scaled = saved[3]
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


## Deferred files leave the boot list and come back as small parts.
func test_deferred_parts() -> void:
	var list := ShaderWarmupList.new()
	list.scene_folders = PackedStringArray(["res://entities/enemy"])
	list.shader_folders = PackedStringArray(["res://art/materials"])
	list.deferred_paths = PackedStringArray(["res://entities/enemy/undead.tscn", "res://art/materials/undead_",
			"res://entities/enemy/captain.tscn", "res://art/materials/necro_"])
	var found := ShaderWarmup.collect(list)
	var paths := {}
	for material in found["materials"]:
		paths[material.resource_path] = true
	_check(not paths.has("res://art/materials/undead_bone.tres") and not paths.has("res://art/materials/necro_star.tres"),
			"deferred_parts: deferred materials leave the boot list")
	_check(paths.has("res://art/materials/bomb_glow.tres"), "deferred_parts: the rest of the folder stays")
	for node in found["sprites"] + found["particles"]:
		node.free()
	var small := true
	var all: Array = []
	for part in list.deferred_parts(3):
		small = small and part.scenes.size() + part.shader_files.size() <= 3 and (part.scenes.is_empty() or part.shader_files.is_empty())
		all.append_array(Array(part.scenes) + Array(part.shader_files))
	_check(small, "deferred_parts: each part is one scene or up to three shader files")
	_check(all[0] == "res://entities/enemy/undead.tscn" and all.has("res://entities/enemy/captain.tscn"),
			"deferred_parts: every part comes in the list's order")


## The Web boot list leaves the menu paths out and menu_list() holds just them, less deferred ones.
func test_menu_list() -> void:
	var list := ShaderWarmupList.new()
	list.shader_folders = PackedStringArray(["res://art/materials"])
	list.menu_paths = PackedStringArray(["res://art/materials/weapon_", "res://art/materials/undead_"])
	list.deferred_paths = PackedStringArray(["res://art/materials/undead_"])
	var boot := list.boot_list()
	var boot_paths := {}
	for material in ShaderWarmup.collect(boot)["materials"]:
		boot_paths[material.resource_path] = true
	_check(not boot_paths.has("res://art/materials/weapon_particle_add.tres") and boot_paths.has("res://art/materials/bomb_glow.tres"),
			"menu_list: the boot list leaves the menu paths out")
	_check(list.deferred_paths.size() == 1, "menu_list: the list itself is left as it was")
	var menu := list.menu_list()
	_check(menu.shader_files.has("res://art/materials/weapon_particle_add.tres")
			and not menu.shader_files.has("res://art/materials/undead_bone.tres")
			and not menu.shader_files.has("res://art/materials/bomb_glow.tres"),
			"menu_list: only the menu paths, the deferred ones left to the first run")
	list.card_paths = PackedStringArray(["res://art/materials/weapon_particle"])
	var card := list.card_list()
	_check(card.shader_files.has("res://art/materials/weapon_particle_add.tres")
			and not list.menu_list().shader_files.has("res://art/materials/weapon_particle_add.tres")
			and not ShaderWarmup.collect(list.boot_list())["materials"].any(func(m: Material) -> bool:
				return m.resource_path == "res://art/materials/weapon_particle_alpha.tres"),
			"menu_list: card paths go to the card list only, and both stay out of the boot")
	var web_card := WEB_LIST.card_list()
	var web_menu := WEB_LIST.menu_list()
	var shared := Array(web_card.scenes + web_card.shader_files).filter(func(p: String) -> bool:
		return p in web_menu.scenes or p in web_menu.shader_files)
	_check(web_card.scenes.has("res://entities/enemy/bulwark.tscn") and shared.is_empty()
			and not web_menu.scenes.has("res://entities/commander/commander.tscn"),
			"menu_list: the web card list takes the first boss, the menu none of it nor the commander")


## The menu draws the held-back list in a hidden view with its own world, then lets it go.
func test_warm_in_menu() -> void:
	var list := ShaderWarmupList.new()
	list.shader_folders = PackedStringArray(["res://art/materials"])
	list.menu_paths = PackedStringArray(["res://art/materials/weapon_"])
	var old_list: ShaderWarmupList = ScreenManager.shader_warmup_list
	ScreenManager.shader_warmup_list = list
	var old_warmed: bool = ScreenManager._shaders_warmed
	ScreenManager._shaders_warmed = false
	ScreenManager._menu_warm_left = true
	var done := [false]
	var on_done := func() -> void: done[0] = true
	ScreenManager.menu_warm_finished.connect(on_done)
	var can_warm: Callable = ScreenManager.menu_can_warm
	ScreenManager.menu_can_warm = func() -> bool: return false
	ScreenManager._warm_in_menu()
	_check(ScreenManager.get_node_or_null("MenuWarmupView") == null and ScreenManager._menu_warm_left,
			"warm_in_menu: where a shader stops the page, the list is left to the first run's loading")
	ScreenManager.menu_can_warm = can_warm
	ScreenManager._warm_in_menu()
	var view := ScreenManager.get_node_or_null("MenuWarmupView") as SubViewport
	_check(view != null and view.own_world_3d, "warm_in_menu: drawn in a hidden view with a world of its own")
	var deadline := Time.get_ticks_msec() + 10000
	while not done[0] and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await get_tree().process_frame
	_check(done[0] and not ScreenManager._menu_warm_left and ScreenManager.get_node_or_null("MenuWarmupView") == null,
			"warm_in_menu: finishes and lets the view go")
	ScreenManager.menu_warm_finished.disconnect(on_done)
	ScreenManager.shader_warmup_list = old_list
	ScreenManager._shaders_warmed = old_warmed


## The menu room is built in a hidden view of its own, its meshes shown a few at a time, then let go.
func test_warm_menu_room() -> void:
	var steps: Array[float] = []
	var seen := [0]
	await ScreenManager._warm_menu_room(func(ratio: float) -> void:
		steps.append(ratio)
		var view := ScreenManager.get_node_or_null("MenuRoomWarmupView") as SubViewport
		if view != null and view.own_world_3d:
			seen[0] += 1)
	for i in 2:
		await get_tree().process_frame
	_check(steps.size() > 1 and is_equal_approx(steps[-1], 1.0) and seen[0] == steps.size(),
			"warm_menu_room: %d steps in a view of its own, up to all shown" % steps.size())
	_check(ScreenManager.get_node_or_null("MenuRoomWarmupView") == null, "warm_menu_room: the view goes once drawn")
	var room := (load(ScreenManager.MENU_ROOM_SCENE) as PackedScene).instantiate() as MenuRoom
	var view := SubViewport.new()
	view.own_world_3d = true
	add_child(view)
	view.add_child(room)
	var before := room.find_children("*", "GeometryInstance3D", true, false)
	ChestWarmup.set_up(room)
	var added := room.find_children("*", "GeometryInstance3D", true, false).filter(func(node: Node) -> bool: return not node in before)
	var hidden := added.filter(func(node: Node) -> bool: return not (node as Node3D).is_visible_in_tree())
	_check(added.size() > 20 and hidden.is_empty(), "the chest screen's things all stand in the room: %d, hidden %s" % [added.size(), hidden])
	_check(room.find_children("*", "ChestSignpost", true, false).size() == 1 and room.find_children("*", "ChestPortal", true, false).size() == 1,
			"the signpost and the portal among them")
	var meshes: Array[GeometryInstance3D] = []
	meshes.assign(added)
	ChestWarmup.keep(meshes)
	var post := room.find_children("*", "ChestSignpost", true, false)[0] as Node
	_check(post.find_children("*", "MeshInstance3D", true, false).all(func(part: MeshInstance3D) -> bool: return ShaderWarmup.holds_shader(part.material_override)),
			"the signpost's shaders are held")
	_check(room.find_children("Lid", "", true, false).size() == ChestScreen.CHEST_IDS.size(), "and a chest of each type")
	view.free()


## A scene is shown a few new materials a frame, what shares one along with it, and ends as it was.
func test_reveal_in_steps() -> void:
	var root := Node3D.new()
	var items: Array[MeshInstance3D] = []
	for i in 8:
		var item := MeshInstance3D.new()
		item.mesh = BoxMesh.new()
		item.material_override = StandardMaterial3D.new() if i != 7 else items[0].material_override
		item.layers = 2 if i == 3 else 1
		root.add_child(item)
		items.append(item)
	items[5].visible = false
	add_child(root)
	var done := [false]
	var go := func() -> void:
		await ScreenManager._reveal_in_steps(root, 3)
		done[0] = true
	go.call()
	var first := items.filter(func(item: MeshInstance3D) -> bool: return item.layers != 0).size()
	while not done[0]:
		await get_tree().process_frame
	# Three with a new material, and the hidden one, which is left alone.
	_check(first == 4, "reveal_in_steps: only the first few are drawn at once (%d)" % first)
	var kept := true
	for i in 8:
		kept = kept and items[i].layers == (2 if i == 3 else 1)
	_check(kept and not items[5].visible, "reveal_in_steps: everything has its own layers again")
	root.queue_free()


## The rehearsal fades the occluders and shows a poise mark for a frame or two, then puts all back.
func test_run_rehearsal() -> void:
	var root := Node3D.new()
	add_child(root)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var wall := MeshInstance3D.new()
	wall.mesh = BoxMesh.new()
	var dither := ShaderMaterial.new()
	dither.shader = preload("res://art/shaders/toon_dither.gdshader")
	wall.material_override = dither
	var occluder := Node3D.new()
	occluder.add_to_group(OcclusionManager.OCCLUDER_GROUP)
	occluder.add_child(wall)
	root.add_child(occluder)
	var telegraphs := TelegraphFxManager.new()
	root.add_child(telegraphs)
	var children := root.get_child_count()
	var done := [false]
	var go := func() -> void:
		await RunRehearsal.play(root)
		done[0] = true
	go.call()
	await get_tree().process_frame
	var faded := DitherFade.get_alpha(wall) < 1.0 and wall.get_child_count() == 1 and root.get_child_count() == children + 1
	var laid := telegraphs.get_active_count()
	while not done[0]:
		await get_tree().process_frame
	await get_tree().process_frame
	_check(laid >= 2 and telegraphs.get_active_count() == 0, "run_rehearsal: both looks of a telegraph show and go")
	_check(faded, "run_rehearsal: the occluder fades with a shadow copy and the poise mark shows")
	_check(DitherFade.get_alpha(wall) == 1.0 and wall.material_override == dither and wall.get_child_count() == 0
			and root.get_child_count() == children, "run_rehearsal: everything is put back")
	occluder.remove_from_group(OcclusionManager.OCCLUDER_GROUP)
	root.queue_free()


## A damage number shows its digits while the warm-up draws and is free again after it.
func test_damage_numbers_warm_up() -> void:
	var layer := DamageNumberLayer.new()
	add_child(layer)
	var in_group := layer.is_in_group(ShaderWarmup.UI_GROUP)
	layer.warm_up()
	var shown := layer._labels[0].visible
	layer.end_warm_up()
	_check(in_group and shown and not layer._labels[0].visible, "damage_numbers: the digits are drawn once, then hidden")
	layer.queue_free()


## LateWarmup draws every deferred file once, as the first run opens, so no boss intro stops for it.
func test_late_warmup() -> void:
	var list := ShaderWarmupList.new()
	list.shader_folders = PackedStringArray(["res://art/materials"])
	list.deferred_paths = PackedStringArray(["res://art/materials/undead_", "res://art/materials/necro_", "res://art/materials/knight_glow"])
	var late := LateWarmup.new()
	late.list = list
	late.view_parent = self
	late.waves_cleared_override = 0
	add_child(late)
	var drawn: Array = []
	var views := [0]
	late.part_drawn.connect(func(part: ShaderWarmupList) -> void: drawn.append_array(part.shader_files))
	late.view_opened.connect(func() -> void: views[0] += 1)
	_check(not await _intro_was_held(&"bulwark", 5) and drawn.is_empty(), "late_warmup: a boss intro draws nothing and is not held")
	await late.on_map_opened()
	_check(drawn.has("res://art/materials/undead_bone.tres") and drawn.has("res://art/materials/necro_wave.tres")
			and drawn.has("res://art/materials/knight_glow.tres"), "late_warmup: a run opens with every deferred file drawn")
	_check(views[0] > 1 and late.get_child_count() == 0 and get_tree().root.find_children("LateWarmupView", "", true, false).is_empty(),
			"late_warmup: each part has its hidden view, gone once drawn")
	var count := drawn.size()
	await late.on_map_opened()
	_check(drawn.size() == count, "late_warmup: a second run draws nothing again")
	late.queue_free()
	await test_late_queue(list)
	await test_taken_skill()
	await test_folders_read_once()
	await test_gentle_collect()
	await test_gentle_rests()
	test_kept_without_pictures()
	await test_late_warmup_retry(list)
	await test_late_warmup_stuck_part(list)


## Where shaders compile while the game goes on, the deferred ones and what the caller leaves are drawn during the fight.
func test_late_queue(list: ShaderWarmupList) -> void:
	var late := AheadLateWarmup.new()
	late.list = list
	late.view_parent = self
	late.waves_cleared_override = 0
	add_child(late)
	var drawn: Array = []
	late.part_drawn.connect(func(part: ShaderWarmupList) -> void: drawn.append_array(part.shader_files))
	var later := ShaderWarmupList.new()
	later.shader_files = PackedStringArray(["res://art/materials/passive_halo.tres"])
	list.passive_files = {&"elemental_resonance": PackedStringArray(["passive_halo."])}
	await late.on_map_opened(later)
	_check(drawn.is_empty(), "late_queue: the loading screen waits for none of them")
	var give_up := Time.get_ticks_msec() + 30000
	while not drawn.has("res://art/materials/passive_halo.tres") and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	_check(drawn.has("res://art/materials/necro_wave.tres") and drawn.back() == "res://art/materials/passive_halo.tres",
			"late_queue: the fight draws them, a top tier card last")
	var count := drawn.size()
	late.add_new_files()
	await late.on_map_opened(later)
	await get_tree().create_timer(LateWarmup.LATER_GAP * 2.0).timeout
	_check(drawn.size() == count, "late_queue: the next run draws none again, though new files came")
	late.queue_free()
	list.passive_files = {}


## A gentle warm-up reads its files over several frames and finds the same as one that reads them at once.
func test_gentle_collect() -> void:
	var list := WEB_LIST.skill_list([&"eclipse", &"ice_lotus", &"soul_lantern"])
	var at_once := ShaderWarmup.collect(list)
	var warmup := ShaderWarmup.new()
	warmup.list = list
	warmup.gentle = true
	warmup.items_per_frame = 4
	var most := [0]
	var before := [0]
	warmup.progress.connect(func(done: int, _total: int) -> void:
		most[0] = maxi(most[0], done - before[0])
		before[0] = done)
	add_child(warmup)
	var shader_of := func(material: Material) -> String: return (material as ShaderMaterial).shader.resource_path if material is ShaderMaterial else material.resource_path
	var in_steps: Dictionary = await warmup._collect_in_steps(ShaderWarmup._sources(list))
	_check(in_steps["materials"].map(shader_of) == at_once["materials"].map(shader_of) and in_steps["meshes"].size() == at_once["meshes"].size(), "gentle: finds the same files")
	if before[0] < in_steps["materials"].size():
		await warmup.finished
	_check(before[0] >= at_once["materials"].size() and most[0] <= 4, "gentle: draws them all, no more than 4 at a time (%d)" % most[0])


## While the boot's fox runs in, a gentle warm-up draws nothing and no file is read; then it goes on to its end.
func test_gentle_rests() -> void:
	var warmup := ShaderWarmup.new()
	warmup.list = WEB_LIST.skill_list([&"ice_lotus"])
	warmup.gentle = true
	warmup.items_per_frame = 4
	var drawn := [0]
	warmup.progress.connect(func(done: int, _total: int) -> void: drawn[0] = done)
	var was_booting := ScreenManager.booting
	ScreenManager.booting = true
	ShaderWarmup.resting = true
	add_child(warmup)
	for i in 30:
		await get_tree().process_frame
	_check(drawn[0] == 0 and is_instance_valid(warmup) and not ScreenManager._may_work(), "gentle: rests while the fox runs in")
	ShaderWarmup.resting = false
	_check(ScreenManager._may_work(), "gentle: the other boot work goes on after it")
	ScreenManager.booting = was_booting
	await warmup.finished
	_check(drawn[0] > 0, "gentle: goes on after the rest")


## What the warm-up holds for the whole launch keeps the shaders and lets the pictures go with the map.
func test_kept_without_pictures() -> void:
	var picture := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	var own := ShaderMaterial.new()
	own.shader = Shader.new()
	own.shader.code = "shader_type spatial; uniform sampler2D look; void fragment() { ALBEDO = texture(look, UV).rgb; }"
	own.set_shader_parameter(&"look", picture)
	var plain := StandardMaterial3D.new()
	plain.albedo_texture = picture
	plain.emission_enabled = true
	plain.next_pass = own
	var seen: WeakRef = weakref(picture)
	var shader: WeakRef = weakref(own.shader)
	ShaderWarmup.keep_shader(plain)
	_check(ShaderWarmup.holds_shader(plain) and ShaderWarmup.holds_shader(own), "kept: the shaders of a material and of its next pass")
	var held := ShaderWarmup.kept.size()
	var twin := plain.duplicate() as StandardMaterial3D
	twin.albedo_color = Color.RED
	ShaderWarmup.keep_shader(twin)
	_check(ShaderWarmup.kept.size() == held, "kept: another colour asks for no second copy")
	twin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_check(not ShaderWarmup.holds_shader(twin), "kept: a see-through one is another shader")
	plain = null
	twin = null
	own = null
	picture = null
	_check(seen.get_ref() == null and shader.get_ref() != null, "kept: the picture is let go, the shader stays")


## The folders are read once, a few a frame, until new files come in; the lists made from them stay the same.
func test_folders_read_once() -> void:
	ShaderWarmup.forget_folders()
	var fresh := WEB_LIST._listed_files()
	_check(fresh[0].all(ResourceLoader.exists) and fresh[1].all(ResourceLoader.exists), "folders: all that is listed is there")
	ShaderWarmup.forget_folders()
	var frames := Engine.get_process_frames()
	await ShaderWarmup.read_folders(get_tree(), Array(WEB_LIST.scene_folders + WEB_LIST.shader_folders))
	_check(Engine.get_process_frames() > frames, "folders: read over several frames")
	var folders := ShaderWarmup._listings.size()
	_check(WEB_LIST._listed_files() == fresh and ShaderWarmup._listings.size() == folders, "folders: the same files, and no folder left to read")
	ShaderWarmup._listings["res://art/vfx"] = PackedStringArray(["made_up.tscn"])
	_check(ShaderWarmup._files_in("res://art/vfx", ["tscn"]) == ["res://art/vfx/made_up.tscn"], "folders: not read again")
	ShaderWarmup.forget_folders()
	_check(WEB_LIST._listed_files() == fresh, "folders: read anew after new files came in")


## A skill the player takes is drawn at once, before what the fight had waiting, and only once.
func test_taken_skill() -> void:
	var late := AheadLateWarmup.new()
	late.list = WEB_LIST
	late.view_parent = self
	add_child(late)
	var drawn: Array = []
	late.part_drawn.connect(func(part: ShaderWarmupList) -> void: drawn.append_array(part.shader_files))
	var wanted := Array(WEB_LIST.skill_list([&"eclipse"]).shader_files)
	var waiting := ShaderWarmupList.new()
	waiting.shader_files = PackedStringArray(["res://art/materials/passive_halo.tres"])
	late._draw_later(waiting)
	EventBus.skill_granted.emit(&"eclipse", &"ACTIVE", 1, 0)
	EventBus.reward_picked.emit(&"eclipse", &"ACTIVE", 1)
	var give_up := Time.get_ticks_msec() + 30000
	while drawn.size() <= wanted.size() and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	_check(wanted.size() > 5 and drawn.slice(0, wanted.size()) == wanted and drawn.back() == waiting.shader_files[0],
			"taken_skill: its %d files go before what was waiting" % wanted.size())
	EventBus.skill_granted.emit(&"eclipse", &"ACTIVE", 2, 0)
	EventBus.skill_granted.emit(&"bounty", &"STAT", 1, -1)
	for i in 10:
		await get_tree().process_frame
	_check(drawn.size() == wanted.size() + 1 and not late._draws_taken, "taken_skill: taken again it draws nothing")
	late.queue_free()


## Cards by tier and enemies by the first wave that sends them.
func test_warmup_order() -> void:
	var script := WaveScript.new()
	script.wave_of_entry = PackedInt32Array([1, 2, 7, 9, 12])
	script.enemy_ids = [&"grunt", &"spider_rider", &"rider", &"sniper", &"spider_rider"] as Array[StringName]
	var wave_of := func(path: String) -> int: return WarmupOrder.first_wave(path, WEB_LIST, script)
	_check(wave_of.call("res://entities/enemy/rider.tscn") == 7 and wave_of.call("res://levels/cave/spider_rider.tscn") == 2,
			"warmup_order: an enemy comes with its first wave, the longest name counts")
	_check(wave_of.call("res://art/shaders/toon.gdshader") == 1, "warmup_order: what names nobody comes first")
	var tier := func(id: StringName) -> int: return WarmupOrder.card_wave(id)
	_check(tier.call(&"whirlwind") < tier.call(&"torrent") and tier.call(&"torrent") < tier.call(&"blade_rain")
			and tier.call(&"blade_rain") < tier.call(&"eclipse"), "warmup_order: cards go C, B, A, S")
	_check(not WarmupOrder.is_late(tier.call(&"torrent")) and WarmupOrder.is_late(tier.call(&"blade_rain")),
			"warmup_order: tiers C and B are ready as a run opens")
	_check(wave_of.call("res://art/shaders/skill_whirlwind.gdshader") == 1 and wave_of.call("res://art/materials/passive_orb_magic.tres") == tier.call(&"elemental_resonance"),
			"warmup_order: a file of several cards goes with the soonest, passives count too")
	var part := ShaderWarmupList.new()
	part.scenes = PackedStringArray(["res://entities/enemy/sniper.tscn", "res://entities/enemy/grunt.tscn"])
	part.shader_files = PackedStringArray(["res://a/sniper_cut.tres", "res://a/rider_cut.tres", "res://a/sky.tres", "res://a/grunt_cut.tres"])
	var late := WarmupOrder.take_late(part, WEB_LIST, script)
	_check(part.shader_files == PackedStringArray(["res://a/sky.tres", "res://a/grunt_cut.tres"]) and part.scenes.size() == 2
			and WarmupOrder.sorted(late, WEB_LIST, script).shader_files == PackedStringArray(["res://a/rider_cut.tres", "res://a/sniper_cut.tres"])
			and WarmupOrder.sorted(part, WEB_LIST, script).scenes[0] == "res://entities/enemy/grunt.tscn",
			"warmup_order: late shaders wait for the fight, scenes never, the soonest first")
	var known := true
	for id: StringName in WEB_LIST.passive_files:
		for start: String in WEB_LIST.passive_files[id]:
			known = known and WarmupOrder.REWARDS.card_tiers.has(id) and Array(ResourceLoader.list_directory("res://art/materials")).any(
					func(file: String) -> bool: return file.begins_with(start))
	_check(known, "warmup_order: every passive listed has a tier and a file")


## Runs one boss intro; whether a warm-up held it.
func _intro_was_held(boss_id: StringName, wave: int) -> bool:
	var held := [false]
	var watch := func() -> void: held[0] = held[0] or TimeManager.has_pause_reason(TimeManager.REASON_WARMUP)
	get_tree().process_frame.connect(watch)
	TimeManager.begin_boss_intro()
	EventBus.boss_intro_started.emit(boss_id, wave)
	await _end_intro()
	get_tree().process_frame.disconnect(watch)
	return held[0]


## A map's own files: the longest beginning decides between its opening and a boss, and two bosses may share a file.
func test_run_warmup() -> void:
	var run := RunWarmup.new()
	run.mode = &"dark_point"
	run.opening = PackedStringArray(["res://a/", "res://a/boss/shared"])
	run.bosses = {&"one": PackedStringArray(["res://a/boss/"]), &"two": PackedStringArray(["res://a/boss/two", "res://b/"])}
	_check(run.opens_with("res://a/x.tres") and not run.opens_with("res://a/boss/x.tres") and run.opens_with("res://a/boss/shared.tres"),
			"run_warmup: the opening leaves out what a boss names, but for what it names itself")
	_check(run.boss_shows("res://a/boss/two.tres", &"one") and run.boss_shows("res://a/boss/two.tres", &"two")
			and not run.boss_shows("res://a/boss/shared.tres", &"one") and not run.boss_shows("res://b/x.tres", &"one"),
			"run_warmup: a boss draws its own files, shared ones too")
	var list := ShaderWarmupList.new()
	list.run_warmups = [run]
	_check(list.defers("res://b/x.tres") and not list.defers("res://c/x.tres") and list.run_warmup_of(&"dark_point") == run
			and list.run_warmup_of(&"campaign") == null, "run_warmup: only its own files are held back")


## Everything the dark point map shows waits for that map, and is drawn before it shows: what a demon's scene names as the
## map opens, what a boss's scene names with that boss.
func test_dark_point_warmup() -> void:
	const GAME := preload("res://levels/dark_point/dark_point_game.gd")
	var run := WEB_LIST.run_warmup_of(GameModeData.DARK_POINT)
	var late: Array[String] = []
	for id: StringName in GAME.DEMONS:
		for path in _drawn_by(GAME.DEMONS[id].resource_path):
			if WEB_LIST.defers(path) and not run.opens_with(path):
				late.append("%s: %s" % [id, path])
	_check(late.is_empty(), "dark_point_warmup: the demons are drawn as the map opens %s" % [late])
	late.clear()
	var early := 0
	for id: StringName in GAME.BOSSES:
		for path in _drawn_by(GAME.BOSSES[id].resource_path):
			if WEB_LIST.defers(path) and not run.opens_with(path) and not run.boss_shows(path, id):
				late.append("%s: %s" % [id, path])
		early += int(not WEB_LIST.defers(GAME.BOSSES[id].resource_path))
	_check(late.is_empty(), "dark_point_warmup: each boss is drawn with all its scene names %s" % [late])
	_check(early == 0, "dark_point_warmup: no boss of the map is drawn at boot")
	_check(run.bosses.size() == GAME.BOSSES.size() and run.bosses.keys().all(func(id: StringName) -> bool: return GAME.BOSSES.has(id)),
			"dark_point_warmup: every boss of the map has its files")


## The materials and shaders a scene needs, through everything it names.
func _drawn_by(path: String) -> Array[String]:
	var found: Array[String] = []
	var seen := {}
	var left := [path]
	while not left.is_empty():
		var at: String = left.pop_back()
		if seen.has(at) or at.ends_with("dark_point_game.gd"):
			continue
		seen[at] = true
		if at.ends_with(".gdshader") or at.begins_with("res://art/materials/"):
			found.append(at)
		for dependency in ResourceLoader.get_dependencies(at):
			left.append(dependency.get_slice("::", dependency.get_slice_count("::") - 1))
	return found


## The files of a boss are drawn one boss ahead of it, each once, and an intro makes up for a boss nothing drew ahead.
func test_bosses_drawn_ahead() -> void:
	var run := RunWarmup.new()
	run.mode = GameModeData.of_run(get_tree()).id
	run.opening = PackedStringArray(["res://art/materials/undead_"])
	run.bosses = {&"first": PackedStringArray(["res://art/materials/necro_star"]), &"second": PackedStringArray(["res://art/materials/necro_star", "res://art/materials/necro_wave"]),
			&"third": PackedStringArray(["res://art/materials/knight_glow"])}
	var list := ShaderWarmupList.new()
	list.shader_folders = PackedStringArray(["res://art/materials"])
	list.run_warmups = [run]
	var late := PoolLateWarmup.new()
	late.list = list
	late.view_parent = self
	late.waves_cleared_override = 0
	add_child(late)
	var drawn: Array = []
	late.part_drawn.connect(func(part: ShaderWarmupList) -> void: drawn.append_array(part.shader_files))
	await late.on_map_opened()
	_check(drawn.has("res://art/materials/undead_bone.tres") and drawn.has("res://art/materials/necro_star.tres")
			and not drawn.has("res://art/materials/necro_wave.tres"), "bosses_ahead: the map opens with its own files and its first boss")
	TimeManager.begin_boss_intro()
	EventBus.boss_intro_started.emit(&"first", 5)
	await _end_intro()
	_check(drawn.has("res://art/materials/necro_wave.tres") and not drawn.has("res://art/materials/knight_glow.tres"),
			"bosses_ahead: an intro draws the next boss")
	_check(await _intro_was_held(&"third", 15), "bosses_ahead: an intro is held while a boss is drawn")
	_check(drawn.has("res://art/materials/knight_glow.tres"), "bosses_ahead: an intro draws its own boss when nothing drew it ahead")
	_check(drawn.count("res://art/materials/necro_star.tres") == 1, "bosses_ahead: a file two bosses share is drawn once")
	var count := drawn.size()
	await late.on_map_opened()
	_check(drawn.size() == count, "bosses_ahead: a second run draws nothing again")
	late.queue_free()
	var whole := PoolLateWarmup.new()
	whole.all_at_once = true
	whole.list = list
	whole.view_parent = self
	whole.waves_cleared_override = 0
	add_child(whole)
	drawn.clear()
	whole.part_drawn.connect(func(part: ShaderWarmupList) -> void: drawn.append_array(part.shader_files))
	await whole.on_map_opened()
	_check(drawn.has("res://art/materials/necro_wave.tres") and drawn.has("res://art/materials/knight_glow.tres")
			and drawn.count("res://art/materials/necro_star.tres") == 1, "bosses_ahead: off the web the map opens with every boss, each file once")
	count = drawn.size()
	_check(not await _intro_was_held(&"third", 15) and drawn.size() == count, "bosses_ahead: and no intro is held for one")
	whole.queue_free()


## Where the run's bosses are known, its map opens with all of them: no intro is held for the next one, and a boss that
## this run does not send is left out.
func test_bosses_of_the_run() -> void:
	var run := RunWarmup.new()
	run.mode = GameModeData.of_run(get_tree()).id
	run.opening = PackedStringArray(["res://art/materials/undead_"])
	run.reads = {&"necromancer": PackedStringArray(["res://audio/sfx/necromancer/", "res://ui/screens/bulwark_intro/demon/demon_lord_title.png"]),
			&"ice_golem": PackedStringArray(["res://audio/sfx/demon_lord/"])}
	run.bosses = {&"necromancer": PackedStringArray(["res://art/materials/necro_star"]), &"bulwark": PackedStringArray(["res://art/materials/necro_wave"]),
			&"ice_golem": PackedStringArray(["res://art/materials/knight_glow"])}
	var list := ShaderWarmupList.new()
	list.shader_folders = PackedStringArray(["res://art/materials"])
	list.run_warmups = [run]
	var waves := WaveManager.new()
	waves.process_mode = Node.PROCESS_MODE_DISABLED
	waves.fixed_bosses = {5: &"necromancer", 10: &"bulwark"}
	add_child(waves)
	waves.add_to_group(&"wave_manager")
	var late := WebLateWarmup.new()
	late.list = list
	late.view_parent = self
	late.waves_cleared_override = 0
	add_child(late)
	var drawn: Array = []
	late.part_drawn.connect(func(part: ShaderWarmupList) -> void: drawn.append_array(part.shader_files))
	await late.on_map_opened()
	_check(drawn.has("res://art/materials/necro_star.tres") and drawn.has("res://art/materials/necro_wave.tres")
			and not drawn.has("res://art/materials/knight_glow.tres"), "bosses_of_the_run: its map opens with them and no other")
	var count := drawn.size()
	_check(not await _intro_was_held(&"necromancer", 5) and drawn.size() == count, "bosses_of_the_run: and no intro is held")
	var read := late._read.map(func(file: Resource) -> String: return file.resource_path)
	_check(read.size() > 10 and read.has("res://ui/screens/bulwark_intro/demon/demon_lord_title.png")
			and not read.any(func(path: String) -> bool: return path.begins_with("res://audio/sfx/demon_lord/")),
			"bosses_of_the_run: what they read as they come is read by then (%d files)" % read.size())
	# Every boss with sounds or a name of its own has them on the map's list.
	var dark := load("res://art/warmup/dark_point_warmup.tres") as RunWarmup
	var there := func(path: String) -> bool:
		return ResourceLoader.exists(path) or not ShaderWarmup._files_in(path, SoundWarmup.EXTENSIONS).is_empty()
	var is_told := func(id: StringName) -> bool: return dark.reads.has(id) and Array(dark.reads[id]).all(there)
	_check(dark.bosses.keys().all(is_told), "bosses_of_the_run: the dark point's list of them is whole")
	late.queue_free()
	waves.queue_free()
	await get_tree().process_frame


## A run whose deferred parts were given up does not count as drawn: the next one tries them again.
func test_late_warmup_retry(list: ShaderWarmupList) -> void:
	var stuck := StuckLateWarmup.new()
	stuck.list = list
	stuck.view_parent = self
	stuck.waves_cleared_override = 0
	stuck.part_timeout = 0.05
	add_child(stuck)
	var views := [0]
	stuck.view_opened.connect(func() -> void: views[0] += 1)
	await stuck.on_map_opened()
	var first: int = views[0]
	await stuck.on_map_opened()
	_check(first > 0 and views[0] == 2 * first, "late_warmup: parts given up are drawn again by the next run")
	stuck.queue_free()


## A part whose warm-up never finishes is given up after part_timeout: the hold is let go and
## the boss intro ends.
func test_late_warmup_stuck_part(list: ShaderWarmupList) -> void:
	var run := RunWarmup.new()
	run.mode = GameModeData.of_run(get_tree()).id
	run.bosses = {&"bulwark": PackedStringArray(["res://art/materials/knight_glow"])}
	list.run_warmups = [run]
	var stuck := StuckLateWarmup.new()
	stuck.list = list
	stuck.view_parent = self
	stuck.waves_cleared_override = 4
	stuck.part_timeout = 0.5
	add_child(stuck)
	var ended := [false]
	var on_end := func() -> void: ended[0] = true
	TimeManager.boss_intro_finished.connect(on_end)
	TimeManager.begin_boss_intro()
	EventBus.boss_intro_started.emit(&"bulwark", 5)
	var deadline := Time.get_ticks_msec() + int((GameConfig.boss_intro_duration + 6.0) * 1000.0)
	while not ended[0] and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	TimeManager.boss_intro_finished.disconnect(on_end)
	_check(ended[0] and not TimeManager.has_pause_reason(TimeManager.REASON_WARMUP)
			and not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO),
			"late_warmup: a part that never finishes lets the intro end")
	_check(get_tree().root.find_children("LateWarmupView", "", true, false).is_empty(),
			"late_warmup: a part given up frees its hidden view")
	if not ended[0]:
		TimeManager.release_pause(TimeManager.REASON_WARMUP)
		TimeManager.cancel_boss_intro()
	stuck.queue_free()


## Lets a running intro finish once the late warm-up has let go of it.
func _end_intro() -> void:
	var deadline := Time.get_ticks_msec() + int((GameConfig.boss_intro_duration + 3.0) * 1000.0)
	while TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	TimeManager.cancel_boss_intro()


## A late warm-up of a run whose bosses come in a set order.
class PoolLateWarmup extends LateWarmup:
	## As off the web.
	var all_at_once := false

	func _boss_after(wave: int) -> StringName:
		return {0: &"first", 5: &"second"}.get(wave, &"")

	func _opens_with_every_boss() -> bool:
		return all_at_once


class WebLateWarmup extends LateWarmup:
	func _opens_with_every_boss() -> bool:
		return false


class AheadLateWarmup extends LateWarmup:
	func _compiles_ahead() -> bool:
		return true


## A late warm-up whose parts never finish drawing.
class StuckLateWarmup extends LateWarmup:
	func _make_warmup(_part: ShaderWarmupList, _covered := true) -> Node:
		return StuckWarmup.new()


class StuckWarmup extends Node:
	signal finished
