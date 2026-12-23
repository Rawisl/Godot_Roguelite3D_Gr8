extends Node

## Automated test runner for export_presets.cfg: no preset may leave out a model that
## levels/arena_blockout/ground_scatter.gd or the cave (levels/cave/cave_kit.gd) loads by a path it
## builds at run time. Godot's export does not see such a path as a dependency, so a too wide
## exclude_filter only shows up in the built game.
## Headless it runs the checks and quits.

const PRESETS := "res://export_presets.cfg"
const GROUND_SCATTER := preload("res://levels/arena_blockout/ground_scatter.gd")
const CAVE_KIT := preload("res://levels/cave/cave_kit.gd")
## The cave picks its stones by number, so it can ask for any one of these.
const CAVE_STONES := {"big": 10, "mid": 10, "lit": 20}

var passes: int = 0
var fails: int = 0


func _ready() -> void:
	var paths := _scatter_paths()
	_check(not paths.is_empty(), "the ground scatter lists models to load")
	paths.append_array(_cave_stone_paths())
	for path in paths:
		_check(ResourceLoader.exists(path), "%s is in the project" % path)

	var presets := ConfigFile.new()
	_check(presets.load(PRESETS) == OK, "export_presets.cfg loads")
	for section in presets.get_sections():
		if not presets.has_section_key(section, "exclude_filter"):
			continue
		var patterns := String(presets.get_value(section, "exclude_filter")).split(",", false)
		var missing := PackedStringArray()
		for path in paths:
			if _is_excluded(path, patterns):
				missing.append(path.get_file())
		_check(missing.is_empty(), "preset \"%s\" ships every model loaded at run time %s"
				% [presets.get_value(section, "name"), ", ".join(missing)])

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
