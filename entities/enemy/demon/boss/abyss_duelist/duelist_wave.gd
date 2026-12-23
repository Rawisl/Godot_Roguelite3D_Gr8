class_name DuelistWave
extends DemonWave
## The blade of force the Abyss Duelist sends off: a sickle in the round that stands over the ground, tears it up as it
## goes, drags embers and chips along, and flies to pieces where it ends. It hits as every DemonWave does.

## Degrees of its arc, and its depth and thickness against half its width.
const ARC := 125.0
const DEPTH := 0.5
const THICK := 0.3
## Metres over the ground, and how far it tips forward, in degrees.
const HOVER := 0.75
const TIP := 14.0
## Metres from one tear in the ground to the next, and seconds each glows.
const TEAR_STEP := 1.3
const TEAR_GLOW := 0.7

var _torn_at := 0.0


func send(from: Vector3, way: Vector3, speed: float, length: float, radius: float, strike: DemonStrike, look: Material,
		fx: DemonFxLook = null, depth: float = 0.0) -> void:
	super(from, way, speed, length, radius, strike, look, fx, depth)
	scale = Vector3.ONE
	var round_by := radius / sin(deg_to_rad(ARC * 0.5))
	_crescent.mesh = AbyssShapes.crescent(round_by, ARC, radius * DEPTH, radius * THICK, 0.5)
	_crescent.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(TIP)), Vector3(0.0, HOVER, 0.0)) \
			* Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -round_by * 0.92))
	ShaderParams.set_param(_crescent, &"share", 1.0)
	ShaderParams.set_param(_crescent, &"tail", 90.0)
	_trail(AbyssSparks.Kind.EMBER, 26, 2.5)
	_trail(AbyssSparks.Kind.CHIP, 12, 1.5)
	_trail(AbyssSparks.Kind.SMOKE, 12, 0.8)


## Left behind it over its whole width.
func _trail(kind: AbyssSparks.Kind, count: int, speed: float) -> void:
	var trail := AbyssSparks.stream(self, kind, count, _look)
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	trail.emission_box_extents = Vector3(_radius * 0.75, 0.3, 0.2)
	trail.position = Vector3(0.0, HOVER, -_radius * 0.45)
	trail.direction = Vector3(0.0, 0.5, -1.0)
	trail.spread = 25.0
	trail.initial_velocity_min = speed * 0.4
	trail.initial_velocity_max = speed
	trail.flow(true)


func _physics_process(delta: float) -> void:
	super(delta)
	ShaderParams.set_param(_crescent, &"clock", _run * 0.12)
	if _run - _torn_at < TEAR_STEP or is_queued_for_deletion():
		return
	_torn_at = _run
	var right := _way.cross(Vector3.UP)
	var starts: Array = []
	for side: float in [-0.7, -0.25, 0.25, 0.7]:
		if randf() < 0.3:
			continue
		var way := _way.rotated(Vector3.UP, randf_range(-0.5, 0.5))
		starts.append([global_position + right * _radius * (side + randf_range(-0.15, 0.15)) - _way * 0.4, way, randf_range(1.0, 1.9)])
	if starts.is_empty():
		return
	AbyssRupture.from_places(get_parent(), starts, _look, 0.85).with_stones(4, 4, _way).smoulder(TEAR_GLOW)


func _break_up(at: Vector3, strength: float) -> void:
	var middle := Vector3(at.x, HOVER, at.z)
	var right := _way.cross(Vector3.UP)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 9:
		var side := (i - 4) / 4.0
		points.append(global_position + Vector3.UP * HOVER + right * side * _radius * 0.85 - _way * absf(side) * _radius * 0.4)
		ways.append((_way + right * side * 0.5 + Vector3.UP * 0.35).normalized())
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.CHIP, points, ways, roundi(36 * strength), _look, 9.0, 25.0)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, middle, _way + Vector3.UP * 0.4, roundi(26 * strength), _look, 9.0, 45.0, 0.3)
