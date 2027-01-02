class_name SwordTornadoes
extends Node3D
## The whirlwinds the last blow of the twin blades calls up. First a big one rises round the commander and flings every
## enemy near it high up and outward, the nearest the furthest. Then it splits: it is gone as the small ones come out of
## it and run off along the arms of an X, turned with the way the commander faces, fast at first and slower at the end.
## They lift every enemy they reach a little and carry it along until they break up. Whoever is thrown up is stunned.
## They do no damage of their own: the blow itself hits what it always did. Bosses stay where they are, units immune to
## knockback too, and walls hold the ones that are carried.
## What they look like is TwinTornadoField; the sounds here are for all of them together, however many there are.
## The numbers are WeaponData params. The big one: storm_time (seconds before it splits), storm_radius (metres it
## reaches), storm_push and storm_height (metres it flings the nearest enemy away and up). The small ones:
## tornado_count, tornado_time (seconds they run), tornado_speed (metres a second on average), tornado_radius (metres
## from its middle it takes hold of an enemy), tornado_height (metres it lifts one) and tornado_angle (degrees between the
## way the commander faces and the first of them: 45 is an X, 0 a cross). launch_stun is how long either stuns.

const FIELD := preload("res://art/vfx/twin_blades/twin_tornado_field.tscn")
## Seconds the slide of a dragged enemy is told ahead: longer than a frame, so it never takes a step of its own.
const HOLD_TIME := 0.12
## Seconds between two looks for more enemies.
const LOOK_EVERY := 0.06
## Seconds of each step when one is run through at once (skip).
const SKIP_STEP := 1.0 / 60.0

## Metres from the middle of the big one the small ones come out of it.
@export var rise_at := 0.5
## How wide and how tall the big one is, over a small one, and seconds it takes to get hold of anybody.
@export var storm_size := Vector2(2.1, 1.65)
@export var storm_grip := 0.1
## Share of storm_push for an enemy at the very edge of the big one.
@export_range(0.0, 1.0) var edge_push := 0.55
## How much faster than their average they start; they end as much slower.
@export_range(0.0, 0.9) var rush := 0.45
## Metres from the middle of a whirlwind the enemies in it go round, degrees a second they do, and metres a second they
## are drawn in on top of its own speed.
@export var hold_at := 0.55
@export var swirl := 300.0
@export var draw_in := 6.5
@export var hit_height := 2.4
## Metres past its reach an enemy may hang back, at a wall or a corner, before it is let go.
@export var let_go := 0.9
## Seconds the wind takes to go quiet at the end.
@export var quiet_time := 0.35

var _storm: Storm
var _runs: Array[Run] = []
var _circle := CylinderShape3D.new()
var _query: HitboxQuery
var _caster: Node3D
var _field: TwinTornadoField
var _wind_db := 0.0
var _quiet := 1.0

@onready var _wind := $Wind as AudioStreamPlayer
@onready var _howl := $Howl as AudioStreamPlayer
@onready var _boom := $Boom as AudioStreamPlayer
@onready var _split := $Split as AudioStreamPlayer


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_query = SkillGeometry.make_query(_circle, &"sword_tornadoes")
	_wind_db = _wind.volume_db
	_field = FIELD.instantiate() as TwinTornadoField
	add_child(_field)
	set_physics_process(false)


func is_out() -> bool:
	return _storm != null or not _runs.is_empty()


## Calls the big one up at a place on the ground, or the small ones at once where the weapon has no big one; way is
## the way the commander faces.
func call_up(from: Vector3, way: Vector3, weapon: WeaponData, caster: Node3D) -> void:
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	if flat.is_zero_approx() or weapon.get_param(&"tornado_count") < 1.0 or weapon.get_param(&"tornado_time") <= 0.0:
		return
	_caster = caster
	# One that has not split yet does now.
	_break_storm()
	_storm = Storm.new()
	_storm.at = from
	_storm.way = flat
	_storm.weapon = weapon
	_storm.look = _field.raise(from, Vector3.ZERO, storm_size)
	_quiet = 0.0
	_wind.volume_db = _wind_db
	_wind.pitch_scale = randf_range(0.95, 1.05)
	_howl.pitch_scale = randf_range(0.9, 1.1)
	if SkillActor.is_heard(_caster):
		_wind.play()
		_howl.play()
	set_physics_process(true)
	if weapon.get_param(&"storm_time") <= 0.0:
		_break_storm()


