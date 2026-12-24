extends Node3D
## One of each thing the abyss effects draw, for the shader warm-up (ShaderWarmup): they are built in code as they are
## needed, and the first blow of a fight would otherwise stop the game while their shaders compile.

const LOOK := preload("res://art/vfx/demon/looks/abyss.tres")
const MATERIALS := "res://art/materials/%s.tres"


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = [AbyssFire.bed(1, load(MATERIALS % "abyss_fire")), AbyssFire.bed(1, load(MATERIALS % "abyss_blade_fire")),
			AbyssFire.bed(1, load(MATERIALS % "abyss_duelist_fence"))]
	for piece: Array in [["abyss_stone", AbyssShapes.slab()], ["abyss_stone", AbyssShapes.rock()], ["abyss_crystal", AbyssShapes.crystal()]]:
		nodes.append(_many(piece[1], load(MATERIALS % piece[0])))
	for piece: Array in [["abyss_blade", AbyssShapes.crescent(3.0, 90.0, 1.0, 0.3)], ["abyss_shock", AbyssShapes.shock()],
			["abyss_stream", AbyssShapes.strands()], ["abyss_trail", QuadMesh.new()], ["abyss_rift", QuadMesh.new()], ["abyss_gush", QuadMesh.new()], ["abyss_scar", QuadMesh.new()],
			["abyss_duelist_ash", AbyssShapes.rock()]]:
		var body := MeshInstance3D.new()
		body.mesh = piece[1]
		body.material_override = load(MATERIALS % piece[0])
		nodes.append(body)
	for kind: AbyssSparks.Kind in [AbyssSparks.Kind.EMBER, AbyssSparks.Kind.CHIP, AbyssSparks.Kind.SMOKE]:
		var sparks := AbyssSparks.new()
		sparks._dress(kind, 1, LOOK)
		nodes.append(sparks)
	return nodes


func _many(piece: Mesh, material: Material) -> MultiMeshInstance3D:
	var many := MultiMeshInstance3D.new()
	many.multimesh = MultiMesh.new()
	many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	many.multimesh.mesh = piece
	many.multimesh.instance_count = 1
	many.material_override = material
	return many
