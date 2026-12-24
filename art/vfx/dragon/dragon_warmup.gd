extends Node3D
## One of each thing the Black Dragon's effects draw, for the shader warm-up (ShaderWarmup): they are built in code as
## they are needed, and the first breath of a fight would otherwise stop the game while their shaders compile.

const LOOK := preload("res://art/vfx/demon/looks/dragonfire.tres")
const MATERIALS := "res://art/materials/%s.tres"


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = []
	for look: String in ["dragon_blaze", "dragon_flame", "dragon_breath", "dragon_stream"]:
		var flames := MultiMeshInstance3D.new()
		DragonFlame.fill(flames, 1, load(MATERIALS % look))
		nodes.append(flames)
	for piece: Array in [["dragon_gust", DragonGust._fan(4.0, 50.0, 1.0)], ["dragon_ring", DragonRing._wall()], ["dragon_omen", PlaneMesh.new()],
			["dragon_haze", QuadMesh.new()], ["black_dragon_ground", QuadMesh.new()], ["black_dragon_vein", QuadMesh.new()], ["dragon_portal", QuadMesh.new()], ["dragon_halo", QuadMesh.new()], ["dragon_trail", QuadMesh.new()],
			["dragon_slash", QuadMesh.new()], ["dragon_meteor_rock", SphereMesh.new()],
			["black_dragon_burn", QuadMesh.new()]]:
		var body := MeshInstance3D.new()
		body.mesh = piece[1]
		body.material_override = load(MATERIALS % piece[0])
		nodes.append(body)
	var smoke := DragonSmoke.new()
	smoke._dress(1, LOOK, 0.1, 1.0)
	nodes.append(smoke)
	return nodes
