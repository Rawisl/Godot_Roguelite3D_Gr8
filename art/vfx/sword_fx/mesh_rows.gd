class_name MeshRows
extends RefCounted
## Gathers flat four-cornered pieces into one mesh, so each part of an effect is drawn at once.

var _verts := PackedVector3Array()
var _uvs := PackedVector2Array()
var _uv2s := PackedVector2Array()
var _indices := PackedInt32Array()

func quad(corners: Array, uvs: Array, uv2: Vector2) -> void:
	var first := _verts.size()
	for i in 4:
		_verts.append(corners[i])
		_uvs.append(uvs[i])
		_uv2s.append(uv2)
	for i: int in [0, 1, 2, 2, 1, 3]:
		_indices.append(first + i)

func done() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2s
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
