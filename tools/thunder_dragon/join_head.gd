extends SceneTree
## Joins the parts of the lightning sword's dragon head (thunder_dragon.glb, from sculpt_head.js) into one mesh, so the head is one draw
## call: the skull, the mane, the eyes and the jaw, whose corners have 1 in UV2.x and turn about its hinge in the shader
## (thunder_sword_dragon.gdshader, `hinge`). The whiskers are left out: nobody sees them at the size it is shown.
## Run: godot --headless --path . -s res://tools/thunder_dragon/join_head.gd

const MODEL := "res://tools/thunder_dragon/thunder_dragon.glb"
const OUTPUT := "res://art/vfx/thunder_sword/thunder_dragon_head.res"
const PARTS: Array[StringName] = [&"Skull", &"Mane", &"Eyes", &"Jaw"]


func _init() -> void:
	var model := (load(MODEL) as PackedScene).instantiate()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var turns := PackedVector2Array()
	var indices := PackedInt32Array()
	for part in PARTS:
		var node := model.find_child(part, true, false) as MeshInstance3D
		var arrays := node.mesh.surface_get_arrays(0)
		var first := verts.size()
		var own: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for at in own:
			verts.append(node.transform * at)
			turns.append(Vector2(1.0 if part == &"Jaw" else 0.0, 0.0))
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		colors.append_array(arrays[Mesh.ARRAY_COLOR])
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			indices.append(first + index)
		if part == &"Jaw":
			print("The jaw's hinge: ", node.position)
	model.free()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = turns
	arrays[Mesh.ARRAY_INDEX] = indices
	var joined := ImporterMesh.new()
	joined.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	joined.generate_lods(25.0, 60.0, [])
	var mesh := joined.get_mesh()
	mesh.resource_name = "ThunderDragonHead"
	print("%d corners, %d triangles, saved: %s" % [verts.size(), indices.size() / 3, error_string(ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS))])
	quit()
