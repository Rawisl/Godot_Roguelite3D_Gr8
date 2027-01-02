class_name DemonCharge
extends MeshInstance3D
## Energy gathering on a part of a demon while it winds up: a ball that swells, with streaks drawn into it that run
## faster toward the end. It faces the camera, hangs on its part and goes by itself. One quad, no particles.

const LOOK := preload("res://art/materials/demon_charge.tres")
const SOFT := preload("res://art/materials/abyss_soft_charge.tres")
const FADE_TIME := 0.12

var _seconds := 1.0
var _age := 0.0
## Counts up from the moment it lets go, below 0 before.
var _fading := -1.0
var _spin := 0.0


## Hangs on part (a hand, a jaw, a blade) at offset in that part's own space, and gathers for seconds. size is its width
## in metres at the end, whatever the scale of the part.
static func gather(part: Node3D, seconds: float, look: DemonFxLook, size: float = 1.0, offset := Vector3.ZERO) -> DemonCharge:
	CoopMode.echo(&"demon_charge", &"gather", [part, seconds, look, size, offset])
	var charge := DemonCharge.new()
	charge.name = "Charge"
	charge._seconds = maxf(seconds, 0.05)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	charge.mesh = quad
	charge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	charge.material_override = SOFT if look.soft else LOOK
	part.add_child(charge)
	charge.position = offset
	look.paint(charge)
	charge._show()
	CoopMode.track(charge)
	return charge


## Lets go early: the wind-up was cut short.
func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	if _fading < 0.0:
		_fading = 0.0


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	var share := minf(_age / _seconds, 1.0)
	_spin += delta * lerpf(0.8, 3.0, share)
	if _fading >= 0.0:
		_fading += delta
		if _fading >= FADE_TIME:
			queue_free()
			return
	elif share >= 1.0:
		_fading = 0.0
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"share", minf(_age / _seconds, 1.0))
	ShaderParams.set_param(self, &"spin", _spin)
	ShaderParams.set_param(self, &"fade", 1.0 - clampf(_fading / FADE_TIME, 0.0, 1.0))
