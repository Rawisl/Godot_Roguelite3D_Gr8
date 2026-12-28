extends "res://tools/cave/portraits.gd"
## Renders the Inferno bosses' pictures for the wave cards and the encyclopedia, as the cave's.
## Run it with a window, not headless:
##   godot --path . tools/inferno/portraits.tscn

const BOSSES := {
	&"vac_lua": "vac_lua", &"hoa_son": "hoa_son", &"thiet_quyen": "thiet_quyen", &"xich_kiem": "xich_kiem",
	&"tan_ky": "tan_ky", &"viem_long": "",
}
const DRAGON := preload("res://contents/assets/characters/inferno_bosses/viem_long.glb")


func _ready() -> void:
	_build_studio()
	for id: StringName in BOSSES:
		var scene := "res://levels/inferno/bosses/units/%s.tscn" % id
		if id == &"viem_long":
			scene = "user://viem_long_portrait.tscn"
			_save_dragon(scene)
		await _render_unit(id, scene, OUT_DIR + String(id) + ".png", 0.95 if id == &"viem_long" else 0.62)
		await _render_unit(id, scene, BOOK % id, 1.0)
	print("Portraits done: %d" % BOSSES.size())
	get_tree().quit()


## The dragon's unit puts its look on as it fights; here it stands in the last of its three.
func _save_dragon(path: String) -> void:
	var unit := Node3D.new()
	var model := Node3D.new()
	model.name = "Model"
	unit.add_child(model)
	model.owner = unit
	var look := DRAGON.instantiate()
	model.add_child(look)
	look.owner = unit
	var scene := PackedScene.new()
	scene.pack(unit)
	ResourceSaver.save(scene, path)
	unit.free()
