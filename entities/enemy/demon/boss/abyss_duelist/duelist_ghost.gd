extends Node3D
## An afterimage of the Abyss Duelist: the shape it stood in, left behind by a dash, a leap or a turn, thinning out.
## Only a picture. Runs on arena time.

const LOOK := preload("res://art/materials/abyss_duelist_ghost.tres")

var _seconds := 0.3
var _age := 0.0
var _parts: Array[MeshInstance3D] = []


## Takes the shape model has now. In the tree already.
func stand_in_for(model: Node3D, seconds: float) -> void:
	name = "Ghost"
	_seconds = maxf(seconds, 0.05)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or not HitReactionManager.is_body(mesh):
			continue
		var part := MeshInstance3D.new()
		part.mesh = mesh.mesh
		part.material_override = LOOK
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		part.global_transform = mesh.global_transform
		_parts.append(part)
	_show()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	_show()


func _show() -> void:
	var left := 1.0 - _age / _seconds
	for part in _parts:
		ShaderParams.set_param(part, &"fade", left * left)
