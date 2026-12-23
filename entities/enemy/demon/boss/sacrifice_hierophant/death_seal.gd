class_name DeathSeal
extends Node3D
## The seal of death on the commander: it goes along, counts down over its head and then goes off, wherever the
## commander has run to. Enough demons slain near the commander, or enough hits of the commander on the boss, break it.
## Its signs light one by one; with every number of the count it draws in and burns brighter.

const HEIGHT := 3.0
const RITE_RING := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/drain_ring.tscn")
const BloodBloom := preload("res://entities/enemy/demon/boss/sacrifice_hierophant/blood_bloom.gd")

## How wide it is at the last number, of its width at the first, and how fast it draws in.
@export_range(0.1, 1.0) var last_width: float = 0.5
@export var draw_in_speed: float = 1.2
## How much bigger a new number comes up.
@export var number_kick: float = 0.4
@export var waves: int = 3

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

@onready var _count := %Count as Label3D
@onready var _circle := %Circle as MeshInstance3D


func lay(priest: SacrificeHierophant, prey: Node3D, m: DemonBossMove) -> void:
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
	if not is_instance_valid(_priest) or not is_instance_valid(_prey) or _priest.hero() != _prey:
		queue_free()
		return
	_count_dead()
	if kills_left <= 0:
		_break()
		return
	_show(delta)
	if _left <= 0.0:
		_go_off()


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
		_break()


func _break() -> void:
	EventBus.sfx_requested.emit(&"heal_start", global_position, -1)
	var pieces := RITE_RING.instantiate() as MeshInstance3D
	pieces.name = "BrokenSeal"
	pieces.material_override = _circle.material_override
	get_parent().add_child(pieces)
	pieces.global_position = global_position
	pieces.call(&"shatter", _move.size * _width)
	queue_free()


func _go_off() -> void:
	_priest.blast_hero(_prey, _move, 1.0)
	var at := _prey.global_position * Vector3(1.0, 0.0, 1.0)
	_priest.throw_up(DemonArea.circle(at, _move.size), _move.strength)
	var rings := BloodBloom.waves(_move.size, waves, _priest.look_of_fx())
	get_parent().add_child(rings)
	rings.global_position = at + Vector3.UP * 0.12
	EventBus.sfx_requested.emit(&"enemy_siege", _priest.global_position, -1)
	_priest.shake_by(_move)
	queue_free()


func _show(delta: float) -> void:
	_age += delta
	global_position = _prey.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.08
	var number := ceili(clampf(_left, 0.1, _move.duration))
	if _count.text != str(number):
		_count.text = str(number)
		_kick = 1.0
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	_count.position.y = HEIGHT
	_count.scale = Vector3.ONE * (1.0 + number_kick * _kick)
	var done := 1.0 - (number - 1.0) / maxf(_move.duration - 1.0, 1.0)
	_width = move_toward(_width, lerpf(1.0, last_width, done), delta * draw_in_speed)
	_circle.scale = Vector3(_move.size * 2.0 * _width, 1.0, _move.size * 2.0 * _width)
	ShaderParams.set_param(_circle, &"lit", clampf(1.0 - _left / (_move.windup + _move.duration), 0.0, 1.0))
	ShaderParams.set_param(_circle, &"glow", done)
	ShaderParams.set_param(_circle, &"flow", _age * 0.6)
