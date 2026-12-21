extends "res://tests/cheat_main.gd"
## A playtest run on the underground map (open cave_run.tscn and press F6): the real run with the
## level swapped, on the playtest rules of tests/cheat_main: nothing is saved and PageUp opens the
## cheat panel.

const CAVE_LEVEL := preload("res://levels/cave/cave_level.tscn")


func _enter_tree() -> void:
	var holder := get_node(^"LevelHolder")
	var arena_level := holder.get_node(^"Level")
	holder.remove_child(arena_level)
	arena_level.free()
	var level := CAVE_LEVEL.instantiate()
	holder.add_child(level)
	# The run scene points the spawner at the arena's marker.
	get_node(^"Gameplay/CommanderSpawner").set(&"deploy_point", level.get_node(^"Markers/DeployPoint"))
	preload("res://levels/cave/cave_game.gd").dress_waves(get_node(^"Gameplay/WaveManager") as WaveManager)
	super()


## The cave's own rules and waves, not the campaign's the menu leaves in RunLoader.
func _run_config() -> RunConfig:
	RunLoader.mode_id = GameModeData.CAVE
	return super()
