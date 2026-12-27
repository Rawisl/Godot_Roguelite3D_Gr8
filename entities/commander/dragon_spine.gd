class_name DragonSpine
extends RefCounted
## The way a dragon flew, for its body to lie along. It snakes about that way, from side to side and up and down,
## and the waves stay where the head made them: the whole body runs through the same bends, one part after another.

## Metres of the way that are kept.
var length := 21.0
## Metres the head strays to a side and up, and metres from one wave to the next.
var weave := 0.3
var rise := 0.24
var wave := 5.2
## Metres the head has come since begin().
var flown := 0.0

var _places := PackedVector3Array()
## Radians it leaned to a side at each place, and metres it had flown.
var _leans := PackedFloat32Array()
var _marks := PackedFloat32Array()
var _last := Vector3.INF
var _first_way := Vector3.BACK


func begin(at: Vector3, way: Vector3) -> void:
	flown = 0.0
	_places = [at]
	_leans = [0.0]
	_marks = [0.0]
	_last = at
	_first_way = way


## The dragon came to at, flying along way and leaning by lean; calm (0 to 1) takes the waves out of its flight.
func add(at: Vector3, way: Vector3, lean: float, calm := 0.0) -> void:
	var step := at.distance_to(_last)
	if step < 0.01:
		return
	_last = at
	flown += step
	# It comes out of the sword straight.
	var share := (1.0 - calm) * smoothstep(0.0, wave * 0.5, flown)
	var turn := flown * TAU / wave
	_places.append(at + Vector3.UP.cross(way) * sin(turn) * weave * share + Vector3.UP * sin(turn * 0.8 + 0.6) * rise * share)
	_leans.append(lean)
	_marks.append(flown)
	if _marks.size() > 24 and _marks[12] < flown - length:
		_places = _places.slice(12)
		_leans = _leans.slice(12)
		_marks = _marks.slice(12)


## Where the body is that many metres behind the head; in w how far it leans there, in radians.
func place(behind: float) -> Vector4:
	return _between(_index_before(flown - behind), flown - behind)


## count places from so many metres behind the head on, gap metres apart, as seen from origin.
func places(from: float, gap: float, count: int, origin: Vector3) -> PackedVector4Array:
	var found := PackedVector4Array()
	found.resize(count)
	var i := _marks.size() - 2
	for n in count:
		var mark := flown - from - n * gap
		while i > 0 and _marks[i] > mark:
			i -= 1
		var at := _between(i, mark)
		found[n] = Vector4(at.x - origin.x, at.y - origin.y, at.z - origin.z, at.w)
	return found


func _index_before(mark: float) -> int:
	return clampi(_marks.bsearch(mark) - 1, 0, maxi(_marks.size() - 2, 0))


func _between(i: int, mark: float) -> Vector4:
	if mark <= _marks[0] or _marks.size() < 2:
		# Not flown yet: straight on back from where it began.
		var before := _places[0] - _first_way * maxf(_marks[0] - mark, 0.0)
		return Vector4(before.x, before.y, before.z, _leans[0])
	var share := clampf(inverse_lerp(_marks[i], _marks[i + 1], mark), 0.0, 1.0)
	var at := _places[i].lerp(_places[i + 1], share)
	return Vector4(at.x, at.y, at.z, lerpf(_leans[i], _leans[i + 1], share))
