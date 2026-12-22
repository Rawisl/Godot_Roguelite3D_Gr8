extends "res://art/cards/portraits/portrait_studio.gd"
## Renders the cave monsters' portraits for the wave cards (art/cards/portraits/<id>.png) with the
## studio of the campaign's, from the model of each unit scene. Run it with a window, not headless:
##   godot --path . tools/cave/portraits.tscn

## Card id -> unit scene.
const CAVE := {
	&"bone_miner": "miner", &"frost_archer": "frost_archer", &"bone_bomber": "bomber",
	&"jade_guard": "jade_guard", &"ice_spider": "spider", &"frost_slime": "slime",
	&"ice_bones": "ice_bones", &"fallen_barbarian": "fallen_barbarian", &"ice_bat": "bat",
	&"spider_rider": "spider_rider", &"haunted_armour": "haunted_armour", &"frost_mage": "frost_mage",
	&"snow_troll": "snow_troll", &"ice_giant": "ice_giant", &"ice_golem": "ice_golem",
	&"cave_jailer": "cave_jailer", &"cave_shield": "cave_shield", &"cave_priest": "cave_priest",
	&"cave_crystal": "cave_crystal", &"cave_abyss": "cave_abyss",
}
const BOOK := "res://contents/assets/encyclopedia/enemy_%s.png"
## The shapes that are not an upright figure.
const CAVE_CROP := {&"ice_spider": 1.0, &"frost_slime": 1.0, &"ice_bat": 1.0, &"spider_rider": 0.75,
		&"ice_giant": 0.6, &"snow_troll": 0.6, &"ice_golem": 0.45, &"cave_jailer": 0.6, &"cave_shield": 0.6,
		&"cave_priest": 0.6, &"cave_crystal": 0.45, &"cave_abyss": 0.45}
const CAVE_ZOOM := {&"ice_spider": 0.85, &"frost_slime": 0.85, &"ice_bat": 0.85, &"ice_golem": 0.6,
		&"cave_crystal": 0.6, &"cave_abyss": 0.6}


func _ready() -> void:
	_build_studio()
	for id: StringName in CAVE:
		await _render_unit(id, "res://levels/cave/enemies/units/%s.tscn" % CAVE[id])
	# The encyclopedia's pictures of the bosses show the whole body.
	for id: StringName in CAVE:
		if String(id).begins_with("cave_"):
			await _render_unit(id, "res://levels/cave/enemies/units/%s.tscn" % CAVE[id], BOOK % id, 1.0)
	print("Portraits done: %d" % CAVE.size())
	get_tree().quit()


func _render_unit(id: StringName, path: String, out := "", crop := 0.0) -> void:
	# Only the unit's Model is drawn: the unit itself would need a run around it.
	var unit := (load(path) as PackedScene).instantiate()
	var model := unit.get_node(^"Model") as Node3D
	unit.remove_child(model)
	for child in model.find_children("*", "", true, false):
		child.owner = null
	unit.free()
	_stage.add_child(model)
	model.rotation_degrees.y = TURN
	_pose(model)
	for i in 3:
		await get_tree().process_frame
	var box := _bounds(model)
	_frame(box, crop if crop > 0.0 else CAVE_CROP.get(id, DEFAULT_CROP), 0.95 if crop > 0.0 else CAVE_ZOOM.get(id, 1.0),
			0.0, 0.0)
	for i in 4:
		await RenderingServer.frame_post_draw
	_viewport.get_texture().get_image().save_png(out if out != "" else OUT_DIR + String(id) + ".png")
	print("Portrait %s" % id)
	model.queue_free()
	await get_tree().process_frame
