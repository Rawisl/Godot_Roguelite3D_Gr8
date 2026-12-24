extends Node3D
## One of each thing the blood effects of the Sacrifice Hierophant draw, for the shader warm-up (ShaderWarmup): they are
## built in code as they are needed, and the first blow would otherwise stop the game while their shaders compile.

const LOOK := preload("res://art/vfx/demon/looks/blood.tres")
const MATERIALS := "res://art/materials/%s.tres"
const FLAT: Array[String] = ["blood_tail", "blood_puddle", "blood_wave_thin", "blood_portal", "hierophant_sky_circle",
		"blood_splash_burst"]
const SOLID: Array[String] = ["hierophant_drop", "hierophant_basin", "hierophant_spill", "blood_orb", "blood_void", "blood_veins", "hierophant_flesh",
		"sacrifice_hierophant_shield"]


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = []
	for piece in FLAT:
		nodes.append(_body(QuadMesh.new(), piece))
	for piece in SOLID:
		nodes.append(_body(SphereMesh.new(), piece))
	nodes.append(_body(BloodShapes.hoop(), "blood_column"))
	nodes.append(_body(BloodShapes.thread(), "blood_thread"))
	nodes.append(_body(AbyssShapes.crescent(3.0, 90.0, 1.0, 0.3), "blood_slash"))
	nodes.append(_body(AbyssShapes.shock(), "blood_surge"))
	nodes.append(_many(BloodShapes.thorn(), "blood_spike"))
	nodes.append(_many(QuadMesh.new(), "blood_cloud"))
	for kind: BloodSpray.Kind in [BloodSpray.Kind.DROP, BloodSpray.Kind.CLOT, BloodSpray.Kind.MIST]:
		var spray := BloodSpray.new()
		spray._dress(kind, 1, LOOK)
		nodes.append(spray)
	return nodes


func _body(piece: Mesh, material: String) -> MeshInstance3D:
	var body := MeshInstance3D.new()
	body.mesh = piece
	body.material_override = load(MATERIALS % material)
	return body


func _many(piece: Mesh, material: String) -> MultiMeshInstance3D:
	var many := MultiMeshInstance3D.new()
	many.multimesh = BloodShapes.many(piece, 1)
	many.material_override = load(MATERIALS % material)
	return many
