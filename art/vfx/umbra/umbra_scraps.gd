class_name UmbraScraps
extends MultiMeshInstance3D
## Scraps of shadow that move as if something pulled at them: drawn into a point, thrown low over the ground, coming off a
## body and running into the stain under it, turning round something, or blown past. They go out in the air, never up like
## smoke. One mesh drawn many times, no bodies. Only a picture. Runs on arena time.

enum Way { PULL, SCATTER, MELT, ORBIT, DRIFT, HOVER }

const LOOK := preload("res://art/materials/umbra_scrap.tres")
const TINY := 0.001
const FLOOR := 0.08

var _way := Way.SCATTER
var _spots: Array[Vector3] = []
var _pushes: Array[Vector3] = []
var _axes: Array[Vector3] = []
var _sizes: Array[float] = []
var _life := 1.0
var _lag := 0.0
var _age := 0.0
var _goal := Vector3.ZERO
var _follows: Node3D
var _lift := Vector3.ZERO
var _is_led := false
var _turn := 0.0
var _left := INF


## Drawn from radius metres round a point of a body, winding into it, one after the other until seconds are over.
static func pull(parent: Node, into: Node3D, lift: Vector3, radius: float, seconds: float, count: int, size: float = 0.3) -> UmbraScraps:
	CoopMode.echo(&"umbra_scraps", &"pull", [parent, into, lift, radius, seconds, count, size])
	var scraps := _make(parent, Way.PULL, count, size, maxf(seconds * 0.45, 0.15), seconds * 0.55)
	if scraps == null:
		return null
	scraps._lead(into, lift)
	for i in count:
		scraps._spots.append(_round(randf_range(0.7, 1.0) * radius))
	scraps._begin()
	CoopMode.track(scraps)
	return scraps


## Drawn over the ground into a point that stays.
static func pull_in(parent: Node, at: Vector3, radius: float, seconds: float, count: int, size: float = 0.35) -> UmbraScraps:
	CoopMode.echo(&"umbra_scraps", &"pull_in", [parent, at, radius, seconds, count, size])
	var scraps := _make(parent, Way.PULL, count, size, maxf(seconds * 0.5, 0.15), seconds * 0.5)
	if scraps == null:
		return null
	scraps._goal = at
	for i in count:
		scraps._spots.append(_round(randf_range(0.8, 1.0) * radius) * Vector3(1.0, 0.12, 1.0) + Vector3.UP * 0.2)
	var made := scraps._begin()
	CoopMode.track(made)
	return made


## Thrown out from points at up to speed metres a second, low; up adds to that. They slow down and go out where they are.
static func scatter(parent: Node, spots: Array[Vector3], speed: float, up: float, size: float = 0.45, life: float = 0.6, lag: float = 0.0,
		push := Vector3.ZERO) -> UmbraScraps:
	CoopMode.echo(&"umbra_scraps", &"scatter", [parent, spots, speed, up, size, life, lag, push])
	var scraps := _make(parent, Way.SCATTER, spots.size(), size, life, lag)
	if scraps == null:
		return null
	scraps._spots = spots.slice(0, scraps._sizes.size())
	for i in scraps._spots.size():
		scraps._pushes.append(_round(speed * randf_range(0.4, 1.0)) * Vector3(1.0, 0.25, 1.0) + Vector3.UP * up * randf_range(0.2, 1.0) + push)
	var made := scraps._begin()
	CoopMode.track(made)
	return made


## Come off a body at points, the large ones first, and wind down into a point on the ground.
static func melt(parent: Node, spots: Array[Vector3], into: Vector3, seconds: float, size: float = 0.6) -> UmbraScraps:
	CoopMode.echo(&"umbra_scraps", &"melt", [parent, spots, into, seconds, size])
	var scraps := _make(parent, Way.MELT, spots.size(), size, maxf(seconds * 0.8, 0.3), seconds * 0.6)
	if scraps == null:
		return null
	scraps._spots = spots.slice(0, scraps._sizes.size())
	scraps._goal = into
	scraps._sizes.sort()
	scraps._sizes.reverse()
	for i in scraps._spots.size():
		scraps._pushes.append(_round(randf_range(0.8, 2.0)))
	var made := scraps._begin()
	CoopMode.track(made)
	return made


## Turn round a body at radius and up to height over it for so many seconds; stop() ends it before.
static func orbit(parent: Node, round_it: Node3D, radius: float, height: float, seconds: float, count: int, size: float = 0.22, turn: float = 1.6) -> UmbraScraps:
	CoopMode.echo(&"umbra_scraps", &"orbit", [parent, round_it, radius, height, seconds, count, size, turn])
	var scraps := _make(parent, Way.ORBIT, count, size, seconds, 0.0)
	if scraps == null:
		return null
	scraps._lead(round_it, Vector3.ZERO)
	scraps._turn = turn
	for i in count:
		scraps._spots.append(Vector3(radius * randf_range(0.85, 1.1), randf() * height + FLOOR, TAU * i / count))
	scraps._begin()
	CoopMode.track(scraps)
	return scraps


## Blown past a body at arm's length and further, along way, again and again for so many seconds; never nearer to it than
## clear metres.
static func drift(parent: Node, past: Node3D, clear: float, reach: float, way: Vector3, seconds: float, count: int, size: float = 0.5) -> UmbraScraps:
	CoopMode.echo(&"umbra_scraps", &"drift", [parent, past, clear, reach, way, seconds, count, size])
	var scraps := _make(parent, Way.DRIFT, count, size, seconds, 0.0)
	if scraps == null:
		return null
	scraps._lead(past, Vector3.ZERO)
	scraps._goal = way
	scraps._turn = reach
	for i in count:
		var side := (1.0 if i % 2 == 0 else -1.0) * randf_range(clear, reach)
		scraps._spots.append(Vector3(side, randf_range(0.4, 3.2), randf()))
	scraps._begin()
	CoopMode.track(scraps)
	return scraps


