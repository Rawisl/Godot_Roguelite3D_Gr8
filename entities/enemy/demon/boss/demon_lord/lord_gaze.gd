extends Node3D
## Two eyes in the dark: all that is seen of the Demon Lord while he is gone. They flare, one flash after the other, nearer
## each time. Only a picture.

const LOOK := preload("res://art/materials/abyss_soft_charge.tres")
const HEIGHT := 4.6
const APART := 0.62
const WIDTH := 1.3
const FLARE_TIME := 0.32

var _eyes: Array[MeshInstance3D] = []
var _flare := 0.0
var _clock := 0.0


## In the tree already.
func open(look: DemonFxLook) -> void:
	name = "Gaze"
	for side: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * WIDTH
		eye.mesh = quad
		eye.material_override = LOOK
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.position = Vector3(side * APART, HEIGHT, 0.6)
		eye.add_to_group(DarkVeil.SHOWN_GROUP)
		eye.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		add_child(eye)
		look.paint(eye)
		_eyes.append(eye)


func flare() -> void:
	_flare = 1.0


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_clock += delta
	_flare = move_toward(_flare, 0.0, delta / FLARE_TIME)
	for eye in _eyes:
		ShaderParams.set_param(eye, &"share", 0.22 + 1.0 * _flare)
		ShaderParams.set_param(eye, &"spin", _clock * 2.0)
