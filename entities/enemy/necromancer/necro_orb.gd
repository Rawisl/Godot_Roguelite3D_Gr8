class_name NecroOrb
extends NecroSpell

## A glowing sphere that follows a point for a while (the big orb over the boss during the star rain,
## the bubble shield). No damage of its own.

var follow_fn: Callable
var lifetime: float = 1.0
var _t: float = 0.0
var _mesh: MeshInstance3D


func setup(radius: float, p_lifetime: float, material: Material) -> void:
	lifetime = p_lifetime
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	_mesh = MeshInstance3D.new()
	_mesh.mesh = sphere
	_mesh.material_override = material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


func tick(delta: float) -> bool:
	_t += delta
	if follow_fn.is_valid():
		global_position = follow_fn.call()
	_mesh.scale = Vector3.ONE * clampf(_t / 0.2, 0.05, 1.0)
	return _t < lifetime
