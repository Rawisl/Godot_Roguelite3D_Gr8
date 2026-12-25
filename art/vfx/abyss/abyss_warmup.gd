extends Node3D
## One of each thing the abyss effects of nearly every demon draw, for the shader warm-up (ShaderWarmup): they are built
## in code as they are needed, and the first blow of a fight would otherwise stop the game while their shaders compile.

const LOOK := preload("res://art/vfx/demon/looks/abyss.tres")
const SOFT_LOOK := preload("res://art/vfx/demon/looks/lord.tres")
const MATERIALS := "res://art/materials/%s.tres"


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = [_many(AbyssShapes.slab(), "abyss_stone"), _many(AbyssShapes.rock(), "abyss_stone"),
			_many(AbyssShapes.crystal(), "abyss_crystal"), _many(AbyssShapes.rock(), "abyss_soft_stone")]
	for piece: String in ["abyss_rift", "abyss_gush", "abyss_scar", "abyss_soft_rift", "abyss_soft_gush"]:
		nodes.append(_body(QuadMesh.new(), piece))
	for kind: AbyssSparks.Kind in [AbyssSparks.Kind.EMBER, AbyssSparks.Kind.CHIP, AbyssSparks.Kind.SMOKE]:
		var sparks := AbyssSparks.new()
		sparks._dress(kind, 1, LOOK)
		nodes.append(sparks)
		if kind != AbyssSparks.Kind.CHIP:
			var soft := AbyssSparks.new()
			soft._dress(kind, 1, SOFT_LOOK)
			nodes.append(soft)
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
