class_name SightLines
extends RefCounted
## Which side a staged view can look from without a fence post before the lens: it tests lines against the meshes of the
## scenery themselves, since most of the field's dressing has no collision and stands merged in a few large meshes.
## Take it once where the scene plays (its meshes are gathered then), and ask it as often as needed.

## A mesh of its own this small is put away when it stands in the way; the rest can only be looked past.
const LOOSE_SIZE := 5.0

var _fixed: Array[MeshInstance3D] = []
var _loose: Array[MeshInstance3D] = []


## Gathers what stands within reach metres of a place, leaving out everything under the nodes in without.
func _init(root: Node, at: Vector3, reach: float, without: Array[Node] = []) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or mesh.skin != null or not mesh.is_visible_in_tree():
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		if not box.grow(reach).has_point(at) or without.any(func(owner: Node) -> bool: return owner.is_ancestor_of(mesh)):
			continue
		if box.size.length() < LOOSE_SIZE:
			_loose.append(mesh)
		else:
			_fixed.append(mesh)


## Something that cannot be put away crosses the line.
func is_blocked(from: Vector3, to: Vector3) -> bool:
	return _fixed.any(func(mesh: MeshInstance3D) -> bool: return is_instance_valid(mesh) and _crosses(mesh, from, to))


## Something of the scenery stands within radius of a place on the ground.
func is_crowded(at: Vector3, radius: float) -> bool:
	for i in 6:
		var way := Vector3.BACK.rotated(Vector3.UP, i * TAU / 6.0) * radius
		for height: float in [0.25, 0.8]:
			var from := at + Vector3.UP * height
			if is_blocked(from, from + way) or not in_the_way(from, from + way).is_empty():
				return true
	return false


## The loose pieces whose box the line crosses.
func in_the_way(from: Vector3, to: Vector3) -> Array[MeshInstance3D]:
	return _loose.filter(func(mesh: MeshInstance3D) -> bool:
		return is_instance_valid(mesh) and (mesh.global_transform * mesh.get_aabb()).intersects_segment(from, to))


static func _crosses(mesh: MeshInstance3D, from: Vector3, to: Vector3) -> bool:
	var triangles := mesh.mesh.generate_triangle_mesh()
	if triangles == null:
		return false
	var into := mesh.global_transform.affine_inverse()
	return not triangles.intersect_segment(into * from, into * to).is_empty()
