class_name FoxTails
extends RefCounted
## The three tails of a spirit fox as chains of joints with a weight of their own: each joint is drawn to where it would hang
## behind the one before it, so a turn, a stop or a leap runs down the tail like a wave. They sink with their weight, stream out in
## the wind of a run, and lie on the ground and against the commander instead of going through. spirit_fox.gdshader bends the
## brushes along them.

const TAILS := 3
const LINKS := 4
## How far each link rises at rest, in radians: down from the rump, up again at the tip.
const RISE: Array[float] = [-0.2, -0.25, 0.12, 0.6]
## How hard each link is drawn to its place: swings a second, times TAU. The tip is the loosest.
const TIGHT: Array[float] = [15.0, 11.5, 9.0, 7.5]
## Metres from the ground and from the middle of the commander a joint stays, for the thickness of the brush.
const THICK := 0.09
const KEEP_OFF := 0.55
## Farther than this in one frame the fox was set down somewhere else.
const JUMP := 2.5
const STEP := 1.0 / 60.0

## 1 settles straight, less swings past and back.
var slack := 0.32
var weight := 2.2
## The share of its speed the air takes from a joint each second.
var air := 1.5
## Radians the tails fan out, and wag by themselves.
var fan := 0.42
var wag := 0.13
## The joints in the space of the fox's body, five to a tail from the root on.
var bones := PackedVector3Array()

var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _time := 0.0


func _init() -> void:
	for list: PackedVector3Array in [bones, _at, _speed]:
		list.resize(TAILS * (LINKS + 1))


## The end of the middle tail in the world.
func tip() -> Vector3:
	return _at[(LINKS + 1) * 2 - 1]


## Moves the tails on. body: the fox's body in the world; root: where they grow, in its space; ground: height of the floor;
## master: the feet of the commander.
func follow(body: Transform3D, root: Transform3D, ground: float, master: Vector3, delta: float) -> void:
	var stem := body * root
	var size := stem.basis.x.length()
	var turned := stem.basis.orthonormalized()
	var gone := stem.origin - _at[0]
	var anew := gone.length_squared() > JUMP * JUMP
	var steps := clampi(ceili(delta / STEP - 0.01), 1, 4)
	var part := maxf(delta, 0.0001) / steps
	_time += delta
	var stem_speed := Vector3.ZERO if anew else gone / (part * steps)
	var low := ground + THICK * size
	var near := KEEP_OFF * KEEP_OFF
	for tail in TAILS:
		var side := tail - 1
		var length := PassiveShapes.FOX_TAIL / LINKS * size * (1.0 if side == 0 else PassiveShapes.FOX_SIDE_TAIL)
		var ways: Array[Vector3] = []
		for link in LINKS:
			var aside := side * fan + sin(_time * 2.7 + side * 1.3 - link * 0.8) * wag
			ways.append(turned * (Basis(Vector3.UP, aside) * Vector3(0.0, sin(RISE[link]), cos(RISE[link]))))
		var first := tail * (LINKS + 1)
		var from := stem.origin if anew else _at[first]
		for step in steps:
			var before := from + gone * (step + 1.0) / steps if not anew else from
			var before_speed := stem_speed
			_at[first] = before
			for link in LINKS:
				var i := first + link + 1
				var way := ways[link]
				if anew:
					_at[i] = before + way * length
					_speed[i] = Vector3.ZERO
					before = _at[i]
					continue
				var was := _at[i]
				var tight := TIGHT[link]
				var speed := _speed[i]
				speed += ((before + way * length - was) * tight * tight - (speed - before_speed) * 2.0 * tight * slack - speed * air) * part
				speed.y -= weight * part
				var out := (was + speed * part - before).normalized()
				# It does not fold back over the fox.
				var bent := out.dot(way)
				if bent < 0.25:
					out = (out + way * (0.6 - bent)).normalized()
				var next := before + out * length
				next.y = maxf(next.y, low)
				var off := Vector3(next.x - master.x, 0.0, next.z - master.z)
				if off.length_squared() < near and next.y < master.y + 1.6:
					next += off.normalized() * (KEEP_OFF - off.length())
				_at[i] = next
				before_speed = (next - was) / part
				_speed[i] = before_speed
				before = next
	var into := body.affine_inverse()
	for i in _at.size():
		bones[i] = into * _at[i]
