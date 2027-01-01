class_name PassiveBlades
extends PassivePart
## The magic swords of the Spell Snatcher. They hang behind the commander's back by their hilts: they swing as it runs and stops, go round
## behind it as it turns, and stand one behind the other so that they show as three from the side too. A new one rises out of the dark
## turning on itself. One that is sent draws back, tips over at its target and goes, spinning, its after-images behind it;
## the others rock where they hang. The fan is one draw call, those in flight another.

const MAGIC := preload("res://art/materials/passive_magic_sword.tres")
const GROW_TIME := 0.5
## Metres the lower part of a blade keeps from the commander's middle.
const CLEAR := 0.62
## To which side, how many metres further back, and how far tipped back the small, the middle and the big one hang.
const SIDES: Array[float] = [-1.0, 1.0, 0.0]
const DEPTHS: Array[float] = [0.0, 0.08, 0.3]
const LEANS: Array[float] = [0.08, 0.2, 0.5]

@export var back := 0.55
@export var height := 1.25
@export var step_deg := 36.0
@export var lengths: Array[float] = [1.25, 1.65, 2.3]
## Seconds a sword takes to tip over towards its target before it goes, to come down onto its line of flight, and to break up in
## what it struck.
@export var launch_time := 0.16
@export var join_time := 0.12
@export var sink_time := 0.18

## Each has {hilt, axis (PassiveSpring), age (since it came, -1 while it is away), pose}.
var _pieces: Array[Dictionary] = []
## Swords in flight: {bolt (untyped: freed at its hit), hilt (where it left), pose (Quaternion it left in), at, dir, speed,
## length, age, past}.
var _flights: Array[Dictionary] = []
var _flying: PassiveBatch


func hold(there: Array[bool]) -> void:
	while _pieces.size() < there.size():
		_pieces.append({"hilt": PassiveSpring.new(props.at), "axis": PassiveSpring.new(Vector3.UP), "age": -1.0, "pose": Basis.IDENTITY})
	for i in there.size():
		var piece := _pieces[i]
		if there[i] and float(piece.age) < 0.0:
			piece.age = 0.0
			piece.hilt.at = _hilt_place(i) - Vector3.UP * 0.7
			piece.hilt.speed = Vector3.UP * 2.0
		elif not there[i]:
			piece.age = -1.0


func _side_way() -> Vector3:
	return props.facing.cross(Vector3.UP)


func _hilt_place(i: int) -> Vector3:
	return props.at - props.facing * (back + DEPTHS[i]) + _side_way() * SIDES[i] * 0.24 \
			+ Vector3.UP * (height + 0.06 * sin(props.clock * 2.2 + i * 1.7))


## The size-th sword flies with bolt, length metres long. Returns where it leaves from.
func send(which: int, bolt: PassiveBolt, length: float) -> Vector3:
	var hilt := props.at + Vector3.UP * height
	var pose := Basis.IDENTITY
	if which < _pieces.size():
		hilt = _pieces[which].hilt.at
		pose = _pieces[which].pose
		_pieces[which].age = -1.0
	_flights.append({"bolt": bolt, "hilt": hilt, "pose": pose.get_rotation_quaternion(), "at": bolt.global_position, "dir": bolt.dir,
			"speed": bolt.speed, "length": length, "from": lengths[which], "age": 0.0, "past": 0.0})
	# The ones that stay feel it go.
	for piece in _pieces:
		if float(piece.age) >= 0.0:
			piece.axis.speed += _side_way() * randf_range(-2.5, 2.5) - bolt.dir * 2.5
			piece.hilt.speed -= bolt.dir * 1.6
	return hilt + pose.y.normalized() * lengths[which] * 0.5


func clear() -> void:
	super()
	_pieces.clear()
	_flights.clear()
	if _flying != null:
		_flying.queue_free()
		_flying = null


func tick(delta: float) -> void:
	if not _pieces.is_empty():
		_begin(PassiveShapes.sword(), MAGIC)
		_hang(delta)
		_batch.finish()
	if not _flights.is_empty() or _flying != null:
		_fly(delta)


