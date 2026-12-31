class_name PassiveSouls
extends PassivePart
## The souls of the Soul Snatcher, little ghosts that swim. One slips out of the body, floats up, winds its way to the
## commander and joins the others on their rounds: the same soul all along. On the rounds each darts and glides on its own, bends
## along its way and keeps clear of the others and of the commander. Sent out, each turns from where it is and hunts down
## its target, trailing light. All the bodies are one draw call.

const BODY := preload("res://art/materials/passive_soul_body.tres")
const TRAIL := preload("res://art/materials/passive_trail_soul.tres")
const TRAIL_WIDTH := 0.85
const TRAIL_LIFE := 0.45
## Seconds it floats over the body before it sets off, and until a sent one is on the line of its bolt.
const FLOAT_TIME := 0.16
const JOIN_TIME := 0.24
const SINK_TIME := 0.14

## A soul has come to the commander.
signal joined(point: Vector3)

@export var radius := 1.2
@export var height := 1.2
@export var round_speed := 2.7
@export var fly_speed := 13.0
@export var size := 1.25
@export var sent_size := 1.7

## {at, speed (as the commander sees it), look (Quaternion), size, age, seed, home (it has joined the rounds), bend}.
var _pieces: Array[Dictionary] = []
## Souls sent out: {bolt (untyped: freed at its hit), at, away, side, look, age, past, speed, dir, anchor, seed}.
var _sent: Array[Dictionary] = []
var _bred := 0


## A soul leaves the body at point for the commander.
func come(point: Vector3) -> void:
	var side := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	_pieces.append(_make(point, Vector3.UP * 3.6 + side * 2.4, false))


## lit souls belong to the commander, those on their way to it with them.
func hold(lit: int) -> void:
	while _pieces.size() > lit:
		_pieces.pop_back()
	while _pieces.size() < lit:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * _pieces.size() / 3.0)
		_pieces.append(_make(props.at + out * radius + Vector3.UP * height, Vector3.ZERO, true))


func _make(at: Vector3, speed: Vector3, home: bool) -> Dictionary:
	_bred += 1
	return {"at": at, "speed": speed, "look": Quaternion.IDENTITY, "size": 0.0, "age": 0.0, "seed": fposmod(_bred * 0.37, 1.0),
			"home": home, "bend": 0.0}


## The soul nearest to bolt flies with it. holder keeps the trail, which outlives the soul.
func send(bolt: PassiveBolt, holder: Node) -> void:
	var from := bolt.global_position
	var look := Quaternion(Basis.looking_at(bolt.dir))
	var own := 0.0
	if not _pieces.is_empty():
		var near := 0
		for i in _pieces.size():
			if (_pieces[i].at as Vector3).distance_squared_to(from) < (_pieces[near].at as Vector3).distance_squared_to(from):
				near = i
		var piece: Dictionary = _pieces.pop_at(near)
		from = piece.at
		look = piece.look
		own = piece.seed
	var anchor := Node3D.new()
	add_child(anchor)
	anchor.global_position = from
	PassiveRibbon.follow(holder, anchor, TRAIL, TRAIL_WIDTH, TRAIL_LIFE)
	_sent.append({"bolt": bolt, "at": from, "to": bolt.global_position, "away": from - bolt.global_position,
			"side": 1.0 if _sent.size() % 2 == 0 else -1.0, "look": look, "age": 0.0, "past": 0.0, "speed": bolt.speed, "dir": bolt.dir,
			"anchor": anchor, "seed": own})


func clear() -> void:
	super()
	_pieces.clear()
	for soul in _sent:
		(soul.anchor as Node).queue_free()
	_sent.clear()


func tick(delta: float) -> void:
	if _pieces.is_empty() and _sent.is_empty():
		if _batch != null and _batch.visible:
			_batch.start(props.clock)
			_batch.finish()
		return
	_begin(PassiveShapes.soul(), BODY)
	_swim(delta)
	_hunt(delta)
	_batch.finish()


