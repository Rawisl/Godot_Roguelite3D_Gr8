class_name DeathSeal
extends Node3D
## The seal of death on the commander: it goes along, counts down over its head and then goes off, wherever the
## commander has run to. Enough demons slain near the commander, or enough hits of the commander on the boss, break it.
## Its signs are written one by one in running blood; with every number of the count it draws in, turns faster and burns
## brighter, and in its last moment everything on it is sucked into the middle before it goes off.

const HEIGHT := 3.0
const RITE_RING := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/drain_ring.tscn")
## Game seconds before it goes off that it collapses.
const COLLAPSE := 0.34
## Metres over the ground of the burst.
const BURST_HEIGHT := 0.9

## How wide it is at the last number, of its width at the first, and how fast it draws in.
@export_range(0.1, 1.0) var last_width: float = 0.5
@export var draw_in_speed: float = 1.2
## How much bigger a new number comes up.
@export var number_kick: float = 0.4
## Turns a second at the first number and at the last.
@export var turn_speed := Vector2(0.05, 0.55)

var kills_left := 0
var hits_left := 0

var _priest: SacrificeHierophant
var _prey: Node3D
var _move: DemonBossMove
var _left := 0.0
## The demons near the commander a moment ago: the ones whose death counts.
var _near: Array[Enemy] = []
var _width := 1.0
var _kick := 0.0
var _age := 0.0
var _collapsing := false

@onready var _count := %Count as Label3D
@onready var _circle := %Circle as MeshInstance3D


func lay(priest: SacrificeHierophant, prey: Node3D, m: DemonBossMove) -> void:
	CoopMode.repeat(self, &"lay", [priest, prey, m])
	_priest = priest
	_prey = prey
	_move = m
	_left = m.windup + m.duration
	kills_left = priest.own().seal_kills
	hits_left = priest.own().seal_hits
	_near = priest.rites.demons_near(priest.own().seal_reach)
	_show(0.0)


func _physics_process(delta: float) -> void:
	if _move == null or is_queued_for_deletion():
		return
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	# Behind the barrier, or down, the commander is out of its reach.
	var is_copy := CoopMode.is_client()
	if not is_instance_valid(_priest) or not is_instance_valid(_prey) or (not is_copy and _priest.hero() != _prey):
		queue_free()
		return
	if is_copy:
		_show(delta)
		return
	_count_dead()
	if kills_left <= 0:
		come_apart()
		return
	_show(delta)
	if _left <= 0.0:
		go_off()


## Only what the commander or a tower slew counts, not what the priest itself used up.
func _count_dead() -> void:
	for unit: Variant in _near:
		if is_instance_valid(unit) and (unit as Enemy).is_dead and (unit as Enemy).killer_source != &"OTHER":
			kills_left -= 1
	_near = _priest.rites.demons_near(_priest.own().seal_reach)


## A hit of the commander on the boss.
func count_hit() -> void:
	hits_left -= 1
	if hits_left <= 0 and not is_queued_for_deletion():
		come_apart()


func come_apart() -> void:
	CoopMode.repeat(self, &"come_apart", [])
	_priest.sound(&"seal_break", global_position)
	_priest.feel(&"seal_broken", true, global_position)
	BloodSpray.throw(get_parent(), BloodSpray.Kind.DROP, global_position + Vector3.UP * 0.3, Vector3.UP, 14, _priest.look_of_fx(), 5.0, 80.0, _move.size * 0.5)
	var pieces := RITE_RING.instantiate() as MeshInstance3D
	pieces.name = "BrokenSeal"
	pieces.material_override = _circle.material_override
	get_parent().add_child(pieces)
	pieces.global_position = global_position
	pieces.call(&"shatter", _move.size * _width)
	queue_free()


