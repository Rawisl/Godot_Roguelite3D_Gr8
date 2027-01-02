class_name DuelistWave
extends DemonWave
## The force the Abyss Duelist sends off along the ground: a front of fire as wide as what it hits, highest in the middle
## and bent back at its ends, that leaves the ground scorched. Where it ends it goes up in flame and chips. No blade of its
## own is drawn. It hits as every DemonWave does.

## Degrees of the arc its front is bent to, and metres from its first tongues to its last.
const ARC := 140.0
const DEPTH := 1.3
const HOVER := 0.55
const FIRE_LOOK := preload("res://art/materials/abyss_blade_fire.tres")
const TONGUES := 52
## Metres the fire is high in the middle and at its ends, and how wide a tongue is.
const FIRE_HIGH := 2.7
const FIRE_LOW := 0.8
const TONGUE_WIDE := 1.5
## Metres from one scorched patch to the next.
const WAKE_STEP := 1.5

## The boss that sent it: it lets it be felt as it runs over the commander.
var told_by: DemonBoss

var _fire: MultiMeshInstance3D
var _left_at := 0.0
var _round_by := 1.0


func send(from: Vector3, way: Vector3, speed: float, length: float, radius: float, strike: DemonStrike, look: Material,
		fx: DemonFxLook = null, depth: float = 0.0) -> void:
	CoopMode.repeat(self, &"send", [from, way, speed, length, radius, strike, look, fx, depth])
	super(from, way, speed, length, radius, strike, look, fx, depth)
	scale = Vector3.ONE
	_round_by = radius / sin(deg_to_rad(ARC * 0.5))
	_light()
	_trail(AbyssSparks.Kind.EMBER, 30, 3.5)
	_trail(AbyssSparks.Kind.SMOKE, 16, 1.2)


## Tongues all over the front, blown backward by its run: low ones ahead, the tall ones behind them.
func _light() -> void:
	_fire = AbyssFire.bed(TONGUES, FIRE_LOOK)
	add_child(_fire)
	_look.paint(_fire)
	for i in TONGUES:
		var share := (i + 0.5) / TONGUES
		var angle := deg_to_rad(ARC) * (0.5 - share)
		var out := Vector3(sin(angle), 0.0, cos(angle))
		# By turns in three rows.
		var back := (i % 3) / 2.0
		var at := out * (_round_by - DEPTH * (back + randf_range(-0.1, 0.1))) + Vector3(0.0, 0.0, -_round_by * 0.92)
		var high := lerpf(FIRE_LOW, FIRE_HIGH, pow(sin(PI * share), 1.4)) * lerpf(0.5, 1.0, back) * randf_range(0.8, 1.15)
		AbyssFire.set_tongue(_fire, i, at, Vector3(-out.x * 0.15, 1.0, -0.6).normalized(), Vector3.FORWARD, high, TONGUE_WIDE * randf_range(0.75, 1.15),
				1.0 - back * 0.5)


## Left behind it over its whole width.
func _trail(kind: AbyssSparks.Kind, count: int, speed: float) -> void:
	var trail := AbyssSparks.stream(self, kind, count, _look)
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	trail.emission_box_extents = Vector3(_radius * 0.75, 0.3, 0.2)
	trail.position = Vector3(0.0, HOVER, -_radius * 0.45)
	trail.direction = Vector3(0.0, 0.8, -1.0)
	trail.spread = 25.0
	trail.initial_velocity_min = speed * 0.4
	trail.initial_velocity_max = speed
	trail.flow(true)


func _physics_process(delta: float) -> void:
	var hp := _hero_hp()
	super(delta)
	if _hero_hp() < hp:
		told_by.feel(&"sword_wave", true, global_position)
	if _fire == null:
		return
	ShaderParams.set_param(_fire, &"clock", _run * 0.09)
	ShaderParams.set_param(_fire, &"power", clampf(_run / 1.2, 0.05, 1.0) * clampf(_left / THIN_OUT, 0.3, 1.0))
	if _run - _left_at < WAKE_STEP or is_queued_for_deletion():
		return
	_left_at = _run
	for i in 2:
		var side := randf_range(-0.75, 0.75)
		var from := global_position + _way.cross(Vector3.UP) * _radius * side - _way * (WAKE_STEP + absf(side) * _radius * 0.5)
		AbyssScar.line(get_parent(), from, _way.rotated(Vector3.UP, side * 0.35), randf_range(1.2, 2.6), _look, randf_range(0.5, 1.1), 0.06).smoulder(0.8)


## Where it hits it splashes; where it ends all of its fire goes up at once.
func _break_up(at: Vector3, strength: float) -> void:
	var right := _way.cross(Vector3.UP)
	var is_end := _left <= 0.0
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, Vector3(at.x, HOVER, at.z), _way + Vector3.UP * 0.5, roundi(30 * strength), _look, 10.0, 45.0, 0.3)
	if not is_end:
		AbyssFlash.light(get_parent(), at + Vector3.UP, _look, 6.0, 3.0, 0.2)
		return
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for i in 9:
		var side := (i - 4) / 4.0
		points.append(global_position + Vector3.UP * HOVER + right * side * _radius * 0.85 - _way * absf(side) * _radius * 0.4)
		ways.append((_way + right * side * 0.6 + Vector3.UP * 0.6).normalized())
	AbyssSparks.throw_from(get_parent(), AbyssSparks.Kind.CHIP, points, ways, 26, _look, 10.0, 25.0)
	for side: float in [-0.55, 0.0, 0.55]:
		AbyssFire.rise(get_parent(), Vector3(global_position.x, 0.0, global_position.z) + right * side * _radius - _way * absf(side) * 0.8,
				3.0 - absf(side) * 2.0, 0.8, _look, 0.45)
	AbyssFlash.light(get_parent(), global_position + Vector3.UP * 1.5, _look, 9.0, 4.0, 0.3)


## 0 once the boss that sent it is gone.
func _hero_hp() -> int:
	return told_by._hero_hp(told_by.hero()) if is_instance_valid(told_by) else 0
