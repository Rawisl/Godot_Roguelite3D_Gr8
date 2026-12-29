class_name AbyssBlaze
extends MultiMeshInstance3D
## Fire that stands on the ground a blow left burning: tongues of uneven height along a strip or over a ring sector,
## catching one after the other and drawn back into the ground at the end. Embers and a little smoke rise off it.
## Only a picture: what burns whoever stands in it is the pool under it. Runs on arena time.

const LOOK := preload("res://art/materials/abyss_blaze.tres")
const SOFT := preload("res://art/materials/abyss_soft_blaze.tres")
const RISE_TIME := 0.3
const SINK_TIME := 0.7
## Tongues at the most, for one fire.
const MOST := 120
const EMBERS := 14
const SMOKE := 5

var _seconds := 1.0
var _spread := 0.1
var _age := 0.0
var _turn := 0.0
var _embers: AbyssSparks
var _smoke: AbyssSparks


## Down a strip. It runs along it in spread seconds and burns until `seconds` are over. tall is the height of its
## highest tongues in metres.
static func strip(parent: Node, from: Vector3, way: Vector3, length: float, width: float, look: DemonFxLook, seconds: float,
		spread: float = 0.12, tall: float = 1.9) -> AbyssBlaze:
	CoopMode.echo(&"abyss_blaze", &"strip", [parent, from, way, length, width, look, seconds, spread, tall])
	var right := way.cross(Vector3.UP)
	var spots: Array[Array] = []
	var count := clampi(roundi(length * 3.4), 8, MOST)
	for i in count:
		var share := (i + randf()) / count
		var aside := randf_range(-0.5, 0.5)
		# Highest down the middle.
		var high := tall * (1.0 - absf(aside) * 0.9) * randf_range(0.65, 1.0)
		spots.append([from + way * length * share + right * width * aside * 0.8, high, right * signf(aside) + way * 0.4, share])
	return _light(parent, spots, look, seconds, spread)


## Over a ring sector: a wall of flame along its outer edge, lower and thinner toward the middle, open over the rest.
static func sector(parent: Node, middle: Vector3, way: Vector3, radius: float, arc_deg: float, look: DemonFxLook, seconds: float,
		spread: float = 0.25, tall: float = 3.0) -> AbyssBlaze:
	CoopMode.echo(&"abyss_blaze", &"sector", [parent, middle, way, radius, arc_deg, look, seconds, spread, tall])
	var spots: Array[Array] = []
	var half := deg_to_rad(arc_deg) * 0.5
	for row: Array in [[radius - 0.35, 0.72, 1.0], [radius - 1.3, 1.5, 0.62], [radius * 0.55, 2.4, 0.4]]:
		var reach: float = row[0]
		# Kept off the two sides of the way out.
		var open := half - 0.6 / reach
		var count := roundi(2.0 * open * reach / row[1])
		for i in count:
			var turn: float = lerpf(-open, open, (i + 0.5) / count) + randf_range(-0.25, 0.25) * row[1] / reach
			var out := way.rotated(Vector3.UP, turn)
			spots.append([middle + out * (reach - randf() * 0.35), tall * row[2] * randf_range(0.6, 1.1), out, reach / radius])
	return _light(parent, spots, look, seconds, spread)


static func _light(parent: Node, spots: Array[Array], look: DemonFxLook, seconds: float, spread: float) -> AbyssBlaze:
	var blaze := AbyssPool.take(parent, AbyssBlaze, look.soft) as AbyssBlaze
	blaze.name = "Blaze"
	if blaze.multimesh == null:
		AbyssFire._fill(blaze, MOST, SOFT if look.soft else LOOK, look.soft)
	var count := mini(spots.size(), MOST)
	blaze.multimesh.visible_instance_count = count
	blaze.global_position = Vector3.ZERO
	blaze.extra_cull_margin = 4.0
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in count:
		var spot: Array = spots[i]
		var tall: float = spot[1]
		var at := (spot[0] as Vector3) * Vector3(1.0, 0.0, 1.0)
		AbyssFire.set_tongue(blaze, i, at, Vector3.UP, (spot[2] as Vector3).normalized(), tall, clampf(tall * 0.62, 0.6, 1.6), randf_range(0.6, 1.0), spot[3])
		points.append(at + Vector3.UP * 0.2)
		ways.append(Vector3.UP)
	blaze._seconds = maxf(seconds, 0.3)
	blaze._spread = maxf(spread, 0.02)
	blaze._age = 0.0
	blaze._turn = randf() * 20.0
	look.paint(blaze)
	blaze._embers = blaze._rising(AbyssSparks.Kind.MOTE, EMBERS, points, ways, look, 1.6)
	blaze._smoke = blaze._rising(AbyssSparks.Kind.SMOKE, SMOKE, points, ways, look, 0.9)
	blaze._show()
	return blaze


func _rising(kind: AbyssSparks.Kind, count: int, points: PackedVector3Array, ways: PackedVector3Array, look: DemonFxLook, speed: float) -> AbyssSparks:
	if points.is_empty() or not ParticleBudget.has_room(get_tree(), count, true):
		return null
	var rising := AbyssSparks.stream(self, kind, count, look)
	rising.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	rising.emission_points = points
	rising.emission_normals = ways
	rising.direction = Vector3.BACK
	rising.spread = 20.0
	rising.initial_velocity_min = speed * 0.5
	rising.initial_velocity_max = speed
	rising.flow(true)
	return rising


## Goes out at once: what lit it was cut short.
func put_out() -> void:
	_seconds = minf(_seconds, _age + 0.25)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		for rising: AbyssSparks in [_embers, _smoke]:
			if is_instance_valid(rising):
				rising.queue_free()
		_embers = null
		_smoke = null
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	var left := _seconds - _age
	if left < SINK_TIME:
		for rising: AbyssSparks in [_embers, _smoke]:
			if is_instance_valid(rising):
				rising.flow(false)
	# It breathes: now high, now low.
	var breath := 0.86 + 0.14 * sin(_age * 3.1 + _turn)
	ShaderParams.set_param(self, &"power", maxf(minf(_age / RISE_TIME, 1.0) * smoothstep(0.0, SINK_TIME, left) * breath, 0.01))
	ShaderParams.set_param(self, &"lit", clampf(_age / _spread, 0.0, 1.0))
	ShaderParams.set_param(self, &"clock", _turn + _age)
