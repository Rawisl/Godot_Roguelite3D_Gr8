class_name SwordTornadoes
extends Node3D
## The whirlwinds the last blow of the twin blades calls up. They rise round the commander and run off along the arms
## of an X, turned with the way the commander faces, fast at first and slower at the end, and drag along every enemy
## they reach until they break up. They do no damage of their own: the blow itself hits what it always did. Enemies no
## skill can push (bosses, units immune to knockback) stay where they are, and walls hold the ones that are dragged.
## What one looks like is TwinTornado; the sounds here are for all of them together, however many there are.
## The numbers are WeaponData params: tornado_count, tornado_time (seconds they run), tornado_speed (metres a second on
## average), tornado_radius (metres from its middle it takes hold of an enemy) and tornado_angle (degrees between the
## way the commander faces and the first of them: 45 is an X, 0 a cross).

const TORNADO := preload("res://art/vfx/twin_blades/twin_tornado.tscn")
## Seconds the slide of a dragged enemy is told ahead: longer than a frame, so it never takes a step of its own.
const HOLD_TIME := 0.12
## Seconds between two looks for more enemies.
const LOOK_EVERY := 0.06

## Metres from the commander they rise.
@export var rise_at := 0.9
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

var _runs: Array[Run] = []
var _looks: Array[TwinTornado] = []
var _circle := CylinderShape3D.new()
var _query: HitboxQuery
var _caster: Node3D
var _wind_db := 0.0
var _quiet := 1.0

@onready var _wind := $Wind as AudioStreamPlayer
@onready var _howl := $Howl as AudioStreamPlayer
@onready var _boom := $Boom as AudioStreamPlayer


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_query = SkillGeometry.make_query(_circle, &"sword_tornadoes")
	_wind_db = _wind.volume_db
	set_physics_process(false)


func is_out() -> bool:
	return not _runs.is_empty()


## Calls them up round a place on the ground; way is the way the commander faces.
func call_up(from: Vector3, way: Vector3, weapon: WeaponData, caster: Node3D) -> void:
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	var count := roundi(weapon.get_param(&"tornado_count"))
	var time := weapon.get_param(&"tornado_time")
	if flat.is_zero_approx() or count <= 0 or time <= 0.0:
		return
	_caster = caster
	for i in count:
		var run := Run.new()
		run.way = flat.rotated(Vector3.UP, deg_to_rad(weapon.get_param(&"tornado_angle")) + TAU * i / count)
		run.at = from + run.way * rise_at
		run.time = time
		run.speed = weapon.get_param(&"tornado_speed")
		run.rush = rush
		run.reach = weapon.get_param(&"tornado_radius")
		# Not all of them look at once.
		run.look_in = LOOK_EVERY * i / count
		run.look = _free_look()
		run.look.rise(run.at, run.way * run.speed)
		_runs.append(run)
	_quiet = 0.0
	_wind.volume_db = _wind_db
	_wind.pitch_scale = randf_range(0.95, 1.05)
	_wind.play()
	_howl.pitch_scale = randf_range(0.9, 1.1)
	_howl.play()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	var boom := false
	for run in _runs:
		run.age += delta
		if run.age < run.time and not (is_instance_valid(_caster) and _caster.get(&"is_dead") == true):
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
		_boom.play()
	_runs = _runs.filter(func(run: Run) -> bool: return not run.over)
	if _runs.is_empty():
		_quiet += delta / maxf(quiet_time, 0.01)
		_wind.volume_db = _wind_db + linear_to_db(maxf(1.0 - _quiet, 0.001))
		if _quiet >= 1.0:
			_wind.stop()
			set_physics_process(false)


## Enemies a whirlwind drags now. For tests.
func held() -> Array[Enemy]:
	var all: Array[Enemy] = []
	for run in _runs:
		all.append_array(run.caught)
	return all


func _take_hold(run: Run) -> void:
	var world := get_world_3d()
	if world == null or run.reach <= 0.0:
		return
	_circle.radius = run.reach
	_circle.height = hit_height
	var taken := held()
	for unit in SkillGeometry.damageable(_query.hit(world.direct_space_state, SkillGeometry.standing_transform(run.at, hit_height))):
		var enemy := unit as Enemy
		if enemy != null and not taken.has(enemy) and _may_hold(enemy):
			run.caught.append(enemy)


func _may_hold(enemy: Enemy) -> bool:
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
		enemy.apply_skill_slide(step / maxf(first, 0.01), HOLD_TIME, true)
		kept.append(enemy)
	run.caught = kept


func _free_look() -> TwinTornado:
	for look in _looks:
		if look.is_free():
			return look
	var made := TORNADO.instantiate() as TwinTornado
	add_child(made)
	_looks.append(made)
	return made


## One whirlwind on its way.
class Run:
	var at := Vector3.ZERO
	var way := Vector3.FORWARD
	var age := 0.0
	var time := 0.0
	var speed := 0.0
	var rush := 0.0
	var reach := 0.0
	var look_in := 0.0
	var over := false
	var look: TwinTornado
	var caught: Array[Enemy] = []


	func speed_now() -> float:
		return speed * lerpf(1.0 + rush, 1.0 - rush, minf(age / time, 1.0)) if age < time else 0.0
