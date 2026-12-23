extends "res://tests/cheat_main.gd"
## A playtest run on the inferno map (open inferno_run.tscn and press F6): the real run with the
## level swapped, on the playtest rules of tests/cheat_main. The waves and enemies are still the
## campaign's: the inferno has none of its own yet.

const LEVEL := preload("res://levels/inferno/inferno_level.tscn")


func _enter_tree() -> void:
	var holder := get_node(^"LevelHolder")
	var arena_level := holder.get_node(^"Level")
	holder.remove_child(arena_level)
	arena_level.free()
	var level := LEVEL.instantiate()
	holder.add_child(level)
	# The run scene points the spawner at the arena's marker.
	get_node(^"Gameplay/CommanderSpawner").set(&"deploy_point", level.get_node(^"Markers/DeployPoint"))
	super()
