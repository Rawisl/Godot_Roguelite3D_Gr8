@tool
class_name ShaderWarmupList
extends Resource
## What ShaderWarmup draws once behind the first run's white screen, so the browser compiles
## those shaders before the run needs them. Folders are searched with their subfolders.
## A tool script so the editor and the export keep the lists: as a plain script its instance is a
## placeholder there and the lists were saved and exported empty.

## Scenes whose meshes and materials are drawn, as they are set up in the scene.
@export var scenes: PackedStringArray = []
@export var scene_folders: PackedStringArray = []
## Spatial shaders and material files drawn on a plain quad. This covers effects that build their
## materials in code, which no scene holds.
@export var shader_folders: PackedStringArray = []
@export var shader_files: PackedStringArray = []
## UI scenes built and drawn once under the fade, so their nodes, fonts and art are ready before
## the run first opens them. A root with warm_up() has it called after it enters the tree.
@export var ui_scenes: PackedStringArray = []
## Folders RunPreload loads in full from boot on, besides the ones above.
@export var preload_folders: PackedStringArray = []
## Beginnings of paths left out of every folder above: what only a new player sees once warms itself up.
@export var skipped_paths: PackedStringArray = []
## Scripts of nodes that build their meshes and materials in _ready() with nothing else: the
## warm-up makes one out of the tree, runs _ready() and draws what it built.
@export var code_built_scripts: PackedStringArray = []
## Beginnings of paths held back from the boot and first-run warm-up: what only shows from wave 6
## on. LateWarmup draws them later in the run, out of sight. Preloading still loads them.
@export var deferred_paths: PackedStringArray = []
## For each deferred path, the boss wave whose intro draws it while the splash holds still, before
## the wave that first sends it. A path with no entry here goes with the first boss intro.
@export var intro_waves: PackedInt32Array = []
## Maps with files of their own, held back too. See RunWarmup.
@export var run_warmups: Array[RunWarmup] = []

## Paths the Web boot leaves to the main menu: files that compile quickly (a tenth of a second or
## less each on WebGL), so ScreenManager draws them one at a time while the menu is up with little
## to see. Whatever is left when a run starts is drawn under its opening fade.
@export var menu_paths: PackedStringArray = []
## Beginnings of paths the Web boot leaves to the opening fade of the first run: slow ones the run
## needs only after its first waves (the boss, weapons, hazard rooms), so the boot and the first
## run's loading card each take part of the slow work. Wins over menu_paths.
@export var card_paths: PackedStringArray = []

## Beginnings of the file names under SKILL_FOLDERS that only one active skill, or a few, draws, by
## skill id. They stay out of the boot: a run compiles those of the skills in its pool
## (ScreenManager._warm_skills). A skill file no skill names here is shared and stays in the boot.
@export var skill_files: Dictionary[StringName, PackedStringArray] = {}

## Beginnings of the paths only some maps draw, by map (RunLoader.map_of). They stay out of the boot: a
## run compiles those of its map as it opens (ScreenManager._warm_map), so a new map never makes the
## boot longer. A file several maps draw is named by each of them. A shader under res://levels/ that no
## map names is shared, and tests/test_map_warmup_runner lists those. A map whose files a RunWarmup holds
## (the dark point) has an empty entry.
@export var map_files: Dictionary[StringName, PackedStringArray] = {}

const SKILL_FOLDERS: Array[String] = ["res://art/materials/", "res://art/shaders/"]

## Boss wave whose intro draws paths with no intro_waves entry.
const FIRST_INTRO_WAVE := 5


func skips(path: String) -> bool:
	for start in skipped_paths:
		if path.begins_with(start):
			return true
	return false


func defers(path: String) -> bool:
	return _matches(path, deferred_paths) or run_warmups.any(func(run: RunWarmup) -> bool: return run.holds(path))


## The warm-up of the map of a mode, null when it has none of its own.
func run_warmup_of(mode: StringName) -> RunWarmup:
	for run in run_warmups:
		if run.mode == mode:
			return run
	return null


## The files a RunWarmup holds back, as a list of their own with no folders.
func files_of(run: RunWarmup) -> ShaderWarmupList:
	var part := ShaderWarmupList.new()
	var files := _listed_files()
	part.scenes = PackedStringArray(files[0])
	part.shader_files = PackedStringArray(files[1])
	return part.picked(func(path: String) -> bool: return not skips(path) and run.holds(path))


## The scenes and shader files `wanted` takes of the ones listed by name.
func picked(wanted: Callable) -> ShaderWarmupList:
	var part := ShaderWarmupList.new()
	part.scenes = PackedStringArray(Array(scenes).filter(wanted))
	part.shader_files = PackedStringArray(Array(shader_files).filter(wanted))
	return part


## This list as small ones of up to that many shader files each, its scenes left out.
func shader_parts(shaders_per_part := 3) -> Array[ShaderWarmupList]:
	var parts: Array[ShaderWarmupList] = []
	for i in range(0, shader_files.size(), shaders_per_part):
		parts.append(_shader_part(shader_files.slice(i, i + shaders_per_part)))
	return parts


## Boss wave whose intro draws the deferred path at index i.
func intro_wave_of(i: int) -> int:
	return intro_waves[i] if i < intro_waves.size() else FIRST_INTRO_WAVE


