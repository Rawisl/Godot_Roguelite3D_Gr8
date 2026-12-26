extends Node3D
## One of each thing only the Demon Lord's effects draw, for the shader warm-up (ShaderWarmup). His blades are in
## abyss_blade_warmup.gd.

const MATERIALS := "res://art/materials/%s.tres"


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = [_many(BoxMesh.new(), "demon_lord_links"),
			_many(AbyssShapes.shard(), "brood_queen_ward_mote"), _body(AbyssShapes.strands(), "abyss_soft_stream")]
	for piece: String in ["abyss_portal", "demon_lord_soul", "demon_lord_fire", "demon_lord_seal", "demon_lord_compass", "demon_lord_sun",
			"demon_lord_shelter"]:
		nodes.append(_body(QuadMesh.new(), piece))
	for piece: String in ["demon_lord_links", "demon_lord_armour_cracks", "demon_lord_cape", "demon_lord_ash", "demon_lord_eye_ball",
			"demon_lord_spirit", "dark_point_stone"]:
		nodes.append(_body(BoxMesh.new(), piece))
	return nodes


func _body(piece: Mesh, material: String) -> MeshInstance3D:
	var body := MeshInstance3D.new()
	body.mesh = piece
	body.material_override = load(MATERIALS % material)
	return body


func _many(piece: Mesh, material: String) -> MultiMeshInstance3D:
	var many := MultiMeshInstance3D.new()
	many.multimesh = MultiMesh.new()
	many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	many.multimesh.mesh = piece
	many.multimesh.instance_count = 1
	many.material_override = load(MATERIALS % material)
	return many
