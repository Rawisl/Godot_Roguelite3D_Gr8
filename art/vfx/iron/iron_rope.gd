class_name IronRope
extends MultiMeshInstance3D
## A loose chain with weight: it hangs from one end, drags over the ground, and lags behind whatever swings it, its far end
## most of all. drive() leads it along a path; let go of, it flies on with the speed it had and falls. Its length can be
## paid out and drawn in. A barbed head hangs at its end. Only a picture. The one who owns it calls follow() every frame.

const LOOK := preload("res://art/materials/chained_dragon_links.tres")
const NODES := 15
const MOST_LINKS := 48
const SPACING := 0.43
const GROUND := 0.1
const PULL := 22.0
## Share of its speed it keeps in a sixtieth of a second, in the air and along the ground.
const AIR := 0.985
const DRAG := 0.82
const TIGHTEN := 6
## Metres its upper end may jump in a frame: past that it was put somewhere else.
const JUMP := 3.5

## Metres it is long now, and goes to at pay_rate metres a second.
var length := 2.6
var wanted_length := 2.6
var pay_rate := 12.0
## Times the size of its links.
var stout := 1.0
var heat := 0.0
## How much a taut chain shakes, in metres.
var shiver := 0.0

var _at := PackedVector3Array()
var _before := PackedVector3Array()
var _path := Callable()
var _hold := 0.0
var _clock := 0.0
var _head := MeshInstance3D.new()


func _init() -> void:
	name = "Rope"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = LOOK
	extra_cull_margin = 14.0
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = IronShapes.link()
	multimesh.instance_count = MOST_LINKS
	multimesh.visible_instance_count = 0
	_head.mesh = IronShapes.hook()
	_head.material_override = LOOK
	_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_head)


func show_head(shown: bool) -> void:
	_head.visible = shown


func pay_out(metres: float, rate: float = 12.0) -> void:
	wanted_length = metres
	pay_rate = rate


## Leads the chain: path(share) says where the place that share of the way along it should be, hold how strictly (0 to 1).
func drive(path: Callable, hold: float) -> void:
	_path = path
	_hold = hold


func let_go() -> void:
	_path = Callable()


func end() -> Vector3:
	return _at[NODES - 1] if not _at.is_empty() else global_position


## Where a place on it is, 0 at the upper end to 1.
func along(share: float) -> Vector3:
	if _at.is_empty():
		return global_position
	var place := clampf(share, 0.0, 1.0) * (NODES - 1)
	var first := mini(floori(place), NODES - 2)
	return _at[first].lerp(_at[first + 1], place - first)


## So many points along it, for the pieces it breaks into.
func pieces(count: int) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for i in count:
		spots.append(along((i + 0.5) / count))
	return spots


## Hangs it from a point for this frame.
func follow(from: Vector3, delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	if _at.is_empty():
		_lay(from)
	var moved := from - _at[0]
	if moved.length() > JUMP:
		for i in NODES:
			_at[i] += moved
			_before[i] += moved
	_clock += delta
	length = move_toward(length, wanted_length, pay_rate * delta)
	var steps := clampi(ceili(delta / 0.012), 1, 4)
	for i in (steps if delta > 0.0 else 0):
		_step(_at[0].lerp(from, float(i + 1) / steps), delta / steps)
	_draw_links()


func _lay(from: Vector3) -> void:
	for i in NODES:
		_at.append(from + Vector3.DOWN * minf(length * i / (NODES - 1), maxf(from.y - GROUND, 0.0)) + Vector3.BACK * 0.02 * i)
	_before = _at.duplicate()


func _step(from: Vector3, delta: float) -> void:
	var keep := pow(AIR, delta * 60.0)
	var slide := pow(DRAG, delta * 60.0)
	var apart := length / (NODES - 1)
	for i in range(1, NODES):
		var speed := _at[i] - _before[i]
		speed *= slide if _at[i].y <= GROUND + 0.02 else keep
		_before[i] = _at[i]
		_at[i] += speed + Vector3.DOWN * PULL * delta * delta
		if _path.is_valid():
			var share := float(i) / (NODES - 1)
			_at[i] = _at[i].lerp(_path.call(share), 1.0 - pow(1.0 - _hold, delta * 60.0))
	_at[0] = from
	_before[0] = from
	for round_of in TIGHTEN:
		for i in range(1, NODES):
			var way := _at[i] - _at[i - 1]
			var gap := way.length()
			if gap <= apart or gap < 0.0001:
				continue
			var off := way * ((gap - apart) / gap)
			if i == 1:
				_at[i] -= off
			else:
				# The end below gives way more: the weight of the rest hangs on the one above.
				_at[i] -= off * 0.6
				_at[i - 1] += off * 0.4
	for i in range(1, NODES):
		_at[i].y = maxf(_at[i].y, GROUND)


func _draw_links() -> void:
	var count := clampi(roundi(_drawn_length() / (SPACING * stout)), 1, MOST_LINKS)
	multimesh.visible_instance_count = count
	var last := _shaken(0.0)
	for i in count:
		var next := _shaken((i + 1.0) / count)
		multimesh.set_instance_transform(i, DragonLinks.link_between(last, next, i, stout))
		last = next
	var way := (last - _shaken(1.0 - 1.5 / count)).normalized()
	if way.length_squared() > 0.5 and _head.visible:
		var turned := DragonLinks.link_between(last, last + way * 0.1, 0, 1.0).basis
		_head.global_transform = Transform3D(turned.scaled(Vector3.ONE * stout), last + way * 0.4 * stout)
	ShaderParams.set_param(self, &"heat", heat)
	ShaderParams.set_param(self, &"links", float(count))
	ShaderParams.set_param(_head, &"heat", heat)


func _drawn_length() -> float:
	var sum := 0.0
	for i in range(1, NODES):
		sum += _at[i].distance_to(_at[i - 1])
	return sum


func _shaken(share: float) -> Vector3:
	var at := along(share)
	if shiver > 0.0:
		at += Vector3(sin(_clock * 61.0 + share * 23.0), sin(_clock * 83.0 + share * 31.0), sin(_clock * 71.0 + share * 17.0)) * shiver * sin(PI * share)
	return at
