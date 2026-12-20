class_name BladeRainFx
extends SkillSprites
## The glowing sprites of one Blade Rain: the small portals the swords are called through (with a
## white flash and sparks), the specks that gather along a blade as it charges, the burst where
## each sword is let go, and the glowing fragments a sword breaks into when it ends. They are the
## pool of SkillSprites drawn with skill_blade_fx.gdshader, where kind 0 is a flat portal.
## SkillAreaFx owns one per cast, calls the spawn functions as the swords reach each stage and
## advance() every frame, and keeps the cast showing while busy() is true.

const KIND_PORTAL := 0

@export_group("Summon")
## Width of a portal at a plain-size sword (metres) and how long it stays open.
@export var portal_size := 1.2
@export var portal_life := 0.6
## Sparks thrown out of a portal as the sword comes through, and how fast they fly.
@export var portal_sparks := 7
@export var portal_spark_speed := 2.4

@export_group("Charge")
## Specks drawn in to a charging blade each second, how long each lives, and how far out they start.
@export var charge_rate := 30.0
@export var charge_life := 0.35
@export var charge_reach := 0.55
@export var charge_size := 0.13

@export_group("Launch")
## Width of the burst at a sword's launch (metres, at a plain-size sword) and how long it lasts.
@export var burst_size := 2.2
@export var burst_life := 0.35
## Sparks thrown back from the launch, and how fast.
@export var burst_sparks := 6
@export var burst_spark_speed := 3.5

@export_group("Float")
## Slow specks round each hanging sword: how many a second, how far out they start, how fast they
## rise and swirl (metres a second) and how long they live.
@export var float_rate := 5.0
@export var float_reach := 0.35
@export var float_rise := 0.5
@export var float_swirl := 0.7
@export var float_life := 0.9

@export_group("Impact")
## Width of the flash where a sword hits (metres) and the sparks it throws, and how fast.
@export var impact_size := 1.7
@export var impact_sparks := 9
@export var impact_spark_speed := 5.0

@export_group("Dissolve")
## Fragments a sword breaks into at once, and shed each second while it fades.
@export var dissolve_burst := 10
@export var dissolve_rate := 55.0
@export var fragment_size := 0.16
@export var fragment_life := 0.7
@export var fragment_speed := 1.6
## How fast the fragments slow down, and how fast they fall (metres a second squared).
@export var fragment_drag := 2.2
@export var fragment_fall := 1.2

var _rim := Color.WHITE
var _core := Color.WHITE
var _mid := Color.WHITE
var _debt := 0.0
var _float_debt := 0.0


## Takes the palette's colours (the plain colours when palette is null).
func build(palette: SkillPalette) -> void:
	if palette != null:
		_rim = palette.rim
		_core = palette.core
		_mid = palette.mid


## A flat portal at `at` for a sword of `scale` times the plain size, with a flash and a ring of sparks.
## Returns its handle for move_sprite(), -1 when it was dropped.
func spawn_portal(at: Vector3, scale: float) -> int:
	var portal := spawn(KIND_PORTAL, at, Vector3.ZERO, portal_size * scale, portal_life, _rim)
	for i in portal_sparks:
		var dir := _random_dir()
		spawn(KIND_SPARK, at, dir * portal_spark_speed * randf_range(0.5, 1.2), charge_size * scale * randf_range(0.8, 1.6),
			randf_range(0.3, 0.55), _core if randf() < 0.5 else _rim, 2.5, 0.0)
	return portal


## The burst of a sword let go at `at` heading along `tip`: the flash, and sparks flung back.
func spawn_burst(at: Vector3, tip: Vector3, scale: float) -> void:
	spawn(KIND_BURST, at, Vector3.ZERO, burst_size * scale, burst_life, _rim)
	for i in burst_sparks:
		var dir := (-tip + _random_dir() * 0.7).normalized()
		spawn(KIND_SPARK, at, dir * burst_spark_speed * randf_range(0.4, 1.1), charge_size * scale * randf_range(0.8, 1.8),
			randf_range(0.25, 0.5), _core, 2.0, 0.0)


## A sword hitting something at `at` while it moves along `dir`: an energy burst and sparks flung
## back and out, falling.
func spawn_impact(at: Vector3, dir: Vector3) -> void:
	spawn(KIND_BURST, at, Vector3.ZERO, impact_size, burst_life, _rim)
	for i in impact_sparks:
		var out := (-dir * 0.6 + _random_dir()).normalized()
		spawn(KIND_SPARK, at, out * impact_spark_speed * randf_range(0.3, 1.1), charge_size * randf_range(1.0, 2.0),
			randf_range(0.25, 0.55), _core if randf() < 0.6 else _rim, 3.0, 6.0)


## Specks drawn in to a blade centred at `at` pointing along `tip`, `length` long: call each frame
## while it charges.
func charge_blade(at: Vector3, tip: Vector3, length: float, delta: float, scale: float) -> void:
	_debt += charge_rate * delta
	var side := tip.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = tip.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := tip.cross(side).normalized()
	while _debt >= 1.0:
		_debt -= 1.0
		var around := randf() * TAU
		var out := (side * cos(around) + up * sin(around)) * charge_reach * scale * randf_range(0.6, 1.2)
		var along := tip * length * randf_range(-0.35, 0.45)
		var from := at + along + out
		var vel := -out / charge_life + tip * length * 0.4
		spawn(KIND_SPARK, from, vel, charge_size * scale * randf_range(0.8, 1.5), charge_life, _core if randf() < 0.6 else _rim)


## A few slow specks round a hanging blade centred at `at` pointing along `tip`, `length` long:
## they climb in a spiral and thin out, so the sword's outline stays clear. Call each frame.
func float_blade(at: Vector3, tip: Vector3, length: float, delta: float) -> void:
	_float_debt += float_rate * delta
	var side := tip.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = tip.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := tip.cross(side).normalized()
	while _float_debt >= 1.0:
		_float_debt -= 1.0
		var around := randf() * TAU
		var radial := side * cos(around) + up * sin(around)
		var from := at + tip * length * randf_range(-0.5, 0.5) + radial * float_reach
		var swirl := tip.cross(radial) * float_swirl
		spawn(KIND_SPARK, from, Vector3.UP * float_rise + swirl, charge_size * randf_range(0.7, 1.2), float_life * randf_range(0.7, 1.2),
			_core if randf() < 0.5 else _rim, 0.3, 0.0)


## Fragments of a blade centred at `at` pointing along `tip`, `length` long, flying at `vel`:
## `burst` throws a first handful, otherwise it sheds them for delta seconds.
func dissolve_blade(at: Vector3, tip: Vector3, length: float, vel: Vector3, delta: float, burst: bool,
		scale: float) -> void:
	var count := dissolve_burst
	if not burst:
		_debt += dissolve_rate * delta
		count = int(_debt)
		_debt -= float(count)
	for i in count:
		var from := at + tip * length * randf_range(-0.5, 0.5)
		var kick := _random_dir() * fragment_speed * randf_range(0.3, 1.2)
		spawn(KIND_FRAGMENT, from, vel * 0.1 + kick, fragment_size * scale * randf_range(0.6, 1.5),
			fragment_life * randf_range(0.6, 1.2), _mid if randf() < 0.3 else _rim, fragment_drag, fragment_fall)


func _default_material() -> ShaderMaterial:
	return preload("res://art/materials/skill_blade_fx.tres")


static func _random_dir() -> Vector3:
	return Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
