extends "res://tests/cheat_main.gd"
## A playtest run on the underground map (open cave_run.tscn and press F6): the real run with the
## level swapped, on the playtest rules of tests/cheat_main: nothing is saved and PageUp opens the
## cheat panel. The account is that of a player who has just won map 1 (tests/cheat_profile.gd).

const CaveGame := preload("res://levels/cave/cave_game.gd")


func _enter_tree() -> void:
	CaveGame.dress_run(self)
	super()


## The panel lists the campaign's units; the cave's bosses are added so any of them can be called in
## on any wave. Waves 5 and 10 send theirs without armour, so their armour breaks are seen this way.
func _ready() -> void:
	super()
	var panel := get_node(^"CheatPanel")
	for scene: PackedScene in CaveGame.BOSSES.values():
		panel.call(&"add_summon_scene", scene)


func _maps_won() -> int:
	return 1


## The cave's own rules and waves, not the campaign's the menu leaves in RunLoader.
func _run_config() -> RunConfig:
	RunLoader.mode_id = GameModeData.CAVE
	var config := super()
	# A scene opened with F6 has no config waiting, and the one built for it plays by the endless rules.
	config.mode = GameModeData.load_mode(GameModeData.CAVE)
	config.start_mult *= config.mode.prestige_mult
	return config
