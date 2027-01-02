class_name DragonLinks
extends MultiMeshInstance3D
## A chain drawn between two points, link by link. With slack it hangs in a bow and rests on the ground; it can tremble, or
## crawl over the ground like something alive.

@export var link_length: float = 0.43
## Times the size of its links.
@export var stout: float = 1.0
## Lowest a hanging link lies.
@export var ground_height: float = 0.12

## Metres round what it holds.
const COIL := 0.62
## Straight pieces the bow of a thrown chain is reckoned in.
const TOSS_STEPS := 16
## And the way of one that crawls.
const CRAWL_STEPS := 28

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _spots := PackedVector3Array()
var _glow := 0.0


## Co-op: points along it as the server tells them, and how they go from one word to the next.
const TOLD := 10
var _told_from: Array[Vector3] = []
var _told_to: Array[Vector3] = []


func _init() -> void:
	top_level = true


#region Co-op
func pack() -> Array:
	var points := PackedVector3Array()
	for i in TOLD if not _spots.is_empty() else 0:
		points.append(_spots[roundi(float(i) / (TOLD - 1) * (_spots.size() - 1))].snappedf(0.02))
	var look := material_override
	return [points, stout, snappedf(_glow, 0.1), look.resource_path if look != null else "", is_visible_in_tree()]


func follow(state: Array) -> void:
	stout = state[1]
	glow(state[2])
	visible = state[4]
	if state[3] != "" and (material_override == null or material_override.resource_path != state[3]):
		material_override = load(state[3]) as Material
	var fresh := _told_to.is_empty()
	_told_from.assign(Array(state[0]) if fresh else _told_to)
	_told_to.assign(Array(state[0]))
	go(1.0 if fresh else 0.0)


## share of the way from the last word to this one.
func go(share: float) -> void:
	if _told_to.is_empty() or _told_from.size() != _told_to.size():
		return
	var way: Array[Vector3] = []
	for i in _told_to.size():
		way.append(_told_from[i].lerp(_told_to[i], share))
	_from = way[0]
	_to = way[-1]
	_lay_evenly(way)
	_draw()
#endregion


## slack is how many metres the middle hangs below the straight line, shake how many the links tremble by, at a second of
## a clock.
func span(from: Vector3, to: Vector3, slack: float = 0.0, shake: float = 0.0, clock: float = 0.0) -> void:
	_from = from
	_to = to
	var count := _count_for(from.distance_to(to) + slack)
	_spots.resize(count + 1)
	for i in count + 1:
		var share := float(i) / count
		var at := _point(from, to, slack, share)
		if shake > 0.0:
			at += Vector3(sin(clock * 61.0 + i * 1.9), sin(clock * 83.0 + i * 2.7), sin(clock * 71.0 + i * 1.3)) * shake * sin(PI * share)
		_spots[i] = at
	_draw()


## Crawls along the ground from a point toward another, share of the way there, winding from side to side, its head up.
func crawl(from: Vector3, to: Vector3, share: float, clock: float) -> void:
	_from = from
	_to = from.lerp(to, share)
	var whole := from.distance_to(to)
	var side := (to - from).cross(Vector3.UP).normalized()
	var way: Array[Vector3] = []
	for i in CRAWL_STEPS + 1:
		var part := float(i) / CRAWL_STEPS
		var along := share * part
		var at := from.lerp(to, along)
		# Down from the collar in the first metres, over the ground, and up at whom it takes.
		var down := smoothstep(0.0, 0.22, along)
		var risen := smoothstep(0.86, 1.0, along)
		var wave := sin(along * whole * 1.5 - clock * 5.0) * 0.55 * down * (1.0 - risen)
		var head := smoothstep(0.75, 1.0, part) * (1.0 - risen) * 0.35
		way.append(Vector3(at.x, lerpf(lerpf(from.y, ground_height, down), to.y, risen) + head, at.z) + side * wave)
	_lay_evenly(way)
	_draw()


