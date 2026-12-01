extends Node3D
## Stand-in commander for the heal prompt test: the few things HealPrompt reads from it.
## Add it to the "commander" group and give it a child named HealChannel (dummy_heal_channel.gd).

var is_dead := false
var heal_range := 3.0


func get_stat(stat_name: StringName, fallback: float) -> float:
	return heal_range if stat_name == &"heal_range" else fallback
