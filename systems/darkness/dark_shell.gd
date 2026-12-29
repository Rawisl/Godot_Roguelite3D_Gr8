class_name DarkShell
extends MeshInstance3D
## The smoke of the dark round a demon in its shell. Only a picture: the shell itself is HealthComponent.shell, and the
## veil of the unit (DarkVeil) shows and tears it.

const TEAR_TIME := 0.35
## How much wider and taller than the unit it hangs, and how far it is thrown out as it tears.
const ROOM := 1.15
const THROWN := 1.4

static var _ball: SphereMesh


static func round_unit(unit: Enemy, material: ShaderMaterial) -> DarkShell:
	var shell := DarkShell.new()
	shell.name = "DarkShell"
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radial_segments = 20
		_ball.rings = 10
	shell.mesh = _ball
	shell.material_override = material
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.set_meta(UnitMarkers.NO_OUTLINE_META, true)
	shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	var height := unit._head_top() * ROOM
	shell.scale = Vector3(height * 0.8, height, height * 0.8)
	shell.position.y = height * 0.45
	return shell


## The smoke is thrown off and is gone.
func tear() -> void:
	if not is_visible_in_tree() or material_override == null:
		queue_free()
		return
	# Its own from here on: the others on the map stay whole.
	material_override = material_override.duplicate()
	var fall := create_tween().set_parallel()
	fall.tween_property(self, ^"scale", scale * THROWN, TEAR_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.tween_property(material_override, ^"shader_parameter/torn", 1.0, TEAR_TIME)
	fall.chain().tween_callback(queue_free)
