extends Node3D
## One of each thing the shadow effects draw, for the shader warm-up (ShaderWarmup): they are built in code as they are needed,
## and the first blow of a fight would otherwise stop the game while their shaders compile.

const MATERIALS := "res://art/materials/%s.tres"


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = [_many(UmbraShapes.scrap(), "umbra_scrap", true), _many(QuadMesh.new(), "umbra_smoke", true), _many(UmbraShapes.spike(), "shadow_dragon_spike", false)]
	for piece: Array in [[UmbraShapes.shell(2), "shadow_dragon_stain"], [UmbraShapes.tear(3.0, 1.0), "shadow_dragon_tear"], [UmbraShapes.ribbons(2), "shadow_dragon_rush"],
			[UmbraShapes.shade(), "shadow_dragon_shade"], [CylinderMesh.new(), "shadow_dragon_fall"], [CylinderMesh.new(), "shadow_dragon_shroud"], [AbyssShapes.shock(), "umbra_wave"],
			[AbyssShapes.crescent(3.0, 90.0, 1.0, 0.3), "umbra_slash"], [QuadMesh.new(), "umbra_thread"]]:
		var body := MeshInstance3D.new()
		body.mesh = piece[0]
		body.material_override = load(MATERIALS % piece[1])
		nodes.append(body)
	return nodes


func _many(piece: Mesh, material: String, with_data: bool) -> MultiMeshInstance3D:
	var many := MultiMeshInstance3D.new()
	many.multimesh = MultiMesh.new()
	many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	many.multimesh.use_custom_data = with_data
	many.multimesh.mesh = piece
	many.multimesh.instance_count = 1
	many.material_override = load(MATERIALS % material)
	return many
