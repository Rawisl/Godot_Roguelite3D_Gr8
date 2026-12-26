extends Node3D
## Puts a block of the fortress masonry under every wall build slot, from the ground up to the slot,
## so it reads as a bastion jutting from the wall. The wall towers are sunk until their platform sits
## on the walk (contents/assets/towers/*_tower_model.tscn), and their trunk below it would otherwise
## show through the thin wall. Drawn only: the wall already blocks the way.
## The blocks fade with the wall they stand in when it hides the commander or a unit (FortressOccluder), and what is built
## on the slot fades along, or its trunk would stand there bare.
## Slots join the tree with the level, so this waits a frame for them.

const MASONRY := preload("res://contents/assets/fortress/texture/arena_fortress_masonry.tres")
## Width and depth of a block, in metres: a little wider than a tower's platform.
@export var size := Vector2(2.6, 2.6)
## How far below the slot the block's top sits, so the tower's platform rests on it.
@export var top_gap := 0.03
## Opacity a block fades down to, the same as the wall's (FortressOccluder.occluded_alpha).
@export_range(0.0, 1.0) var occluded_alpha := 0.2


func _ready() -> void:
	add_to_group(OcclusionManager.OCCLUDER_GROUP)
	_build.call_deferred()


func _build() -> void:
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Node3D
		if slot == null or slot.get(&"zone") != Enums.SlotZone.WALL:
			continue
		var height := slot.global_position.y - top_gap
		if height <= 0.1:
			continue
		slot.set_meta(OcclusionManager.FOLLOWS_META, &"fortress")
		var box := BoxMesh.new()
		box.size = Vector3(size.x, height, size.y)
		var block := MeshInstance3D.new()
		block.name = "Plinth_%s" % slot.name
		block.mesh = box
		block.material_override = MASONRY
		block.set_meta(OcclusionManager.ALPHA_META, occluded_alpha)
		block.set_meta(OcclusionManager.SHADOW_ZONE_META, &"fortress")
		add_child(block)
		block.global_transform = Transform3D(
			Basis(Vector3.UP, slot.global_rotation.y),
			Vector3(slot.global_position.x, height * 0.5, slot.global_position.z))
