extends Node3D
## One of each thing the blades of the Abyss Duelist and the Demon Lord draw, for the shader warm-up (ShaderWarmup). What
## they share with the other demons is in abyss_warmup.gd.

const MATERIALS := "res://art/materials/%s.tres"


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = [AbyssFire.bed(1, load(MATERIALS % "abyss_fire")), AbyssFire.bed(1, load(MATERIALS % "abyss_blade_fire")),
			AbyssFire.bed(1, load(MATERIALS % "abyss_duelist_fence")), AbyssFire.bed(1, load(MATERIALS % "abyss_soft_fire"), true)]
	for piece: String in ["abyss_trail", "abyss_soft_trail", "abyss_soft_charge", "abyss_soft_ripple", "abyss_soft_beam"]:
		nodes.append(_body(QuadMesh.new(), piece))
	nodes.append(_body(AbyssShapes.crescent(3.0, 90.0, 1.0, 0.3), "abyss_blade"))
	nodes.append(_body(AbyssShapes.slash(3.0, 90.0, 1.0, 0.3), "abyss_soft_blade"))
	nodes.append(_body(AbyssShapes.shock(), "abyss_shock"))
	nodes.append(_body(AbyssShapes.shock(), "abyss_soft_shock"))
	nodes.append(_body(AbyssShapes.strands(), "abyss_stream"))
	nodes.append(_body(AbyssShapes.rock(), "abyss_duelist_ash"))
	nodes.append(_many(BoxMesh.new(), "abyss_duelist_ring_sword"))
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