## Thrown over a bow from one point to another, share of the way there: high in the middle, bent aside by lean metres, the
## links turning about it as it flies. The heavy end goes first.
func toss(from: Vector3, to: Vector3, share: float, high: float, lean: float) -> void:
	_from = from
	_to = to
	var side := (to - from).cross(Vector3.UP).normalized()
	var way: Array[Vector3] = []
	for i in TOSS_STEPS + 1:
		var part := float(i) / TOSS_STEPS
		var along := share * part
		var bow := sin(PI * along)
		# What hangs behind the end sags after it.
		way.append(from.lerp(to, along) + Vector3.UP * bow * high * (1.0 - (1.0 - part) * share * 0.35) + side * bow * lean)
	_lay_evenly(way)
	_draw()


## Links of one length along a bent way.
func _lay_evenly(way: Array[Vector3]) -> void:
	var length := 0.0
	for i in range(1, way.size()):
		length += way[i].distance_to(way[i - 1])
	var count := _count_for(length)
	_spots.resize(count + 1)
	var step := length / count
	var at := 0
	var gone := 0.0
	for i in count + 1:
		while at < way.size() - 2 and gone + way[at].distance_to(way[at + 1]) < step * i:
			gone += way[at].distance_to(way[at + 1])
			at += 1
		var piece := maxf(way[at].distance_to(way[at + 1]), 0.0001)
		_spots[i] = way[at].lerp(way[at + 1], clampf((step * i - gone) / piece, 0.0, 1.0))


## Holds something: over the ground to it, up, and once and a quarter round it.
func bind(from: Vector3, held: Vector3, clock: float) -> void:
	_from = from
	_to = held
	var flat_way := (from - held) * Vector3(1.0, 0.0, 1.0)
	var toward := flat_way.normalized() if flat_way.length_squared() > 0.01 else Vector3.BACK
	var near := held + toward * COIL
	var length := from.distance_to(near) + 0.8
	var count := _count_for(length)
	var round_of := _count_for(TAU * COIL * 1.25)
	_spots.resize(count + round_of + 1)
	for i in count + 1:
		var share := float(i) / count
		var at := _point(from, near, 1.1, share)
		at += toward.cross(Vector3.UP) * sin(share * length * 1.1 - clock * 1.3) * 0.16 * sin(PI * share)
		_spots[i] = at
	for i in range(1, round_of + 1):
		var turn := TAU * 1.25 * i / round_of
		_spots[count + i] = held + toward.rotated(Vector3.UP, turn) * COIL + Vector3.UP * (0.25 - 0.6 * i / round_of + 0.03 * sin(clock * 3.0 + i))
	_draw()


func _count_for(length: float) -> int:
	return maxi(1, ceili(length / (link_length * stout)))


func _draw() -> void:
	global_transform = Transform3D.IDENTITY
	var count := _spots.size() - 1
	if multimesh == null:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = IronShapes.link()
	if multimesh.instance_count != count:
		multimesh.instance_count = count
		ShaderParams.set_param(self, &"links", float(count))
	for i in count:
		multimesh.set_instance_transform(i, link_between(_spots[i], _spots[i + 1], i, stout))


## How hot the iron glows, 0 to 1. Nothing on a chain of another material.
func glow(heat: float) -> void:
	_glow = heat
	ShaderParams.set_param(self, &"heat", heat)


## So many points along it as it was last drawn, for the pieces it breaks into.
func pieces(number: int) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for i in number:
		spots.append(_spots[mini(floori((i + 0.5) / number * _spots.size()), _spots.size() - 1)] if not _spots.is_empty() else _from.lerp(_to, (i + 0.5) / number))
	return spots


func _point(from: Vector3, to: Vector3, slack: float, share: float) -> Vector3:
	var at := from.lerp(to, share)
	if slack > 0.0:
		at.y = maxf(at.y - slack * 4.0 * share * (1.0 - share), minf(ground_height, at.y))
	return at


## Where a link from one point to the next lies. Every other one is turned on its edge.
static func link_between(from: Vector3, to: Vector3, index: int, size: float = 1.0) -> Transform3D:
	var way := to - from
	var along := way.normalized() if way.length_squared() > 0.000001 else Vector3.FORWARD
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	var turn := Basis(side, along.cross(side), along) * Basis(Vector3.BACK, PI * 0.5 * (index % 2) + 0.4)
	return Transform3D(turn.scaled(Vector3.ONE * size), (from + to) * 0.5)
