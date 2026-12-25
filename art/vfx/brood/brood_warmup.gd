extends Node3D
## One of each thing the Brood Queen's effects draw, for the shader warm-up (ShaderWarmup): they are built in code as they
## are needed, and her first blows would otherwise stop the game while their shaders compile.

const MATERIALS := "res://art/materials/brood_queen_%s.tres"


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = [BroodFire.bed(1), BroodFire.bed(1, load(MATERIALS % "breath"))]
	var points := PackedVector3Array([Vector3.ZERO, Vector3.BACK, Vector3.BACK * 2.0])
	for piece: Array in [["ribbon", BroodShapes.band(points, 0.6, 0.2)], ["link", BroodShapes.band(points, 0.6, 0.2)], ["veil", BroodShapes.band(points, 0.6, 0.2)],
			["portal", BroodShapes.funnel()], ["ward", BroodShapes.dome()], ["light", QuadMesh.new()], ["glow", QuadMesh.new()], ["burn", QuadMesh.new()], ["fire_pool", PlaneMesh.new()]]:
		var body := MeshInstance3D.new()
		body.mesh = piece[1]
		body.material_override = load(MATERIALS % piece[0])
		nodes.append(body)
	var motes := MultiMeshInstance3D.new()
	motes.multimesh = MultiMesh.new()
	motes.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	motes.multimesh.mesh = AbyssShapes.shard()
	motes.multimesh.instance_count = 1
	motes.material_override = BroodWard.MOTE
	nodes.append(motes)
	return nodes
