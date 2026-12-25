extends MeshInstance3D
## A sign of the rite: two rings of marks that turn against each other. It lies on the ground under the lord, or stands
## upright behind a gate or the eye. Only a picture; it goes by itself after its time.

const LOOK := preload("res://art/materials/demon_lord_seal.tres")
const OPEN_TIME := 0.35
const CLOSE_TIME := 0.25
const PULSE_TIME := 0.3

## Radians a second the outer ring turns.
@export var turn_speed: float = 0.9

var _left := 0.0
var _age := 0.0
var _turn := 0.0
var _pulse := 0.0
## What is left of its light: each pulse of dim() takes some.
var _strength := 1.0


## In the tree already. width is in metres.
func open(look: DemonFxLook, width: float, seconds: float) -> void:
	name = "Seal"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * width
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	_left = seconds
	look.paint(self)
	_show()


## Stands it up, its face turned to yaw.
func stand(yaw: float) -> void:
	global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5)


## Something came through: it draws in and lights up for a moment.
func pulse() -> void:
	_pulse = 1.0


## As pulse(), and it burns lower from then on.
func dim(share: float) -> void:
	pulse()
	_strength *= 1.0 - share


## See DemonLord.keep().
func put_out() -> void:
	close()


func close() -> void:
	_left = minf(_left, CLOSE_TIME)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_turn += delta * turn_speed
	_pulse = move_toward(_pulse, 0.0, delta / PULSE_TIME)
	_show()


func _show() -> void:
	ShaderParams.set_param(self, &"spread", minf(_age / OPEN_TIME, 1.0) * (1.0 - 0.12 * _pulse))
	ShaderParams.set_param(self, &"fade", clampf(_left / CLOSE_TIME, 0.0, 1.0) * maxf(_strength, _pulse))
	ShaderParams.set_param(self, &"turn", _turn)
	ShaderParams.set_param(self, &"lit", _pulse)
