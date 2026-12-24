class_name SoftBody
extends RefCounted
## A weight on a spring that follows a point of the world and comes too late: what hangs, trails and swings on the Sacrifice
## Hierophant is hung on these. It drags against the air, so that it trails behind as long as the body moves, and swings
## past when the body stops.

## The longest step it is reckoned in, in seconds, and the most it may be off, in metres.
const STEP := 0.008
const MOST := 1.3
## Farther than this it was not left behind: the body was put somewhere else.
const JUMP := 5.0

var stiffness := 60.0
var drag := 9.0
## 0 it drags against the air, 1 only against the body it hangs on.
var carried := 0.0
var most := MOST

var _at := Vector3.INF
var _pace := Vector3.ZERO
var _was := Vector3.ZERO


func _init(p_stiffness: float, p_drag: float, p_carried: float = 0.0, p_most: float = MOST) -> void:
	stiffness = p_stiffness
	drag = p_drag
	carried = p_carried
	most = p_most


## Where it is off its place after delta seconds, in the space of the world.
func follow(place: Vector3, delta: float) -> Vector3:
	if not _at.is_finite() or _at.distance_to(place) > JUMP:
		_at = place
		_was = place
		_pace = Vector3.ZERO
		return Vector3.ZERO
	if delta <= 0.0:
		return _at - place
	var body_pace := (place - _was) / delta
	var left := delta
	while left > 0.0:
		var step := minf(left, STEP)
		_pace += ((place - _at) * stiffness - (_pace - body_pace * carried) * drag) * step
		_at += _pace * step
		left -= step
	_was = place
	var off := _at - place
	if off.length() > most:
		_at = place + off.limit_length(most)
		off = _at - place
	return off


## The bend of soft_body.gdshaderinc for a point fixed to the body.
static func bent(at: Vector3, length: float, mid: Vector3, low: Vector3, twist: float) -> Vector3:
	var down := clampf(-at.y / length, 0.0, 1.2)
	return at.rotated(Vector3.UP, twist * down) + mid * 2.0 * down * (1.0 - down) + low * down * down
