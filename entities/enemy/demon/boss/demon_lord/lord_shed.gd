extends Node3D
## The plates that burst off the Demon Lord as a stage begins: the very meshes of its armour. They go in waves, the small
## ones first and the wall of its breast last, turn over in the air, strike the ground with dust and sparks and lie there
## for a moment. Black smoke comes out where each one sat. Only a picture, no bodies.

const LIFE := 2.4
const SHRINK_TIME := 0.4
const OUT_SPEED := 5.0
const UP_SPEED := 4.6
const FALL := 15.0
const SPIN := 5.0
## Seconds from the first plate to the last.
const SPREAD := 0.55
## Metres its middle lies over the ground once it is down.
const LYING := 0.25
## More plates than this strike without dust of their own.
const MOST_DUST := 7

## A plate strikes the ground.
signal clanked(at: Vector3)

var _pieces: Array[MeshInstance3D] = []
## Per piece: the plate it is taken from, second it lets go, velocity, turn, and whether it lies.
var _facts: Array[Dictionary] = []
var _look: DemonFxLook
var _bearer: Node3D
var _age := 0.0
var _dusted := 0
## How large the body stands that wore them.
var _big := 1.0


## In the tree already. Takes a copy of each plate, which stays on the lord until its turn comes.
func throw_off(plates: Array[MeshInstance3D], bearer: Node3D, look: DemonFxLook) -> void:
	name = "ShedPlates"
	_look = look
	_bearer = bearer
	var order := plates.duplicate()
	order.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool: return a.get_aabb().get_volume() < b.get_aabb().get_volume())
	for i in order.size():
		var plate: MeshInstance3D = order[i]
		var piece := MeshInstance3D.new()
		piece.mesh = plate.mesh
		piece.set_surface_override_material(0, plate.get_surface_override_material(0))
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
		piece.global_transform = plate.global_transform
		_big = piece.global_basis.get_scale().y
		_pieces.append(piece)
		_facts.append({"plate": plate, "when": SPREAD * i / maxf(order.size() - 1, 1.0), "way": Vector3.ZERO, "turn": Vector3.ZERO, "lies": false})


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	for i in _pieces.size():
		var fact := _facts[i]
		if _age < fact["when"]:
			if is_instance_valid(fact["plate"]):
				_pieces[i].global_transform = (fact["plate"] as Node3D).global_transform
		elif fact["way"] == Vector3.ZERO:
			_let_go(i)
		elif not fact["lies"]:
			_fly(i, delta)
	var size := clampf((LIFE - _age) / SHRINK_TIME, 0.01, 1.0)
	if size < 1.0:
		for piece in _pieces:
			piece.global_basis = piece.global_basis.orthonormalized() * size * _big


## Its own middle, wherever the mesh was made round.
func _middle(piece: MeshInstance3D) -> Vector3:
	return piece.global_transform * piece.get_aabb().get_center()


func _let_go(index: int) -> void:
	var at := _middle(_pieces[index])
	var from := _bearer.global_position if is_instance_valid(_bearer) else global_position
	var out := (at - from) * Vector3(1.0, 0.0, 1.0)
	out = out.normalized() if out.length_squared() > 0.01 else Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	_facts[index]["way"] = out * OUT_SPEED * randf_range(0.6, 1.2) + Vector3.UP * UP_SPEED * randf_range(0.6, 1.2)
	_facts[index]["turn"] = out.cross(Vector3.DOWN) * SPIN * randf_range(0.6, 1.3)
	if index % 2 == 0:
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, at, out + Vector3.UP * 0.5, 3, _look, 2.5, 40.0, 0.3)
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at, out, 6, _look, 8.0, 40.0, 0.2)


func _fly(index: int, delta: float) -> void:
	var fact := _facts[index]
	var piece := _pieces[index]
	fact["way"] += Vector3.DOWN * FALL * delta
	var turn: Vector3 = fact["turn"]
	var middle := _middle(piece)
	# It turns over round its own middle.
	var turned := Basis(turn.normalized(), turn.length() * delta)
	piece.global_transform = Transform3D(turned * piece.global_basis, middle + turned * (piece.global_position - middle) + (fact["way"] as Vector3) * delta)
	middle = _middle(piece)
	if middle.y > LYING or (fact["way"] as Vector3).y > 0.0:
		return
	fact["lies"] = true
	clanked.emit(middle)
	_dusted += 1
	if _dusted > MOST_DUST:
		return
	DemonDust.puff_at(get_parent(), middle, _look, 5, 0.4)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, middle, Vector3.UP, 5, _look, 6.0, 60.0, 0.2)