func _hang(delta: float) -> void:
	for i in _pieces.size():
		var piece := _pieces[i]
		if float(piece.age) < 0.0:
			continue
		piece.age = float(piece.age) + delta
		var hilt: PassiveSpring = piece.hilt
		var axis: PassiveSpring = piece.axis
		hilt.pull(_hilt_place(i), 19.0, 0.6, delta, props.velocity * 0.4)
		# Each breathes in its own time; the point trails behind the hilt.
		var spread := deg_to_rad(step_deg) * SIDES[i] + 0.05 * sin(props.clock * 1.8 + i * 1.3)
		var rest := Vector3.UP * cos(spread) + _side_way() * sin(spread) - props.facing * LEANS[i]
		axis.pull(rest.normalized() - props.velocity * 0.035, 9.0, 0.3, delta)
		# As the fan goes round on a quick turn the blade must not cut through the hat.
		var beside := hilt.at + axis.at.normalized() * lengths[i] * 0.3
		hilt.at += props.off_the_body(beside, CLEAR) - beside
		var grown := clampf(float(piece.age) / GROW_TIME, 0.0, 1.0)
		var turn := 0.4 * sin(props.clock * 1.1 + i * 2.0) + (1.0 - grown) * (1.0 - grown) * TAU * 1.5
		var y := axis.at.normalized()
		var x := _side_way() - y * _side_way().dot(y)
		x = x.normalized() if x.length_squared() > 0.001 else y.cross(Vector3.FORWARD).normalized()
		var pose := Basis(x, y, x.cross(y)) * Basis(Vector3.UP, turn)
		piece.pose = pose
		_batch.add(Transform3D(pose.scaled_local(Vector3.ONE * maxf(lengths[i] * springy(grown), 0.01)), hilt.at),
				Color((1.0 - grown) * (1.0 - grown), 0.29 * i, 0.0, 0.0))


func _fly(delta: float) -> void:
	if _flying == null:
		_flying = PassiveBatch.make(self, PassiveShapes.sword(), MAGIC)
	_flying.start(props.clock)
	for i in range(_flights.size() - 1, -1, -1):
		var flight := _flights[i]
		flight.age = float(flight.age) + delta
		var bolt = flight.bolt
		if is_instance_valid(bolt) and not bolt.is_queued_for_deletion():
			flight.at = bolt.global_position
			flight.dir = bolt.dir
		else:
			# It struck: it runs in and breaks up.
			flight.past = float(flight.past) + delta
			flight.at += (flight.dir as Vector3) * float(flight.speed) * 0.25 * delta
		var gone := clampf(float(flight.past) / maxf(sink_time, 0.01), 0.0, 1.0)
		if gone >= 1.0:
			_flights.remove_at(i)
			continue
		var age := float(flight.age)
		var drawn := clampf(age / maxf(launch_time, 0.01), 0.0, 1.0)
		var joined := smoothstep(0.0, 1.0, (age - launch_time) / maxf(join_time, 0.01))
		var dir: Vector3 = flight.dir
		var length := lerpf(flight.from, flight.length, drawn)
		var flat := Quaternion(Basis(dir.cross(Vector3.UP).normalized(), dir, Vector3.UP))
		# It swings a little past its line and back as it aims; in flight it turns on its own length like a drill.
		var pose := Basis((flight.pose as Quaternion).slerp(flat, minf(springy(drawn), 1.06)).normalized())
		var spin := maxf(age - launch_time * 0.6, 0.0) * 22.0
		var hilt: Vector3 = (flight.hilt as Vector3) - dir * 0.55 * sin(drawn * PI * 0.5) + Vector3.UP * 0.12 * drawn
		var on_line: Vector3 = (flight.at as Vector3) - pose.y * length * 0.5
		var place := hilt.lerp(on_line, joined)
		_flying.add(Transform3D((pose * Basis(Vector3.UP, spin)).scaled_local(Vector3.ONE * length), place), Color(gone, 0.23 * i, 0.0, 0.0))
		if joined > 0.0 and gone <= 0.0:
			for k in 2:
				_flying.add(Transform3D((pose * Basis(Vector3.UP, spin - 0.7 * (k + 1))).scaled_local(Vector3.ONE * length * (0.95 - 0.08 * k)),
						place - dir * float(flight.speed) * 0.028 * (k + 1) * joined), Color(0.45 + 0.2 * k, 0.23 * i + 0.3 * k, 0.0, 0.0))
	_flying.finish()
	if _flights.is_empty():
		_flying.queue_free()
		_flying = null
