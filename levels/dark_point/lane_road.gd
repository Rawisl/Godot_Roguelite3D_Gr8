class_name LaneRoad
extends MeshInstance3D
## Paints the road of a lane on the ground: a flat ribbon along its curve, or that of the Path3D it hangs under. UV.x
## runs across it from 0 to 1, UV.y in metres toward the barrier, for the texture of its material.

@export var material: Material
## Left empty, the curve of the parent.
@export var curve: Curve3D
@export var half_width: float = 6.0
## The texture the other way round, so two lanes do not look the same.
@export var mirrored: bool = false
## Metres above the floor.
@export var lift: float = 0.03
## Metres between two rows of points.
@export var step: float = 1.0


func _ready() -> void:
	var lane := get_parent() as Path3D
	if curve == null and lane != null:
		curve = lane.curve
	if curve == null:
		return
	var length := curve.get_baked_length()
	var rows := maxi(2, ceili(length / step) + 1)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in rows:
		var offset := length * i / (rows - 1)
		var way := curve.sample_baked(minf(offset + 0.5, length)) - curve.sample_baked(maxf(offset - 0.5, 0.0))
		var side := way.normalized().cross(Vector3.UP) * half_width
		var middle := curve.sample_baked(offset) + Vector3.UP * lift
		points.append_array([middle - side, middle + side])
		normals.append_array([Vector3.UP, Vector3.UP])
		var left := 1.0 if mirrored else 0.0
		uvs.append_array([Vector2(left, offset), Vector2(1.0 - left, offset)])
		if i > 0:
			var k := i * 2
			indices.append_array([k - 2, k, k - 1, k - 1, k, k + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var ribbon := ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ribbon.surface_set_material(0, material)
	mesh = ribbon
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
