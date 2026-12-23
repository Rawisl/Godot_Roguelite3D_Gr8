extends RefCounted
## Puts a cave boss's baked growths (bone_growths.gd) on its skeleton.

const PATH := "res://levels/cave/enemies/growths/%s.res"
const SHADER := preload("res://levels/cave/enemies/fx/growth.gdshader")
const Hang := preload("res://levels/cave/enemies/boss_hang.gd")

static var _material: ShaderMaterial


static func dress(skeleton: Skeleton3D, look: Node3D, variant: StringName) -> void:
	var path := PATH % variant
	if skeleton == null or not ResourceLoader.exists(path):
		return
	var growths := load(path) as Resource
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	var bones: Array[StringName] = growths.get(&"bones")
	var meshes: Array[Mesh] = growths.get(&"meshes")
	for i in bones.size():
		_piece(_hold(skeleton, bones[i]), meshes[i])
	var hang_bones: Array[StringName] = growths.get(&"hang_bones")
	var hang_at: PackedVector3Array = growths.get(&"hang_at")
	var hang_meshes: Array[Mesh] = growths.get(&"hang_meshes")
	for i in hang_bones.size():
		var hook := Hang.new()
		hook.look = look
		_hold(skeleton, hang_bones[i]).add_child(hook)
		hook.position = hang_at[i]
		_piece(hook, hang_meshes[i])


static func _hold(skeleton: Skeleton3D, bone: StringName) -> BoneAttachment3D:
	var name := "Growth_" + String(bone).replace(".", "_")
	var hold := skeleton.get_node_or_null(name) as BoneAttachment3D
	if hold == null:
		hold = BoneAttachment3D.new()
		hold.name = name
		skeleton.add_child(hold)
		hold.bone_name = bone
	return hold


static func _piece(parent: Node3D, mesh: Mesh) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material
	parent.add_child(node)