## Every boss wave whose intro draws something, lowest first.
func intro_wave_list() -> Array[int]:
	var waves: Array[int] = []
	for i in deferred_paths.size():
		var wave := intro_wave_of(i)
		if not wave in waves:
			waves.append(wave)
	waves.sort()
	return waves


## The deferred files as small lists of their own, in deferred_paths order, each one scene or up to
## shaders_per_part shader files: those the intro of boss wave intro_wave draws, or all with -1.
func deferred_parts(intro_wave := -1, shaders_per_part := 3) -> Array[ShaderWarmupList]:
	var parts: Array[ShaderWarmupList] = []
	var files := _listed_files()
	for i in deferred_paths.size():
		if intro_wave >= 0 and intro_wave_of(i) != intro_wave:
			continue
		var start := deferred_paths[i]
		for path in code_built_scripts:
			if path.begins_with(start) and not skips(path):
				var built := ShaderWarmupList.new()
				built.code_built_scripts = PackedStringArray([path])
				parts.append(built)
		for path: String in files[0]:
			if path.begins_with(start) and not skips(path):
				var part := ShaderWarmupList.new()
				part.scenes = PackedStringArray([path])
				parts.append(part)
		var batch := PackedStringArray()
		for path: String in files[1]:
			if path.begins_with(start) and not skips(path):
				batch.append(path)
				if batch.size() >= shaders_per_part:
					parts.append(_shader_part(batch))
					batch = PackedStringArray()
		if not batch.is_empty():
			parts.append(_shader_part(batch))
	return parts


## The list with only what every run draws: without the files of single skills and maps; itself when it
## names none.
func shared_list() -> ShaderWarmupList:
	if skill_files.is_empty() and map_files.is_empty():
		return self
	var copy := duplicate() as ShaderWarmupList
	var held := deferred_paths.duplicate()
	held.append_array(_single_paths())
	copy.deferred_paths = held
	copy.skill_files = {}
	copy.map_files = {}
	return copy


## The files of these skills as a list of their own.
func skill_list(skill_ids: Array) -> ShaderWarmupList:
	return _list_under(_skill_paths(skill_ids), PackedStringArray())


## The files of a map as a list of their own; empty for a map that names none.
func map_list(map: StringName) -> ShaderWarmupList:
	return _list_under(map_files.get(map, PackedStringArray()), PackedStringArray())


## Beginnings of every path that belongs to single skills or maps.
func _single_paths() -> PackedStringArray:
	var starts := _skill_paths(skill_files.keys())
	for map in map_files:
		starts.append_array(map_files[map])
	return starts


## Beginnings of the paths of these skills' files. An id with no files of its own adds none.
func _skill_paths(skill_ids: Array) -> PackedStringArray:
	var starts := PackedStringArray()
	for id: StringName in skill_ids:
		for start in skill_files.get(id, PackedStringArray()):
			for folder in SKILL_FOLDERS:
				if not folder + start in starts:
					starts.append(folder + start)
	return starts


## A copy for the Web boot: the menu paths, the card paths and the files of single skills and
## maps are held back with the deferred ones.
func boot_list() -> ShaderWarmupList:
	var copy := duplicate() as ShaderWarmupList
	var held := deferred_paths.duplicate()
	held.append_array(menu_paths)
	held.append_array(card_paths)
	held.append_array(_single_paths())
	copy.deferred_paths = held
	return copy


## The files under menu_paths as a list of their own, leaving out skipped, deferred and card ones
## and those of single skills and maps.
func menu_list() -> ShaderWarmupList:
	return _list_under(menu_paths, card_paths + _single_paths())


## The files under card_paths as a list of their own, leaving out skipped and deferred ones.
func card_list() -> ShaderWarmupList:
	return _list_under(card_paths, PackedStringArray())


func _list_under(starts: PackedStringArray, left_out: PackedStringArray) -> ShaderWarmupList:
	var part := ShaderWarmupList.new()
	var files := _listed_files()
	for i in 2:
		for path: String in files[i]:
			if _matches(path, starts) and not _matches(path, left_out) and not skips(path) and not defers(path):
				if i == 0:
					part.scenes.append(path)
				else:
					part.shader_files.append(path)
	for path in code_built_scripts:
		if _matches(path, starts) and not _matches(path, left_out) and not skips(path) and not defers(path):
			part.code_built_scripts.append(path)
	return part


## [scene paths, shader paths] the list names, its folders read.
func _listed_files() -> Array:
	var scene_paths := Array(scenes)
	for folder in scene_folders:
		scene_paths.append_array(ShaderWarmup._files_in(folder, ["tscn", "scn"]))
	var shader_paths := Array(shader_files)
	for folder in shader_folders:
		shader_paths.append_array(ShaderWarmup._files_in(folder, ["gdshader", "tres", "material"]))
	return [scene_paths, shader_paths]


static func _shader_part(paths: PackedStringArray) -> ShaderWarmupList:
	var part := ShaderWarmupList.new()
	part.shader_files = paths
	return part


static func _matches(path: String, starts: PackedStringArray) -> bool:
	for start in starts:
		if path.begins_with(start):
			return true
	return false
