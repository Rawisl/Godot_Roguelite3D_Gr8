extends "res://tests/cheat_main.gd"
## A playtest run on the underground map (open cave_run.tscn and press F6): the real run with the
## level swapped, on the playtest rules of tests/cheat_main: nothing is saved and PageUp opens the
## cheat panel.

const CaveGame := preload("res://levels/cave/cave_game.gd")


func _enter_tree() -> void:
	CaveGame.dress_run(self)
	super()


## The cave's own rules and waves, not the campaign's the menu leaves in RunLoader.
func _run_config() -> RunConfig:
	RunLoader.mode_id = GameModeData.CAVE
	return super()
