class_name ChestWarmup
extends RefCounted
## Everything the chest screen puts into the menu room, standing there at once in a room of its own behind the boot
## screen (ScreenManager._warm_menu_room), so the browser compiles its shaders there: the planks, the iron and the
## broken floor of the signpost, the chests with their light and name, the portal and the dust each take a version for
## the lamps of the room. Drawn first as the chest fell, they froze the page for three seconds.

## The screen and the board the signpost is built for. Only its materials matter here.
const SCREEN := Vector2(1280, 720)
const BOARD := Rect2(560, 44, 684, 536)
const FOOT := 646.0


## Moves the room's camera to the chest spot and sets the pieces up there. They go with the room.
static func set_up(room: MenuRoom) -> void:
	room.go_to_chests(true)
	var post := ChestSignpost.new()
	room.add_child(post)
	post.build(room.chest_view(), room.chest_camera_fov, SCREEN, BOARD, FOOT)
	post.stand()
	var portal := ChestPortal.new()
	room.chest_anchor().add_child(portal)
	portal.position.y = 1.9
	portal.visible = true
	portal.amount = 1.0
	for chest_id in ChestScreen.CHEST_IDS:
		var stage := ChestStage.new()
		room.add_child(stage)
		# The model first: one swapped in the frame it was tinted in leaves the renderer with materials that are gone.
		stage.setup(ChestData.load_chest(chest_id))
		stage.attach(room.chest_anchor(), room.view_camera())
		stage.show_samples()
	room.dust(room.chest_anchor().global_position + Vector3.UP, 1, 0.0, 1.0)
	_set_up_flat(room)


## What the screen itself draws with: the list on its slanted board, a card and the letter of a tier.
static func _set_up_flat(room: MenuRoom) -> void:
	var layer := CanvasLayer.new()
	room.add_child(layer)
	var list := Polygon2D.new()
	list.polygon = PackedVector2Array([Vector2.ZERO, Vector2(16, 0), Vector2(16, 14), Vector2(0, 12)])
	list.material = ShaderMaterial.new()
	(list.material as ShaderMaterial).shader = ChestList.SHADER
	layer.add_child(list)
	layer.add_child(ChestScreen.CARD_SCENE.instantiate())
	var badge := TierBadge.new()
	layer.add_child(badge)
	badge.size = Vector2(32, 32)
	badge.show_tier(RewardConfig.Tier.S, ChestResultCard.TEXT_FONT)


## Holds the shaders of meshes for the whole launch (ShaderWarmup.kept): the materials of the signpost are made in code,
## and Godot drops the shader of such a one with the last thing that uses it.
static func keep(meshes: Array[GeometryInstance3D]) -> void:
	for geometry in meshes:
		var mesh_node := geometry as MeshInstance3D
		if mesh_node != null and mesh_node.mesh != null:
			for material: Material in ShaderWarmup._materials_of(mesh_node, mesh_node.mesh):
				if material != null:
					ShaderWarmup.keep_shader(material)