## The big one is gone and the small ones run out of it.
func _break_storm() -> void:
	if _storm == null:
		return
	var weapon := _storm.weapon
	var from := _storm.at
	var flat := _storm.way
	_storm.look.split()
	_storm = null
	if _is_caster_down():
		return
	var count := roundi(weapon.get_param(&"tornado_count"))
	for i in count:
		var run := Run.new()
		run.way = flat.rotated(Vector3.UP, deg_to_rad(weapon.get_param(&"tornado_angle")) + TAU * i / count)
		run.at = from + run.way * rise_at
		run.time = weapon.get_param(&"tornado_time")
		run.speed = weapon.get_param(&"tornado_speed")
		run.rush = rush
		run.reach = weapon.get_param(&"tornado_radius")
		run.height = weapon.get_param(&"tornado_height")
		run.stun = weapon.get_param(&"launch_stun")
		# Not all of them look at once.
		run.look_in = LOOK_EVERY * i / count
		run.look = _field.raise(run.at, run.way * run.speed)
		_runs.append(run)
	_split.pitch_scale = randf_range(1.15, 1.25)
	if SkillActor.is_heard(_caster):
		_split.play()


## Runs through so many seconds at once, for one that was called up a while ago. Its bursts of sound are past.
func skip(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		var step := minf(left, SKIP_STEP)
		tick(step)
		_field.advance(step)
		left -= step
	for sound: AudioStreamPlayer in [_howl, _split, _boom]:
		sound.stop()


func _is_caster_down() -> bool:
	return not is_instance_valid(_caster) or _caster.get(&"is_dead") == true


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	if _storm != null:
		_storm.age += delta
		if _storm.age >= storm_grip:
			_fling(_storm)
		if _storm.age >= _storm.weapon.get_param(&"storm_time") or _is_caster_down():
			_break_storm()
	var boom := false
	for run in _runs:
		run.age += delta
		if run.age < run.time and not _is_caster_down():
			run.at += run.way * run.speed_now() * delta
			run.look.move(run.at, run.way * run.speed_now())
		else:
			run.look.end()
		if run.look.has_struck():
			run.over = true
			boom = true
			continue
		run.look_in -= delta
		if run.look_in <= 0.0:
			run.look_in += LOOK_EVERY
			_take_hold(run)
		_drag(run, delta)
	if boom:
		_boom.pitch_scale = randf_range(0.96, 1.04)
		if SkillActor.is_heard(_caster):
			_boom.play()
	_runs = _runs.filter(func(run: Run) -> bool: return not run.over)
	if not is_out():
		_quiet += delta / maxf(quiet_time, 0.01)
		_wind.volume_db = _wind_db + linear_to_db(maxf(1.0 - _quiet, 0.001))
		if _quiet >= 1.0:
			_wind.stop()
			set_physics_process(false)


## The big one throws up everybody it reaches, each once, away from its middle.
func _fling(storm: Storm) -> void:
	var weapon := storm.weapon
	var reach := weapon.get_param(&"storm_radius")
	for enemy in _enemies_near(storm.at, reach):
		if storm.flung.has(enemy.get_instance_id()):
			continue
		storm.flung[enemy.get_instance_id()] = true
		var out := enemy.global_position - storm.at
		out.y = 0.0
		var far := out.length()
		# One right in the middle goes the way the commander strikes.
		out = out / far if far > 0.05 else storm.way
		var push := weapon.get_param(&"storm_push") * lerpf(1.0, edge_push, clampf(far / maxf(reach, 0.01), 0.0, 1.0))
		enemy.apply_launch(weapon.get_param(&"storm_height"), weapon.get_param(&"launch_stun"), out * push)


## Enemies a whirlwind drags now. For tests.
func held() -> Array[Enemy]:
	var all: Array[Enemy] = []
	for run in _runs:
		all.append_array(run.caught)
	return all


func _take_hold(run: Run) -> void:
	var taken := held()
	for enemy in _enemies_near(run.at, run.reach):
		if taken.has(enemy):
			continue
		run.caught.append(enemy)
		# One the big one threw is up already.
		if not enemy.is_thrown_up():
			enemy.apply_launch(run.height, run.stun)


## Those a whirlwind at a place can move, within so many metres of it.
func _enemies_near(at: Vector3, radius: float) -> Array[Enemy]:
	var near: Array[Enemy] = []
	var world := get_world_3d()
	# Another player's whirlwinds, shown here, move nobody.
	if world == null or radius <= 0.0 or SkillActor.is_shown_only(_caster):
		return near
	_circle.radius = radius
	_circle.height = hit_height
	for unit in SkillGeometry.damageable(_query.hit(world.direct_space_state, SkillGeometry.standing_transform(at, hit_height))):
		var enemy := unit as Enemy
		if enemy != null and _may_hold(enemy):
			near.append(enemy)
	return near


## enemy may be one that is gone from the field already.
func _may_hold(enemy: Variant) -> bool:
	return is_instance_valid(enemy) and not enemy.is_dead and not enemy.is_boss() and is_instance_valid(_caster) \
			and enemy.in_hazard_room == (_caster.has_method(&"is_in_hazard_room") and _caster.call(&"is_in_hazard_room"))


## Every enemy in it goes round its middle and along with it. Told anew each tick, so the slide never ends in between.
func _drag(run: Run, delta: float) -> void:
	var kept: Array[Enemy] = []
	# What the first tick of a slide of that length covers of it (Enemy eases it out).
	var first := 1.0 - pow(1.0 - minf(delta / HOLD_TIME, 1.0), 2.0)
	for enemy in run.caught:
		if not _may_hold(enemy):
			continue
		var out := enemy.global_position - run.at
		out.y = 0.0
		if out.length() > run.reach + let_go:
			continue
		if out.is_zero_approx():
			out = -run.way * 0.01
		var goal := run.at + out.normalized().rotated(Vector3.UP, deg_to_rad(swirl) * delta) * minf(out.length(), hold_at)
		var step := goal - enemy.global_position
		step.y = 0.0
		step = step.limit_length((run.speed_now() + draw_in) * delta)
		if enemy.net_link != null:
			enemy.net_link.drag(step, run.height, delta)
		else:
			enemy.apply_skill_slide(step / maxf(first, 0.01), HOLD_TIME, true)
		enemy.hold_aloft(run.height, HOLD_TIME)
		kept.append(enemy)
	run.caught = kept


## The big one, before it splits.
class Storm:
	var at := Vector3.ZERO
	var way := Vector3.FORWARD
	var age := 0.0
	var weapon: WeaponData
	var look: TwinTornado
	## Instance ids of those it has thrown.
	var flung: Dictionary[int, bool] = {}


## One small whirlwind on its way.
class Run:
	var at := Vector3.ZERO
	var way := Vector3.FORWARD
	var age := 0.0
	var time := 0.0
	var speed := 0.0
	var rush := 0.0
	var reach := 0.0
	var height := 0.0
	var stun := 0.0
	var look_in := 0.0
	var over := false
	var look: TwinTornado
	var caught: Array[Enemy] = []


	func speed_now() -> float:
		return speed * lerpf(1.0 + rush, 1.0 - rush, minf(age / time, 1.0)) if age < time else 0.0
