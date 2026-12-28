extends "res://tests/cheat_main.gd"
## A playtest run on the inferno map (open inferno_run.tscn and press F6): the real run with the
## level, waves and monsters swapped (inferno_game.gd), on the playtest rules of tests/cheat_main:
## nothing is saved and PageUp opens the cheat panel. The account is that of a player who has just won
## maps 1 and 2 (tests/cheat_profile.gd), not the one in the save.

const InfernoGame := preload("res://levels/inferno/inferno_game.gd")
const InfernoCheat := preload("res://levels/inferno/inferno_cheat.gd")


func _enter_tree() -> void:
	InfernoGame.dress_run(self)
	super()


## The panel lists the campaign's units; the inferno's are added so any can be called in, and the
## inferno gets a page of its own beside it (inferno_cheat.gd).
func _ready() -> void:
	super()
	var panel := get_node(^"CheatPanel")
	for scene: PackedScene in InfernoGame.UNITS.values():
		panel.call(&"add_summon_scene", scene)
	var page := InfernoCheat.new()
	page.name = "InfernoCheat"
	page.panel = panel
	add_child(page)


func _maps_won() -> int:
	return 2


## The inferno's own rules, not the campaign's the menu leaves in RunLoader.
func _run_config() -> RunConfig:
	RunLoader.mode_id = GameModeData.INFERNO
	var config := super()
	# A scene opened with F6 has no config waiting, and the one built for it plays by the endless rules.
	config.mode = GameModeData.load_mode(GameModeData.INFERNO)
	config.start_mult *= config.mode.prestige_mult
	return config
