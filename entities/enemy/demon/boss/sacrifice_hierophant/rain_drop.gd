class_name RainDrop
extends BloodMover
## One drop of the rain of blood. A small circle is drawn in the air first; the drop swells under it, hangs, is drawn out and
## comes down with a ribbon behind it.

const LOOK := preload("res://art/materials/hierophant_drop.tres")
const FX := preload("res://art/vfx/demon/looks/blood.tres")
const CIRCLE := preload("res://art/materials/hierophant_sky_circle.tres")
const CIRCLE_METRES := 1.15
const SIZE := 1.5

var _drop := MeshInstance3D.new()
var _circle := MeshInstance3D.new()
var _tail: BloodTail


func _ready() -> void:
	_drop.mesh = BloodShapes.drop()
	_drop.material_override = LOOK
	_circle.mesh = BloodPicture.ground_mesh(0.5)
	_circle.material_override = CIRCLE
	_circle.top_level = true
	for body: MeshInstance3D in [_drop, _circle]:
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		add_child(body)
	# Head down.
	_drop.rotation.x = PI
	_tail = BloodTail.behind(self, FX, 0.42, 0.16)


func _show(share: float) -> void:
	visible = true
	scale = Vector3.ONE
	var waited := clampf(_age / maxf(_wait, 0.01), 0.0, 1.0)
	var fallen := clampf(share, 0.0, 1.0)
	var size := SIZE * smoothstep(0.25, 1.0, waited)
	var tremble := 1.0 + 0.08 * sin(_age * 21.0) * (1.0 - fallen)
	_drop.scale = Vector3(size * tremble * lerpf(1.0, 0.72, fallen), size * lerpf(0.85, 1.7, fallen) / tremble, size * tremble * lerpf(1.0, 0.72, fallen)).max(Vector3.ONE * 0.01)
	_circle.global_position = _from + Vector3.UP * 0.5
	var there := smoothstep(0.0, 0.5, waited) * (1.0 - smoothstep(0.0, 0.5, fallen))
	_circle.scale = Vector3.ONE * maxf(CIRCLE_METRES * 2.0 * lerpf(0.55, 1.0, there), 0.01)
	_circle.visible = there > 0.01
	ShaderParams.set_param(_circle, &"drawn", clampf(waited * 1.6, 0.0, 1.0))
	ShaderParams.set_param(_circle, &"lit", waited)
	ShaderParams.set_param(_circle, &"flow", _age)
	ShaderParams.set_param(_circle, &"shown", there)
	if fallen > 0.0:
		_tail.follow(global_position + Vector3.UP * 0.5, get_physics_process_delta_time() * TimeManager.arena_scale_for(self))