## Come up off the ground and hang there, trembling, until they drop.
static func hover(parent: Node, spots: Array[Vector3], height: float, seconds: float, size: float = 0.4) -> UmbraScraps:
	CoopMode.echo(&"umbra_scraps", &"hover", [parent, spots, height, seconds, size])
	var scraps := _make(parent, Way.HOVER, spots.size(), size, seconds, 0.0)
	if scraps == null:
		return null
	scraps._spots = spots.slice(0, scraps._sizes.size())
	scraps._lift = Vector3.UP * height
	scraps._begin()
	CoopMode.track(scraps)
	return scraps


static func _round(radius: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * radius + Vector3.UP * randf_range(-0.3, 0.6) * radius


static func _make(parent: Node, way: Way, count: int, size: float, life: float, lag: float) -> UmbraScraps:
	if count <= 0 or parent == null or not parent.is_inside_tree():
		return null
	var scraps := UmbraScraps.new()
	scraps.name = "Scraps"
	scraps._way = way
	scraps._life = life
	scraps._lag = lag
	for i in count:
		scraps._sizes.append(size * randf_range(0.5, 1.25))
		scraps._axes.append(Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 1.0).normalized())
	parent.add_child(scraps)
	return scraps


func _lead(who: Node3D, lift: Vector3) -> void:
	_follows = who
	_lift = lift
	_is_led = true


func _begin() -> UmbraScraps:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	material_override = LOOK
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = UmbraShapes.scrap()
	multimesh.instance_count = _spots.size()
	# They go wherever they go: the box of one scrap says nothing about where.
	custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	_show()
	return self


func paint(material: Material) -> UmbraScraps:
	CoopMode.refine(self, &"paint", [material])
	material_override = material
	return self


## Lets what is there go out in a moment.
func stop() -> void:
	CoopMode.refine(self, &"stop", [])
	_left = minf(_left, 0.2)


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_left -= delta
	if _age >= _lag + _life or _left <= 0.0 or (_is_led and not is_instance_valid(_follows)):
		queue_free()
		return
	_show()


func _show() -> void:
	var middle := _goal
	if _is_led and is_instance_valid(_follows) and _follows.is_inside_tree():
		middle = _follows.global_transform * _lift
	var going := clampf(_left / 0.2, 0.0, 1.0)
	for i in _spots.size():
		var age := _age - _lag * i / _spots.size()
		if age < 0.0 or age >= _life:
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * TINY), middle))
			continue
		var share := age / _life
		var size := maxf(_sizes[i] * _size_at(share) * going, TINY)
		var turn := Basis(_axes[i], _age * (3.0 + i % 4) + i).scaled(Vector3.ONE * size)
		multimesh.set_instance_transform(i, Transform3D(turn, _place(i, age, share, middle)))
		# Those that hold together until the end are not eaten away before.
		var worn := share if _way == Way.SCATTER or _way == Way.MELT else 0.35 * smoothstep(0.8, 1.0, share)
		multimesh.set_instance_custom_data(i, Color(worn, fposmod(_sizes[i] * 37.0 + i * 0.317, 1.0), 0.0))


func _size_at(share: float) -> float:
	match _way:
		Way.PULL:
			return smoothstep(0.0, 0.2, share) * (1.0 - 0.75 * share)
		Way.ORBIT, Way.HOVER, Way.DRIFT:
			return minf(smoothstep(0.0, 0.12, share), 1.0 - smoothstep(0.85, 1.0, share))
	return 1.0 - 0.4 * smoothstep(0.55, 1.0, share)


func _place(i: int, age: float, share: float, middle: Vector3) -> Vector3:
	match _way:
		Way.PULL:
			# Faster toward the end, winding as it goes in.
			var left := 1.0 - share * share
			return middle + _spots[i].rotated(Vector3.UP, share * 2.2) * left
		Way.SCATTER:
			var gone := (1.0 - exp(-4.0 * age)) / 4.0
			var at := _spots[i] + _pushes[i] * gone * 2.0 + Vector3.DOWN * 3.0 * age * age
			return Vector3(at.x, maxf(at.y, FLOOR), at.z)
		Way.MELT:
			var out := _spots[i] + _pushes[i] * sin(PI * minf(share * 1.4, 1.0)) * 0.5
			var to := (out - middle).rotated(Vector3.UP, share * share * 2.6)
			return middle + Vector3(to.x, maxf(to.y, 0.0), to.z) * (1.0 - share * share) + Vector3.UP * FLOOR
		Way.ORBIT:
			var angle := _spots[i].z + _age * _turn * (0.8 + 0.1 * (i % 5))
			return middle + Vector3(sin(angle) * _spots[i].x, _spots[i].y + 0.12 * sin(_age * 2.0 + i), cos(angle) * _spots[i].x)
		Way.DRIFT:
			var along := (fposmod(_spots[i].z + _age * (0.22 + 0.05 * (i % 3)), 1.0) * 2.0 - 1.0) * _turn
			return middle + _goal * along + _goal.cross(Vector3.UP) * _spots[i].x + Vector3.UP * (_spots[i].y + 0.3 * sin(_age * 1.7 + i))
		Way.HOVER:
			var up := 1.0 - pow(1.0 - minf(share * 3.0, 1.0), 3.0)
			return _spots[i] + _lift * up * (0.4 + 0.2 * (i % 4)) + Vector3.UP * 0.05 * sin(_age * 21.0 + i * 2.0)
	return middle
