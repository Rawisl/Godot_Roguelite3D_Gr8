extends Node3D
## What is left to see of a demon or an altar given to the ritual: a copy of its model that lights up once, breaks
## into grains and is drawn into the altar. The unit itself is gone already. Only a picture, on arena time.

const LOOK := preload("res://art/materials/demon_husk.tres")

var _seconds := 0.8
var _age := 0.0
var _parts: Array[MeshInstance3D] = []


## Copies the model as it stands now. sink is the point of the world it is drawn into.
static func leave(parent: Node, model: Node3D, look: DemonFxLook, sink: Vector3, seconds: float) -> void:
	if model == null or not model.is_inside_tree():
		return
	var husk := new()
	husk.name = "Husk"
	husk._seconds = maxf(seconds, 0.05)
	parent.add_child(husk)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.is_visible_in_tree() and HitReactionManager.is_body(part):
			husk._copy(part, look, sink)
	husk._show()


func _copy(part: MeshInstance3D, look: DemonFxLook, sink: Vector3) -> void:
	var copy := MeshInstance3D.new()
	# A skin is left in the pose it had.
	copy.mesh = part.bake_mesh_from_current_skeleton_pose() if part.skin != null else part.mesh
	copy.material_override = LOOK
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader draws it out of its own box.
	copy.extra_cull_margin = 3.0
	add_child(copy)
	copy.global_transform = part.global_transform
	look.paint(copy)
	ShaderParams.set_param(copy, &"sink", sink)
	ShaderParams.set_param(copy, &"calm", 0.4 if GameState.get_setting(&"reduce_flash", false) == true else 1.0)
	_parts.append(copy)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	_show()


func _show() -> void:
	for part in _parts:
		ShaderParams.set_param(part, &"share", minf(_age / _seconds, 1.0))
