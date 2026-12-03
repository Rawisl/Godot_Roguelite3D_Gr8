extends Node
## The arena level that main.tscn plays must carry every effect manager the corridor level had,
## otherwise the signals they listen to (a Bulwark slam, a Captain or Suicide Squad explosion)
## fire with nothing drawing them.

const ARENA := "res://levels/arena/arena_level.tscn"
const CORRIDOR := "res://levels/corridor/level.tscn"

var passes := 0
var fails := 0


func _ready() -> void:
	var arena := _manager_names(ARENA)
	for name in _manager_names(CORRIDOR):
		_check(arena.has(name), "arena_has_%s: the arena level has the corridor's %s" % [name, name])
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


## Names of the level's top-level nodes that end in FxManager.
func _manager_names(path: String) -> Array[String]:
	var names: Array[String] = []
	var state := (load(path) as PackedScene).get_state()
	for i in state.get_node_count():
		var node_path := String(state.get_node_path(i))
		if node_path.count("/") == 1 and node_path.ends_with("FxManager"):
			names.append(node_path.get_file())
	return names
