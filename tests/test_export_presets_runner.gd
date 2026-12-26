extends Node

## Automated test runner for export_presets.cfg: no preset may leave out a model that
## levels/arena_blockout/ground_scatter.gd or the cave (levels/cave/cave_kit.gd) loads by a path it
## builds at run time, nor one whose file name any shipped script holds (the cave monsters are put
## together that way). Godot's export does not see such a path as a dependency, so a too wide
## exclude_filter only shows up in the built game, where a missing model freezes the web build.
## It also looks for what the export's conversion of scenes loses, depending on the order it meets them.
## Headless it runs the checks and quits.

const PRESETS := "res://export_presets.cfg"
const GROUND_SCATTER := preload("res://levels/arena_blockout/ground_scatter.gd")
const CAVE_KIT := preload("res://levels/cave/cave_kit.gd")
## The cave picks its stones by number, so it can ask for any one of these.
const CAVE_STONES := {"big": 10, "mid": 10, "lit": 20}
const SCRIPT_FOLDERS: Array[String] = ["art", "autoload", "common", "entities", "levels", "systems", "ui"]
const MODEL_FOLDER := "res://contents/assets"

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	var paths := _scatter_paths()
	_check(not paths.is_empty(), "the ground scatter lists models to load")
	paths.append_array(_cave_stone_paths())
	for path in paths:
		_check(ResourceLoader.exists(path), "%s is in the project" % path)
	var models := _models_by_name(MODEL_FOLDER)

	var presets := ConfigFile.new()
	_check(presets.load(PRESETS) == OK, "export_presets.cfg loads")
	for section in presets.get_sections():
		if not presets.has_section_key(section, "exclude_filter"):
			continue
		var patterns := String(presets.get_value(section, "exclude_filter")).split(",", false)
		var missing := PackedStringArray()
		for path in paths + _named_models(models, patterns):
			if _is_excluded(path, patterns):
				missing.append(path.get_file())
		_check(missing.is_empty(), "preset \"%s\" ships every model loaded at run time %s"
				% [presets.get_value(section, "name"), ", ".join(missing)])

	_check_values_kept()
	print("=== Export presets: %d PASSED, %d FAILED ===" % [passes, fails])
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1 if fails > 0 else 0)


func _scatter_paths() -> PackedStringArray:
	var scatter: Node3D = GROUND_SCATTER.new()
	var paths := PackedStringArray()
	for kind: Dictionary in scatter.kinds:
		for mesh_name: String in kind.get("meshes", []):
			paths.append(String(kind.dir) + mesh_name + ".fbx")
	scatter.free()
	return paths


func _cave_stone_paths() -> PackedStringArray:
	var paths := PackedStringArray()
	for kind: String in CAVE_STONES:
		for number in range(1, int(CAVE_STONES[kind]) + 1):
			paths.append("%sStone_%s_%03d.fbx" % [CAVE_KIT.STONE_DIR, kind, number])
	return paths


## The export drops a packed array a scene sets when the script gives it a default written as [..], and empties
## the node links of a scene that inherits BeginnerPointer's way: another scene with its script swapped.
func _check_values_kept() -> void:
	var declared := RegEx.create_from_string("(?m)^@export.*var (\\w+): Packed\\w+Array = \\[")
	var names := PackedStringArray()
	var scenes := PackedStringArray()
	for folder in SCRIPT_FOLDERS:
		scenes.append_array(_files_under("res://" + folder, [".tscn"]))
		for script in _files_under("res://" + folder, [".gd"]):
			var code := FileAccess.get_file_as_string(script)
			if not code.begins_with("@tool"):
				for hit in declared.search_all(code):
					names.append(hit.get_string(1))
	_check(not names.is_empty(), "scripts with packed arrays are found")
	var lost := PackedStringArray()
	var given := RegEx.create_from_string("(?m)^(\\w+) = Packed\\w+Array\\(")
	for scene in scenes:
		for hit in given.search_all(FileAccess.get_file_as_string(scene)):
			if hit.get_string(1) in names:
				lost.append("%s %s" % [scene, hit.get_string(1)])
	_check(lost.is_empty(), "no scene sets a packed array the export drops (use Array[..]) %s" % ", ".join(lost))
	var undeclared := PackedStringArray()
	for scene in scenes:
		undeclared.append_array(_undeclared_changes(scene))
	_check(undeclared.is_empty(), "every scene that changes the inside of a nested one says so with [editable] %s" % ", ".join(undeclared))
	var pointer := load("res://ui/hud/parts/beginner_pointer.tscn") as PackedScene
	_check(pointer.get_state().get_base_scene_state() == null, "BeginnerPointer's scene inherits no other scene")


## Nested scenes, a model file among them, whose nodes the scene at path changes without an [editable] line for them.
## The game reads such changes, but the export drops them: the thunder dragon came out plain white.
func _undeclared_changes(path: String) -> PackedStringArray:
	var text := FileAccess.get_file_as_string(path)
	var found := PackedStringArray()
	var nested := PackedStringArray()
	var node := RegEx.create_from_string("(?m)^\\[node name=\"([^\"]+)\"([^\\n]*)")
	var parent := RegEx.create_from_string(" parent=\"([^\"]*)\"")
	for hit in node.search_all(text):
		var rest := hit.get_string(2)
		var under := parent.search(rest)
		if under == null:
			continue
		var above := under.get_string(1)
		var made := " type=" in rest or " instance=" in rest
		for inner in nested:
			if not made and (above + "/").begins_with(inner + "/") and not "[editable path=\"%s\"]" % inner in text \
					and not "%s: %s" % [path, inner] in found:
				found.append("%s: %s" % [path, inner])
		if " instance=" in rest:
			nested.append(hit.get_string(1) if above == "." else above + "/" + hit.get_string(1))
	return found


## Every model file under folder: file name -> the paths that have it.
func _models_by_name(folder: String) -> Dictionary[String, PackedStringArray]:
	var found: Dictionary[String, PackedStringArray] = {}
	for path in _files_under(folder, [".glb", ".gltf", ".fbx"]):
		var held: PackedStringArray = found.get(path.get_file(), PackedStringArray())
		held.append(path)
		found[path.get_file()] = held
	return found


## The models whose file name stands in a string of a script that the preset ships.
func _named_models(models: Dictionary[String, PackedStringArray], patterns: PackedStringArray) -> PackedStringArray:
	var literal := RegEx.create_from_string("\"(?:[^\"\\n]*/)?([^\"/\\n%]+\\.(?:glb|gltf|fbx))\"")
	var named := PackedStringArray()
	for folder in SCRIPT_FOLDERS:
		for script in _files_under("res://" + folder, [".gd"]):
			if _is_excluded(script, patterns):
				continue
			for hit in literal.search_all(FileAccess.get_file_as_string(script)):
				for path: String in models.get(hit.get_string(1), PackedStringArray()):
					if path not in named:
						named.append(path)
	return named


func _files_under(folder: String, endings: Array[String]) -> PackedStringArray:
	var files := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if endings.any(func(ending: String) -> bool: return file.ends_with(ending)):
			files.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		files.append_array(_files_under(folder.path_join(inner), endings))
	return files


func _is_excluded(path: String, patterns: PackedStringArray) -> bool:
	for pattern in patterns:
		var filter := pattern.strip_edges()
		if path.matchn(filter) or path.trim_prefix("res://").matchn(filter):
			return true
	return false


func _check(condition: bool, test_name: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)
