class_name FoxTail
extends RefCounted
## The brush of a spirit fox: a chain of bones, each hung on the one before it, with a weight of its own. A bone is drawn
## to where it would hang behind the bone it grows on, softly and with little swing left over, so whatever the fox does
## runs down the tail as one slow wave: it trails through a turn, is left hanging as the fox springs, streams out behind a
## leap and sinks and comes to rest after it. The quick rocking of the trot stays in the root. It lies on the ground and
## against the commander instead of going through. spirit_fox.gdshader bends the brush along the bones.

const LINKS := 8
## How high each bone points at rest, in radians: out level behind the rump, then up in a slow curve to the tip.
const RISE: Array[float] = [0.3, 0.16, 0.06, 0.05, 0.14, 0.32, 0.55, 0.78]
## How hard each bone is drawn to its place: swings a second, times TAU. The tip is the loosest.
const TIGHT: Array[float] = [11.0, 9.0, 7.6, 6.5, 5.6, 4.9, 4.3, 3.9]
## The share of its place a bone takes from the bone before it; the rest from the way the fox stands.
const HUNG := 0.6
## How fast the tail takes up the lean of the body, so that each step's rocking passes it by.
const LEAN_RATE := 3.5
## Metres from the ground and from the middle of the commander a joint stays, for the thickness of the brush.
const THICK := 0.09
const KEEP_OFF := 0.55
## Farther than this in one frame the fox was set down somewhere else.
const JUMP := 2.5
const STEP := 1.0 / 60.0
## Steps it is given to sink into its place where the fox is set down.
const SETTLE := 60
## The most of its own length a bone moves in a step against the bone before it.
const MOST_SWING := 0.16

## 1 settles straight, less swings past and back.
var slack := 0.62
var weight := 1.0
## The share of its speed the air takes from a joint each second.
var air := 1.1
## Radians the tip sways aside and up and down by itself, and how fast, in radians a second: one lazy wave.
var sway := 0.26
var heave := 0.09
var sway_rate := 1.7
## The joints in the space of the fox's body, from the root on.
var bones := PackedVector3Array()

var _at := PackedVector3Array()
var _speed := PackedVector3Array()
var _time := 0.0
var _lean := 0.0
var _fresh := true


func _init() -> void:
	for list: PackedVector3Array in [bones, _at, _speed]:
		list.resize(LINKS + 1)


## The fox is set down somewhere else: it hangs behind it from the start.
func hang_anew() -> void:
	_fresh = true


## Its end in the world.
func tip() -> Vector3:
	return _at[LINKS]


## Moves the tail on. body: the fox's body in the world; root: where it grows, in its space; ground: height of the floor;
## master: the feet of the commander.
func follow(body: Transform3D, root: Transform3D, ground: float, master: Vector3, delta: float) -> void:
	var stem := body * root
	var size := stem.basis.x.length()
	var gone := stem.origin - _at[0]
	var anew := _fresh or gone.length_squared() > JUMP * JUMP
	_fresh = false
	var back := stem.basis.z.normalized()
	var lean := asin(clampf(back.y, -1.0, 1.0)) * 0.7
	_lean = lean if anew else lerpf(_lean, lean, 1.0 - exp(-LEAN_RATE * delta))
	var heading := Basis(Vector3.UP, atan2(back.x, back.z))
	_time += delta
	var ways: Array[Vector3] = []
	for link in LINKS:
		var far := (link + 1.0) / LINKS
		var aside := sin(_time * sway_rate - link * 0.42) * sway * far
		var rise := RISE[link] + _lean * (1.0 - 0.5 * far) + sin(_time * sway_rate * 0.63 - link * 0.42) * heave * far
		ways.append(heading * (Basis(Vector3.UP, aside) * Vector3(0.0, sin(rise), cos(rise))))
	var length := PassiveShapes.FOX_TAIL / LINKS * size
	if anew:
		_at[0] = stem.origin
		for link in LINKS:
			_at[link + 1] = _at[link] + ways[link] * length
			_speed[link + 1] = Vector3.ZERO
		for step in SETTLE:
			_swing(stem.origin, Vector3.ZERO, ways, length, ground + THICK * size, master, STEP)
	else:
		var steps := clampi(ceili(delta / STEP - 0.01), 1, 4)
		var part := maxf(delta, 0.0001) / steps
		var from := _at[0]
		for step in steps:
			_swing(from + gone * (step + 1.0) / steps, gone / (part * steps), ways, length, ground + THICK * size, master, part)
	var into := body.affine_inverse()
	for i in _at.size():
		bones[i] = into * _at[i]


## One step of part seconds: the root is taken to stem, and each bone follows the one before it.
func _swing(stem: Vector3, stem_speed: Vector3, ways: Array[Vector3], length: float, low: float, master: Vector3, part: float) -> void:
	_at[0] = stem
	var before := stem
	var before_speed := stem_speed
	var grown := ways[0]
	for link in LINKS:
		var way := ways[link]
		if link > 0:
			way = way.lerp(grown + ways[link] - ways[link - 1], HUNG).normalized()
		var was := _at[link + 1]
		var tight := TIGHT[link]
		var speed := _speed[link + 1]
		var pull := (before + way * length - was) * tight * tight - (speed - before_speed) * 2.0 * tight * slack
		speed += (pull - speed * air + Vector3.DOWN * weight) * part
		# However hard the fox jerks, it swings round no faster than a brush that heavy would.
		var had := (was - before).normalized()
		var out := (was + speed * part - before).normalized()
		var turned := had.angle_to(out)
		var most := MOST_SWING * part / STEP
		if turned > most:
			out = had.slerp(out, most / turned)
		# It does not fold back over the fox.
		var bent := out.dot(way)
		if bent < 0.3:
			out = (out + way * (0.6 - bent)).normalized()
		var next := before + out * length
		next.y = maxf(next.y, low)
		var off := Vector3(next.x - master.x, 0.0, next.z - master.z)
		if off.length_squared() < KEEP_OFF * KEEP_OFF and next.y < master.y + 1.6:
			next += off.normalized() * (KEEP_OFF - off.length())
		_at[link + 1] = next
		before_speed = (next - was) / part
		_speed[link + 1] = before_speed
		grown = (next - before).normalized()
		before = next
