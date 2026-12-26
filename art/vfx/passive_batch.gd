class_name PassiveBatch
extends MultiMeshInstance3D
## Every piece of one mesh and one material in a single draw call: the ice shards, souls and swords the passive cards keep
## in the world, and the shock rings, flowers of fire and slabs they go off with. Filled anew each frame, in world space:
## start(), add() for each piece, finish(). A piece's colour and four numbers of its own (INSTANCE_CUSTOM) go to the shader.

const FIRST_ROOM := 8
## The pieces go anywhere: never culled by where the batch itself lies.
const EVERYWHERE := AABB(Vector3(-500.0, -50.0, -500.0), Vector3(1000.0, 150.0, 1000.0))

var _count := 0
var _shader: ShaderMaterial


static func make(parent: Node, shape: Mesh, material: ShaderMaterial) -> PassiveBatch:
	var batch := PassiveBatch.new()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = shape
	multi.instance_count = FIRST_ROOM
	multi.visible_instance_count = 0
	batch.multimesh = multi
	# Its own copy: the clock of the shader is written on it.
	batch._shader = material.duplicate() as ShaderMaterial
	batch.material_override = batch._shader
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.custom_aabb = EVERYWHERE
	batch.top_level = true
	batch.visible = false
	parent.add_child(batch)
	return batch


func start(clock: float) -> void:
	_count = 0
	_shader.set_shader_parameter(&"game_time", clock)


func add(place: Transform3D, own := Color(0.0, 0.0, 0.0, 0.0), tint := Color.WHITE) -> void:
	if _count >= multimesh.instance_count:
		_make_room()
	multimesh.set_instance_transform(_count, place)
	multimesh.set_instance_color(_count, tint)
	multimesh.set_instance_custom_data(_count, own)
	_count += 1


func finish() -> void:
	multimesh.visible_instance_count = _count
	visible = _count > 0


## Setting instance_count empties a multimesh, so what is in it already is put back.
func _make_room() -> void:
	var kept: Array[Array] = []
	for i in _count:
		kept.append([multimesh.get_instance_transform(i), multimesh.get_instance_color(i), multimesh.get_instance_custom_data(i)])
	multimesh.instance_count *= 2
	for i in _count:
		multimesh.set_instance_transform(i, kept[i][0])
		multimesh.set_instance_color(i, kept[i][1])
		multimesh.set_instance_custom_data(i, kept[i][2])
