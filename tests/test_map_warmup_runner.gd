extends Node3D
## Checks ShaderWarmupList.map_files: a map's own shaders stay out of the boot and are drawn when a run
## opens on that map, once a launch each. A shader added under res://levels/ has to be named by the maps
## that draw it, or listed in SHARED here, so a new map never makes the boot longer unnoticed.

const WEB_LIST := preload("res://art/warmup/web_shader_warmup.tres")
## Under res://levels/, yet drawn whatever the map: the spawn circles, the comics of the menu, the play map in
## its room and the bosses' armour breaks and entrances.
const SHARED: Array[String] = [
	"res://levels/arena/spawn_circle/", "res://levels/comic_filter.gdshader", "res://levels/cave/enemies/fx/break_",
	"res://levels/menu_room/",
]

var passes := 0
var fails := 0


func _ready() -> void:
	print("\n=== MAP WARMUP ===")
	_test_lists()
	_test_every_level_shader()
	_test_menu_materials()
	_test_menu_room_kinds()
	_test_inferno_models()
	_test_map_of()
	_test_light_of_every_map()
	await _test_warm_map()
	print("\nSUMMARY: %d PASSED / %d FAILED" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _check(ok: bool, text: String) -> void:
	passes += int(ok)
	fails += int(not ok)
	print("  [%s] %s" % ["PASS" if ok else "FAIL", text])


func _files_of(list: ShaderWarmupList) -> Array:
	return Array(list._listed_files()[1]).filter(func(path: String) -> bool:
		return not list.skips(path) and not list.defers(path))


func _test_lists() -> void:
	var single := {}
	for map in WEB_LIST.map_files:
		var drawn := WEB_LIST.map_list(map)
		var files := Array(drawn.shader_files)
		var named := files + Array(drawn.code_built_scripts)
		for start in WEB_LIST.map_files[map]:
			_check(named.any(func(path: String) -> bool: return path.begins_with(start)), "%s: %s names a file" % [map, start])
		for path: String in files:
			single[path] = true
	for list: ShaderWarmupList in [WEB_LIST.shared_list(), WEB_LIST.boot_list(), WEB_LIST.menu_list(), WEB_LIST.card_list()]:
		var leaked := _files_of(list).filter(func(path: String) -> bool: return single.has(path))
		_check(leaked.is_empty(), "no file of a single map is drawn before one is picked %s" % [leaked])


func _test_every_level_shader() -> void:
	var loose := ShaderWarmup._files_in("res://levels", ["gdshader"]).filter(func(path: String) -> bool:
		return not WEB_LIST.skips(path) and not ShaderWarmupList._matches(path, WEB_LIST._single_paths()) \
				and not ShaderWarmupList._matches(path, PackedStringArray(SHARED)))
	_check(loose.is_empty(), "every shader of a level belongs to a map, or is shared %s" % [loose])


## A shader left to the menu is still compiled in the boot when a material of it stays in the boot list.
func _test_menu_materials() -> void:
	var menu := {}
	for path: String in WEB_LIST.menu_list().shader_files:
		if path.ends_with(".gdshader"):
			menu[path] = true
	var leaked: Array[String] = []
	for path: String in _files_of(WEB_LIST.boot_list()):
		var material := load(path) as ShaderMaterial
		if material != null and material.shader != null and menu.has(material.shader.resource_path):
			leaked.append(path)
	_check(leaked.is_empty(), "no material of a shader left to the menu stays in the boot %s" % [leaked])


## The menu room's plain lit materials share one shader: each more would hold the web boot for seconds.
func _test_menu_room_kinds() -> void:
	var room := (load(ScreenManager.MENU_ROOM_SCENE) as PackedScene).instantiate()
	add_child(room)
	var kinds := {}
	for node in room.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var material := mi.get_active_material(i) as StandardMaterial3D
			if material != null and material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL:
				kinds[[material.emission_enabled, material.cull_mode, material.uv1_triplanar, material.transparency]] = true
	_check(kinds.size() == 2, "the menu room draws two kinds of plain lit material, its boards and the rest: %s" % [kinds.keys()])
	room.queue_free()


## The Inferno's units load their models as they are made, so no scene shows the warm-up what they are drawn with.
func _test_inferno_models() -> void:
	const Model := preload("res://levels/inferno/enemies/inferno_model.gd")
	const Entrance := preload("res://entities/enemy/cutscene/boss_entrance.gd")
	var found := ShaderWarmup.collect(WEB_LIST.map_list(&"inferno"))
	var kinds := {}
	for entry: Array in found["meshes"]:
		for material: Material in entry[1]:
			if material != null:
				kinds[Entrance._shader_kind(material)] = true
	var skinned: int = found["sprites"].size()
	for node: Node in found["sprites"] + found["particles"]:
		node.free()
	var models := 0
	var cold: Array[String] = []
	for folder in ["res://levels/inferno/enemies/units", "res://levels/inferno/bosses/units"]:
		for path: String in ShaderWarmup._files_in(folder, ["tscn"]):
			var unit := (load(path) as PackedScene).instantiate()
			for look in unit.find_children("*", "Node3D", true, false):
				if not look is Model:
					continue
				models += 1
				look.owner = null
				look.get_parent().remove_child(look)
				add_child(look)
				for mesh: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
					for material: Material in ShaderWarmup._materials_of(mesh, mesh.mesh):
						if material != null and not kinds.has(Entrance._shader_kind(material)) and not path.get_file() in cold:
							cold.append(path.get_file())
				look.free()
			unit.free()
	_check(models >= 20 and cold.is_empty(), "the inferno draws every kind of material of its %d models %s" % [models, cold])
	_check(skinned > 0 and skinned < models, "on their skeletons, %d of them" % skinned)


func _test_map_of() -> void:
	var known := true
	for path: String in [RunLoader.RUN_SCENE, RunLoader.TUTORIAL_SCENE, RunLoader.TRAINING_SCENE, RunLoader.CAVE_SCENE,
			RunLoader.INFERNO_SCENE, RunLoader.DARK_POINT_SCENE]:
		known = known and WEB_LIST.map_files.has(RunLoader.map_of(path))
	_check(known and RunLoader.map_of(RunLoader.CAVE_SCENE) == &"cave" and RunLoader.map_of(RunLoader.INFERNO_SCENE) == &"inferno" and RunLoader.map_of(RunLoader.DARK_POINT_SCENE) == &"dark_point" and RunLoader.map_of(RunLoader.TRAINING_SCENE) == &"arena",
			"every run scene has its map")


## What every map draws, the swords and skills among it, is got ready once, in the light of the boot. Whether there is a sky
## to reflect, and fog and its kind, are part of the shader version: a map without them, or with others, compiled all of that
## again in its first fight. The arena of the first map gets its fog from its weather.
func _test_light_of_every_map() -> void:
	var boot := load("res://levels/arena_blockout/arena_environment.tres") as Environment
	for path: String in ["res://levels/cave/cave_level.tscn", "res://levels/inferno/inferno_level.tscn", "res://levels/dark_point/dark_point_level.tscn"]:
		var state := (load(path) as PackedScene).get_state()
		var found: Array[Environment] = []
		for node in state.get_node_count():
			for i in state.get_node_property_count(node):
				if state.get_node_property_value(node, i) is Environment:
					found.append(state.get_node_property_value(node, i))
		_check(found.size() == 1 and _reflects_sky(found[0]) == _reflects_sky(boot), "%s has a sky, as where the shaders are got ready" % path.get_file())
		_check(found.size() == 1 and found[0].fog_enabled == boot.fog_enabled and found[0].fog_mode == boot.fog_mode,
				"%s has the fog of that place" % path.get_file())


func _reflects_sky(environment: Environment) -> bool:
	return environment.sky != null and (environment.background_mode == Environment.BG_SKY
			or environment.ambient_light_source == Environment.AMBIENT_SOURCE_SKY or environment.reflected_light_source == Environment.REFLECTION_SOURCE_SKY)


func _test_warm_map() -> void:
	var scene := Node3D.new()
	var camera := Camera3D.new()
	scene.add_child(camera)
	get_tree().root.add_child.call_deferred(scene)
	await scene.ready
	camera.make_current()
	var was_scene := get_tree().current_scene
	var was_on: bool = ScreenManager.warm_shaders_on_first_run
	var was_warmed: Dictionary = ScreenManager._warmed_maps
	get_tree().current_scene = scene
	ScreenManager.warm_shaders_on_first_run = true
	ScreenManager._warmed_maps = {}
	var drawn: Array[ShaderWarmup] = []
	var roots: Array = []
	var lists: Array[ShaderWarmupList] = []
	scene.child_entered_tree.connect(func(node: Node) -> void:
		if node is ShaderWarmup:
			drawn.append(node)
			roots.append((node as ShaderWarmup).live_root)
			lists.append((node as ShaderWarmup).list))
	await ScreenManager._warm_map("res://ui/screens/main_menu.tscn", false)
	_check(drawn.is_empty(), "a screen that is no run draws no map")
	await ScreenManager._warm_map(RunLoader.RUN_SCENE, true)
	_check(lists.size() == 1 and lists[0].shader_files == WEB_LIST.map_list(&"arena").shader_files and roots[0] == null,
			"the first run draws its own map only")
	await ScreenManager._warm_map(RunLoader.CAVE_SCENE, false)
	_check(lists.size() == 2 and lists[1].shader_files == WEB_LIST.map_list(&"cave").shader_files and roots[1] == scene,
			"the other map is drawn when it is opened, with what waits in its run")
	await ScreenManager._warm_map(RunLoader.CAVE_SCENE, false)
	await ScreenManager._warm_map(RunLoader.TRAINING_SCENE, false)
	_check(lists.size() == 2, "a map drawn before is not drawn again")
	get_tree().current_scene = was_scene
	ScreenManager.warm_shaders_on_first_run = was_on
	ScreenManager._warmed_maps = was_warmed
	scene.queue_free()
