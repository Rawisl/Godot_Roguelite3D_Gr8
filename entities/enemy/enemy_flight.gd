class_name EnemyFlight
extends RefCounted
## A unit thrown up by a blow (Enemy.apply_launch): its model flies up and falls back, or hangs in a whirlwind for as
## long as it is told to, while its body stays on the ground, where the sword still reaches it.

## Metres a second squared it falls by.
const GRAVITY := 16.0
## Metres up at which it lies back all the way, and how far that is.
const TIP_HEIGHT := 1.0
const TIP_DEG := 38.0
## Degrees a second it turns while something holds it up, and how fast it comes to the height it is held at.
const SPIN := 420.0
const HOLD_PACE := 5.0

var height := 0.0
var _model: Node3D
var _rest: Transform3D
var _speed := 0.0
var _held_at := 0.0
var _held_left := 0.0
var _turned := 0.0


func _init(model: Node3D) -> void:
	_model = model
	if model != null:
		_rest = model.transform


## Seconds a throw of so many metres takes, up and down.
static func time_of(metres: float) -> float:
	return 2.0 * sqrt(2.0 * maxf(metres, 0.0) / GRAVITY)


func throw_up(metres: float) -> void:
	_speed = maxf(_speed, sqrt(2.0 * GRAVITY * maxf(metres, 0.0)))


## Keeps it at a height for a moment; told anew for as long as it is to hang there.
func hold(metres: float, seconds: float) -> void:
	_held_at = metres
	_held_left = seconds


## False once it is back on the ground.
func tick(delta: float) -> bool:
	if _held_left > 0.0:
		_held_left -= delta
		_speed = 0.0
		height = lerpf(height, _held_at, 1.0 - exp(-HOLD_PACE * delta))
		_turned = fposmod(_turned + SPIN * delta, 360.0)
	else:
		_speed -= GRAVITY * delta
		height += _speed * delta
		# It comes round to the way it faced as it falls.
		_turned = lerpf(_turned if _turned <= 180.0 else _turned - 360.0, 0.0, 1.0 - exp(-8.0 * delta))
		if height <= 0.0 and _speed <= 0.0:
			land()
			return false
	_show()
	return true


func land() -> void:
	height = 0.0
	if is_instance_valid(_model):
		_model.transform = _rest


func _show() -> void:
	if not is_instance_valid(_model):
		return
	var tip := deg_to_rad(TIP_DEG) * clampf(height / TIP_HEIGHT, 0.0, 1.0)
	_model.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(_turned)) * Basis(Vector3.RIGHT, -tip) * _rest.basis, _rest.origin + Vector3.UP * height)
