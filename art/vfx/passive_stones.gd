class_name PassiveStones
extends PassivePart
## The stones the Aftershock card loosens: with each blow more of them work free of the ground and hang trembling round the commander,
## their seams glowing. The swing that will break the ground takes them up in front of it, and they come down with the blade. One draw call.

const ROCK := preload("res://art/materials/passive_rock.tres")
## The slab of rock squeezed to a lump.
const LUMP := Vector3(1.15, 0.5, 1.5)
## Stones for each step gathered.
const PER_STEP := 3
const DIVE_TIME := 0.07

## {turn, out, place (PassiveSpring), size, spin, seed}.
var _pieces: Array[Dictionary] = []
## Stones on their way: {from, to, basis, size, age, falls}.
var _loose: Array[Dictionary] = []
var _heat := 0.0
var _share := 0.0
var _bred := 0
## Seconds they still hang over the place the blade comes down at.
var _lifted := 0.0


## steps gathered out of need.
func hold(steps: int, need: int) -> void:
	_share = float(steps) / maxi(need, 1)
	while _pieces.size() < steps * PER_STEP:
		_bred += 1
		var turn := TAU * fposmod(_bred * 0.382, 1.0)
		var out := 0.85 + 0.55 * fposmod(_bred * 0.71, 1.0)
		var place := PassiveSpring.new(props.at + Vector3(cos(turn), 0.0, sin(turn)) * out - Vector3.UP * 0.25)
		place.speed = Vector3.UP * (4.0 + 2.0 * fposmod(_bred * 0.53, 1.0))
		_pieces.append({"turn": turn, "out": out, "place": place, "size": 0.3 + 0.2 * fposmod(_bred * 0.29, 1.0), "spin": _bred * 1.7,
				"seed": fposmod(_bred * 0.618, 1.0)})
	if steps == 0:
		# Whatever nobody sent anywhere drops where it hangs.
		for piece in _pieces:
			_loose.append({"from": piece.place.at, "to": Vector3.INF, "basis": _pose(piece), "size": piece.size, "age": 0.0})
		_pieces.clear()


## The swing that breaks the ground lands in seconds: they gather over where it will.
func lift(seconds: float) -> void:
	_lifted = seconds + 0.08


## They all dive into centre.
func dive(centre: Vector3) -> void:
	for piece in _pieces:
		_loose.append({"from": piece.place.at, "to": centre, "basis": _pose(piece), "size": piece.size, "age": 0.0})
	_pieces.clear()


func _pose(piece: Dictionary) -> Basis:
	return Basis.from_euler(Vector3(float(piece.spin), float(piece.spin) * 0.7, float(piece.seed) * TAU))


func clear() -> void:
	super()
	_pieces.clear()
	_loose.clear()


func tick(delta: float) -> void:
	if _pieces.is_empty() and _loose.is_empty():
		if _batch != null:
			super.clear()
		return
	_heat = lerpf(_heat, 1.0 if _lifted > 0.0 else _share, soft(8.0, delta))
	_lifted = maxf(0.0, _lifted - delta)
	_begin(PassiveShapes.rock(1), ROCK)
	for i in _pieces.size():
		var piece := _pieces[i]
		piece.turn = float(piece.turn) + delta * 0.5
		piece.spin = float(piece.spin) + delta * (0.6 + 1.4 * _heat)
		var own := float(piece.seed)
		var out := Vector3(cos(piece.turn), 0.0, sin(piece.turn)) * float(piece.out)
		var rise := 0.3 + 0.55 * own * (0.5 + _heat) + 0.06 * sin(props.clock * 2.4 + own * TAU)
		var place: PassiveSpring = piece.place
		if _lifted > 0.0:
			place.pull(props.at + props.facing * 1.5 + out * 0.45 + Vector3.UP * (1.5 + rise), 24.0, 0.75, delta, props.velocity)
		else:
			place.pull(props.at + out + Vector3.UP * rise, 8.0, 0.45, delta, props.velocity * 0.7)
		# It shivers harder the nearer the ground is to breaking.
		var shiver := Vector3(sin(props.clock * 61.0 + own * 40.0), sin(props.clock * 53.0 + own * 70.0), cos(props.clock * 57.0 + own * 20.0)) * 0.022 * _heat
		_batch.add(Transform3D(_pose(piece).scaled_local(LUMP * float(piece.size)), place.at + shiver), Color(0.0, own, 0.12 + 0.5 * _heat, 0.0))
	for i in range(_loose.size() - 1, -1, -1):
		var stone := _loose[i]
		stone.age = float(stone.age) + delta
		var from: Vector3 = stone.from
		var at := from
		var done := false
		if (stone.to as Vector3).is_finite():
			var share := clampf(float(stone.age) / DIVE_TIME, 0.0, 1.0)
			at = from.lerp(stone.to, share * share) + Vector3.UP * sin(share * PI) * 0.7
			done = share >= 1.0
		else:
			at.y -= 6.0 * float(stone.age) * float(stone.age)
			done = at.y < props.at.y - 0.3
		if done:
			_loose.remove_at(i)
			continue
		_batch.add(Transform3D(((stone.basis as Basis) * Basis(Vector3.RIGHT, float(stone.age) * 9.0)).scaled_local(LUMP * float(stone.size)), at),
				Color(0.0, 0.3 * i, 0.8, 0.0))
	_batch.finish()
