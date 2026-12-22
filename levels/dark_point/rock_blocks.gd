@tool
class_name RockBlocks
extends MultiMeshInstance3D
## Draws one block on every box shape of the body it hangs under, all in one draw call, each a little
## taller or lower than its shape so the rock does not look cut flat.
## The blocks are laid out again each time the scene opens, in the editor too, and never saved with it: a saved
## MultiMesh makes the engine complain whenever the scene is loaded over itself.

@export var material: Material
## Lowest and highest share of the shape's height a block is drawn at.
@export var height_range: Vector2 = Vector2(0.9, 1.25)


func _validate_property(property: Dictionary) -> void:
	if property.name == "multimesh":
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _ready() -> void:
	var shapes: Array[CollisionShape3D] = []
	for child in get_parent().get_children():
		var node := child as CollisionShape3D
		if node != null and node.shape is BoxShape3D:
			shapes.append(node)
	var blocks := MultiMesh.new()
	blocks.transform_format = MultiMesh.TRANSFORM_3D
	var cube := BoxMesh.new()
	cube.material = material
	blocks.mesh = cube
	blocks.instance_count = shapes.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = shapes.size()
	for i in shapes.size():
		var size := (shapes[i].shape as BoxShape3D).size
		var height := size.y * rng.randf_range(height_range.x, height_range.y)
		var place := shapes[i].position
		place.y = height * 0.5
		blocks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size.x, height, size.z)), place))
	multimesh = blocks
