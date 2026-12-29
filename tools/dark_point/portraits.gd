extends "res://art/cards/portraits/portrait_studio.gd"
## Renders the portraits of the dark point's demons and bosses for the wave cards (art/cards/portraits/<id>.png) with the
## studio of the campaign's, from the model of each unit scene. Run it with a window, not headless:
##   godot --path . tools/dark_point/portraits.tscn
## Ids after -- render only those:  -- brood_queen demon_lord

const DarkPointGame := preload("res://levels/dark_point/dark_point_game.gd")
## How a unit with a head is taken: metres of it the picture is high, metres the aim lies above the head and to the
## right of it, and the degrees it is turned. The others are framed by the share of their height (CROPS, ZOOMS, RAISES).
## On the small cards of the draw the count lies over the lower third, so the face stays above it.
const HEADS := {
	&"offerling": [1.15, 0.0, 0.0, 28.0], &"life_trader": [1.75, -0.12, 0.0, 28.0], &"meteor_caller": [2.35, 0.2, 0.0, 28.0],
	&"portal_warden": [2.3, 0.2, 0.0, 28.0], &"corpse_pile": [1.8, -0.15, 0.1, 28.0], &"ward_bearer": [1.9, -0.05, 0.05, 28.0],
	&"mana_leech": [1.6, -0.05, 0.1, 28.0], &"blade_breaker": [2.0, -0.05, 0.05, 28.0], &"pillar_stalker": [1.7, -0.1, 0.0, 28.0],
	&"pile_giant": [2.6, -0.25, 0.0, 28.0], &"black_dragon": [4.2, -0.4, 0.4, 88.0], &"brood_queen": [4.2, -0.3, 0.4, 45.0],
	&"shadow_dragon": [3.8, -0.3, 0.5, 45.0], &"chained_dragon": [3.8, -0.3, 0.6, 45.0],
	&"sacrifice_hierophant": [2.9, 0.0, 0.0, 28.0],
}
const CROPS := {&"abyss_duelist": 0.45, &"demon_lord": 0.5, &"living_altar": 0.9}
const ZOOMS := {&"demon_lord": 1.35, &"abyss_duelist": 1.25, &"living_altar": 1.15}
const RAISES := {&"demon_lord": 0.12, &"abyss_duelist": 0.1, &"living_furnace": 0.12, &"living_altar": 0.05}
## Parts left out of the picture: an effect that is only right on the map.
const HIDDEN := {&"brood_queen": ["NestMark"], &"sacrifice_hierophant": ["Halo", "Shell"]}


func _ready() -> void:
	_build_studio()
	var only := OS.get_cmdline_user_args()
	var scenes := DarkPointGame.DEMONS.duplicate()
	scenes.merge(DarkPointGame.BOSSES)
	for id: StringName in scenes:
		if only.is_empty() or only.has(String(id)):
			await _render_unit(id, scenes[id])
	get_tree().quit()


func _render_unit(id: StringName, scene: PackedScene) -> void:
	# Only the unit's Model is drawn: the unit itself would need a run around it.
	var unit := scene.instantiate()
	var model := unit.get_node(^"Model") as Node3D
	unit.remove_child(model)
	# What is inside the model scene keeps its owner, and with it its unique names.
	for child in model.find_children("*", "", true, false):
		if child.owner == unit:
			child.owner = null
	unit.free()
	# A demon starts its idle clip at a random moment: always the same one here.
	seed(hash(id))
	_stage.add_child(model)
	var head: Array = HEADS.get(id, [])
	model.rotation_degrees.y = TURN if head.is_empty() else head[3]
	for i in 5:
		await get_tree().process_frame
	for part: String in HIDDEN.get(id, []):
		(model.find_child(part, true, false) as Node3D).hide()
	if head.is_empty():
		_frame(_bounds(model), CROPS.get(id, DEFAULT_CROP), ZOOMS.get(id, 1.0), RAISES.get(id, 0.0), 0.0)
	else:
		_aim_at_head(model, head)
	for i in 4:
		await RenderingServer.frame_post_draw
	_viewport.get_texture().get_image().save_png(OUT_DIR + String(id) + ".png")
	print("Portrait %s" % id)
	model.queue_free()
	await get_tree().process_frame


func _aim_at_head(model: Node3D, head: Array) -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var at: Vector3
	if skeleton != null:
		at = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	else:
		# A body of separate parts.
		var part := model.find_child("Head", true, false) as VisualInstance3D
		at = part.global_transform * part.get_aabb().get_center()
	var aim := at + Vector3(head[2], head[1], 0.0)
	var distance: float = head[0] * 0.5 / tan(deg_to_rad(_camera.fov) * 0.5)
	_camera.look_at_from_position(aim + Vector3(0.0, head[0] * 0.06, distance), aim, Vector3.UP)