func go_off() -> void:
	CoopMode.repeat(self, &"go_off", [])
	var bled := _priest.blast_hero(_prey, _move, 1.0)
	var at := _prey.global_position * Vector3(1.0, 0.0, 1.0)
	var look := _priest.look_of_fx()
	var world := get_parent()
	# Three rings, none like the other: quick and low, then with teeth, then only what hangs in the air.
	BloodWave.run(world, at, BloodWave.Kind.THIN, _move.size * 1.1, 0.3, look)
	BloodWave.run(world, at, BloodWave.Kind.SURGE, _move.size * 0.9, 0.42, look, 0.05, false, 0.8)
	BloodWave.run(world, at, BloodWave.Kind.THORN, _move.size, 0.45, look, 0.09)
	BloodWave.run(world, at, BloodWave.Kind.MIST, _move.size * 1.2, 0.8, look, 0.2)
	BloodSpikes.crown(world, at, _move.size * 0.6, look, 1.35, 11)
	BloodSplash.burst(world, at + Vector3.UP * BURST_HEIGHT, _move.size * 1.1, look, 0.65)
	for i in 4:
		BloodSplash.crown(world, at + Vector3.BACK.rotated(Vector3.UP, TAU * i / 4.0 + 0.4) * _move.size * 0.45, _move.size * randf_range(0.6, 0.95), look, 0.7)
	BloodSpray.throw(world, BloodSpray.Kind.MIST, at + Vector3.UP * 0.8, Vector3.UP, 7, look, 2.6, 85.0, 0.8)
	AbyssFlash.light(world, at + Vector3.UP * 1.8, look, 12.0, 5.0, 0.45)
	BloodSpray.throw(world, BloodSpray.Kind.CLOT, at + Vector3.UP * BURST_HEIGHT, Vector3.UP, 18, look, 9.0, 80.0, 0.3)
	BloodSpray.throw(world, BloodSpray.Kind.DROP, at + Vector3.UP * BURST_HEIGHT, Vector3.UP, 16, look, 7.0, 70.0, 0.3)
	BloodPuddle.lay(world, at, _move.size * 0.7, look, 2.4)
	_priest.sound(&"seal_burst", at)
	_priest.feel(_move.id, bled, at)
	queue_free()


func _show(delta: float) -> void:
	_age += delta
	global_position = _prey.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.08
	var number := ceili(clampf(_left, 0.1, _move.duration))
	if _count.text != str(number):
		_count.text = str(number)
		_kick = 1.0
		# Lower and closer together: a second knock is added near the end.
		_priest.sound(&"seal_tick", global_position, lerpf(1.0, 0.72, 1.0 - number / maxf(_move.duration, 1.0)), 6.0 - minf(number, 6.0))
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	_count.position.y = HEIGHT
	_count.scale = Vector3.ONE * (1.0 + number_kick * _kick)
	var done := 1.0 - (number - 1.0) / maxf(_move.duration - 1.0, 1.0)
	_width = move_toward(_width, lerpf(1.0, last_width, done), delta * draw_in_speed)
	var pulled := clampf(1.0 - _left / COLLAPSE, 0.0, 1.0)
	if pulled > 0.0 and not _collapsing:
		_collapsing = true
		_priest.sound(&"seal_collapse", global_position)
		_priest.feel(&"seal_collapse", false, global_position)
		BloodSpray.gather(get_parent(), BloodSpray.Kind.DROP, global_position + Vector3.UP * 0.5, _move.size, COLLAPSE * 1.4, 16, _priest.look_of_fx(), true)
	var wide := _move.size * 2.0 * _width * lerpf(1.0, 0.55, pulled * pulled)
	_circle.scale = Vector3(wide, 1.0, wide)
	_circle.rotate_y(TAU * delta * lerpf(turn_speed.x, turn_speed.y, done * done))
	_count.visible = pulled < 0.6
	ShaderParams.set_param(_circle, &"pulled", pulled)
	ShaderParams.set_param(_circle, &"beat", _kick)
	ShaderParams.set_param(_circle, &"drawn", clampf(_age / maxf(_move.windup * 0.7, 0.01), 0.0, 1.0))
	ShaderParams.set_param(_circle, &"lit", clampf(_age / maxf(_move.windup, 0.01), 0.0, 1.0))
	ShaderParams.set_param(_circle, &"glow", done)
	ShaderParams.set_param(_circle, &"flow", _age * 0.6)
