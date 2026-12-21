extends MultiMeshInstance3D
## An iron chain stretched between two points of the world.

const SPACING := 0.34
const MOST := 64


func _init() -> void:
	top_level = true
	var link := TorusMesh.new()
	link.inner_radius = 0.11
	link.outer_radius = 0.2
	link.rings = 8
	link.ring_segments = 5
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.42, 0.42, 0.48)
	iron.metallic = 0.7
	iron.roughness = 0.45
	link.material = iron
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = link
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3(-60, -10, -40), Vector3(120, 20, 80))


func span(from: Vector3, to: Vector3) -> void:
	global_transform = Transform3D.IDENTITY
	var way := to - from
	var length := way.length()
	if length < 0.05:
		multimesh.visible_instance_count = 0
		return
	var along := way / length
	var side := along.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
	var up := side.cross(along)
	var count := mini(int(length / SPACING) + 1, MOST)
	var step := length / count
	for i in count:
		# The torus lies flat about its own up: every other link stands on edge, long along the chain.
		var basis := Basis(side, up, along) if i % 2 == 0 else Basis(up, -side, along)
		multimesh.set_instance_transform(i, Transform3D(basis.scaled_local(Vector3(0.8, 1.0, 1.3)),
				from + along * step * (i + 0.5)))
	multimesh.visible_instance_count = count