func _swim(delta: float) -> void:
	for piece in _pieces:
		piece.age = float(piece.age) + delta
		var at: Vector3 = piece.at
		var speed: Vector3 = piece.speed
		var own := float(piece.seed) * TAU
		var out := at - props.at
		var level := out.y
		out.y = 0.0
		var far := out.length()
		out = out / far if far > 0.01 else Vector3.RIGHT
		var ahead := Vector3(-out.z, 0.0, out.x)
		var lane := radius + 0.16 * sin(props.clock * 1.3 + own)
		# It darts, then glides.
		var goes := round_speed * (1.0 + 0.35 * sin(props.clock * 2.3 + own)) * _room(piece, out)
		var want := ahead * goes + out * (lane - far) * 3.4 \
				+ Vector3.UP * (height + 0.22 * sin(props.clock * 1.9 + own) - level) * 3.4
		var off := clampf((far - lane - 0.3) / 2.0, 0.0, 1.0)
		if off > 0.0:
			# To where the ring runs its way, so it slips in along it.
			var entry := props.at + (out + ahead).normalized() * lane + Vector3.UP * height
			want = want.lerp((entry - at).normalized() * fly_speed, off)
		var ready := smoothstep(0.0, FLOAT_TIME, float(piece.age) - 0.06) if not bool(piece.home) else 1.0
		speed = speed.lerp(want, soft(lerpf(0.8, 9.0, ready), delta))
		at = props.off_the_body(at + (speed + props.velocity * lerpf(0.92, 0.5, off)) * delta, 0.7)
		if not bool(piece.home) and off <= 0.0:
			piece.home = true
			joined.emit(at)
		piece.at = at
		piece.speed = speed
		piece.size = move_toward(float(piece.size), size, delta * 6.0)
		var swims := speed + props.velocity * 0.3
		var turned := _face(piece, swims, 11.0, delta)
		piece.bend = lerpf(float(piece.bend), clampf(turned / maxf(swims.length(), 0.8), -1.1, 1.1), soft(8.0, delta))
		_draw(piece, float(piece.size), swims.length(), float(piece.bend))


## How much faster or slower it goes to keep as far from the one before it as from the one behind.
func _room(piece: Dictionary, out: Vector3) -> float:
	var ahead := TAU
	var behind := TAU
	for i in _pieces.size():
		var other := _pieces[i]
		if other == piece or not bool(other.home):
			continue
		var theirs: Vector3 = other.at - props.at
		var gap := fposmod(Vector2(out.x, out.z).angle_to(Vector2(theirs.x, theirs.z)), TAU)
		ahead = minf(ahead, gap)
		behind = minf(behind, TAU - gap)
	return clampf(1.0 + 1.1 * (ahead - behind) * _pieces.size() / TAU, 0.2, 2.6)


## Turns it to look along way. Returns how fast it turns over the floor, in radians a second.
func _face(piece: Dictionary, way: Vector3, rate: float, delta: float) -> float:
	if way.length_squared() < 0.04 or absf(way.normalized().y) > 0.98:
		return 0.0
	var before: Quaternion = piece.look
	var after := before.slerp(Quaternion(Basis.looking_at(way.normalized())), soft(rate, delta)).normalized()
	piece.look = after
	var was := before * Vector3.FORWARD
	var now := after * Vector3.FORWARD
	return Vector2(was.x, was.z).angle_to(Vector2(now.x, now.z)) / maxf(delta, 0.001)


func _hunt(delta: float) -> void:
	for i in range(_sent.size() - 1, -1, -1):
		var soul := _sent[i]
		soul.age = float(soul.age) + delta
		var bolt = soul.bolt
		if is_instance_valid(bolt) and not bolt.is_queued_for_deletion():
			soul.to = bolt.global_position
			soul.dir = bolt.dir
		else:
			soul.past = float(soul.past) + delta
		var gone := clampf(float(soul.past) / SINK_TIME, 0.0, 1.0)
		if gone >= 1.0:
			(soul.anchor as Node).queue_free()
			_sent.remove_at(i)
			continue
		var share := clampf(float(soul.age) / JOIN_TIME, 0.0, 1.0)
		var dir: Vector3 = soul.dir
		# It swings out to one side before it falls into line, so three of them fan open.
		var beside := dir.cross(Vector3.UP).normalized() * float(soul.side) * sin(share * PI) * 0.8 + Vector3.UP * sin(share * PI) * 0.35
		var was: Vector3 = soul.at
		soul.at = (soul.to as Vector3) + (soul.away as Vector3) * (1.0 - smoothstep(0.0, 1.0, share)) + beside * (1.0 - gone)
		(soul.anchor as Node3D).global_position = soul.at
		_face(soul, soul.at - was, 22.0, delta)
		_draw(soul, lerpf(size, sent_size, share) * (1.0 - gone * gone), float(soul.speed) * 0.6, 0.0)


## Drawn out by its speed; bend is one over the radius it swims round.
func _draw(piece: Dictionary, big: float, speed: float, bend: float) -> void:
	if big <= 0.01:
		return
	var long := 1.0 + clampf(speed * 0.045, 0.0, 0.5)
	var look := Basis(piece.look as Quaternion) * Basis(Vector3.BACK, clampf(-bend * 0.5, -0.5, 0.5))
	_batch.add(Transform3D(look.scaled_local(Vector3(big / sqrt(long), big / sqrt(long), big * long)), piece.at),
			Color(0.0, piece.seed, bend * big, 0.0))
