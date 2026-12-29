class_name LordCompass
extends MeshInstance3D
## The ring under the Demon Lord in its armour: the side of the circle that lights up is where its armour can be broken.
## It hangs on the lord and turns with it. Only a picture; LordArmour tells it what to show.

const RING := preload("res://art/materials/demon_lord_compass.tres")
## Metres over the ground, and past the circle the picture reaches.
const HEIGHT := 0.1
const MARGIN := 1.5
const FADE_TIME := 0.35

var _clock := 0.0
var _shown := 0.0
var _ready_share := 0.0


func set_up(radius: float, arc_deg: float) -> void:
	name = "Compass"
	var square := PlaneMesh.new()
	square.size = Vector2.ONE * (radius + MARGIN) * 2.0
	mesh = square
	material_override = RING
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position.y = HEIGHT
	add_to_group(DarkVeil.SHOWN_GROUP)
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	ShaderParams.set_param(self, &"radius", radius)
	ShaderParams.set_param(self, &"extent", radius + MARGIN)
	ShaderParams.set_param(self, &"half_arc", deg_to_rad(arc_deg) * 0.5)


## left and lost: one number a side, in the order of LordArmour.Flank. is_ready: the commander stands where it should.
func tell(left: Vector4, lost: Vector4, is_ready: bool, delta: float) -> void:
	_clock += delta
	_shown = move_toward(_shown, 1.0, delta / FADE_TIME)
	_ready_share = move_toward(_ready_share, 1.0 if is_ready else 0.0, delta * 8.0)
	scale = Vector3.ONE * lerpf(0.6, 1.0, smoothstep(0.0, 1.0, _shown))
	ShaderParams.set_param(self, &"open", left)
	ShaderParams.set_param(self, &"lost", lost)
	ShaderParams.set_param(self, &"ready", _ready_share)
	ShaderParams.set_param(self, &"clock", _clock)
