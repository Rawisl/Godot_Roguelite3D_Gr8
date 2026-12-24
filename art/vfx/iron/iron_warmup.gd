extends Node3D
## One of each thing the Chained Dragon's effects draw, for the shader warm-up (ShaderWarmup): they are built in code as
## they are needed, and the first blow of the fight would otherwise stop the game while their shaders compile.

const MATERIALS := "res://art/materials/%s.tres"


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = []
	for piece: Array in [["chained_dragon_links", IronShapes.link()], ["chained_dragon_bond", IronShapes.link()], ["iron_spike", IronShapes.spike()],
			["iron_plume", QuadMesh.new()], ["iron_streak", IronShapes.shard()], ["chained_dragon_stone", AbyssShapes.slab()]]:
		var many := MultiMeshInstance3D.new()
		many.multimesh = MultiMesh.new()
		many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		many.multimesh.mesh = piece[1]
		many.multimesh.instance_count = 1
		many.material_override = load(MATERIALS % piece[0])
		nodes.append(many)
	for piece: Array in [["iron_wave", IronShapes.wave()], ["iron_flash", QuadMesh.new()], ["iron_trail", QuadMesh.new()], ["iron_rift", QuadMesh.new()], ["iron_charge", QuadMesh.new()], ["iron_breath", IronShapes.breath()], ["chained_dragon_links", IronShapes.hook()],
			["chained_dragon_scorch", PlaneMesh.new()], ["chained_dragon_post", PlaneMesh.new()], ["chained_dragon_bond_ring", PlaneMesh.new()], ["chained_dragon_stake", CylinderMesh.new()]]:
		var body := MeshInstance3D.new()
		body.mesh = piece[1]
		body.material_override = load(MATERIALS % piece[0])
		nodes.append(body)
	for kind: IronDust.Kind in [IronDust.Kind.LOW, IronDust.Kind.HAZE, IronDust.Kind.FIRE]:
		var dust := IronDust.new()
		dust._dress(kind, 1, 1.0, preload("res://art/vfx/demon/looks/chain.tres"), 1.0, Vector3.ZERO)
		nodes.append(dust)
	return nodes
