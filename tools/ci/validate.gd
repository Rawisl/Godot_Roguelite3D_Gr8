extends Node
## CI validator: loads every script, scene and resource under res:// and exits 1 if any fails.
## Run: godot --headless --path . res://tools/ci/validate.tscn
## Runs as a scene so the autoloads (EventBus, GameState, ...) exist while scripts compile.
## Replaces `--check-only` without `--script`, which only boots the main scene for one frame.

const ROOTS: Array[String] = ["res://"]
const SKIP_DIRS: Array[String] = ["res://.godot", "res://addons", "res://tests", "res://tools", "res://docs", "res://backend"]
const EXTENSIONS: Array[String] = ["gd", "tscn", "tres", "gdshader"]


func _ready() -> void:
	var failures: Array[String] = []
	var checked := 0
	for root in ROOTS:
		for path in _collect(root):
			checked += 1
			if not _loads(path):
				failures.append(path)
	print("[validate] checked %d files, %d failed" % [checked, failures.size()])
	for path in failures:
		printerr("[validate] FAILED to load: %s" % path)
	get_tree().quit(1 if not failures.is_empty() else 0)


func _loads(path: String) -> bool:
	var res := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	return res != null


func _collect(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var full := dir_path.path_join(name)
		if dir.current_is_dir():
			if not name.begins_with(".") and not SKIP_DIRS.has(full):
				found.append_array(_collect(full))
		elif EXTENSIONS.has(name.get_extension()):
			found.append(full)
		name = dir.get_next()
	dir.list_dir_end()
	return found
