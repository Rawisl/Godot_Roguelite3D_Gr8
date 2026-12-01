extends Node
## Stand-in for HealChannel in the heal prompt test: remembers what the prompt told it.

var pointer_held := false
var source: Node3D = null


func set_pointer_held(held: bool) -> void:
	pointer_held = held


func get_source() -> Node3D:
	return source
