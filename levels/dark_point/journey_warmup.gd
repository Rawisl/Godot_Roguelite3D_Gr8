extends Node3D
## What the journey outro draws, for the shader warm-up (ShaderWarmup): it is built in code as the run is won, and the
## films' own materials are left out of the lists, as only a new player sees them in the intro.

const Road := preload("res://levels/intro_film/journey_road.gd")


func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = []
	for material: Material in [Homecoming.SHADOW, Homecoming.SPIRIT, Homecoming.GLOW, Homecoming.FLAME, Homecoming.HEART, Road.LAND_GROUND]:
		nodes.append(_quad(material))
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.vertex_color_use_as_albedo = true
	nodes.append(_quad(light))
	var glass := light.duplicate() as StandardMaterial3D
	glass.vertex_color_use_as_albedo = false
	nodes.append(_quad(glass))
	return nodes


func _quad(material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = QuadMesh.new()
	node.material_override = material
	return node
