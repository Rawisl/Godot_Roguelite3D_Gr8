extends "res://tools/cave/portraits.gd"
## Renders the cave bosses whole and large for their intro splash
## (ui/screens/bulwark_intro/cave/<id>.png), with the studio of the card portraits. Run it with a
## window, not headless:
##   godot --path . tools/cave/boss_splash.tscn

const SPLASH_DIR := "res://ui/screens/bulwark_intro/cave/"
const BOSSES := [&"ice_golem", &"cave_jailer", &"cave_shield", &"cave_priest", &"cave_crystal", &"cave_abyss"]


func _ready() -> void:
	size = Vector2i(1254, 1254)
	_build_studio()
	for id: StringName in BOSSES:
		await _render_unit(id, "res://levels/cave/enemies/units/%s.tscn" % CAVE[id], SPLASH_DIR + String(id) + ".png", 1.0)
	print("Splash portraits done: %d" % BOSSES.size())
	get_tree().quit()
