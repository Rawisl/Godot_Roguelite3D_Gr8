extends "res://tests/cheat_main.gd"
## Run scene for quick playtests of the dark point map: the cheat panel (PageUp) as in cheat_main.tscn, on that map with
## its own waves and rules. The summon list holds its demons, then its bosses. Open it with F6. Nothing is written to
## the save, as in cheat_main.tscn.

const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")


func _enter_tree() -> void:
	var units: Array[PackedScene] = []
	units.append_array(DarkPointGame.DEMONS.values())
	units.append_array(DarkPointGame.BOSSES.values())
	# Before the panel is ready and builds its list.
	get_node(^"CheatPanel").set(&"only_scenes", units)
	DarkPointGame.lay_level(self)
	super()


func _run_config() -> RunConfig:
	return DarkPointGame.new_config()


func _ready() -> void:
	super()
	DarkPointGame.dress_hud(self)
