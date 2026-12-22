class_name DeathSeal
extends Node3D
## The seal of death on the commander: it goes along, counts down over its head and then goes off, wherever the
## commander has run to. Enough demons slain near the commander, or enough hits of the commander on the boss, break it.

const HEIGHT := 3.0

var kills_left := 0
var hits_left := 0

var _priest: SacrificeHierophant
var _prey: Node3D
var _move: DemonBossMove
var _left := 0.0
## The demons near the commander a moment ago: the ones whose death counts.
var _near: Array[Enemy] = []

@onready var _count := %Count as Label3D
@onready var _rim := %Rim as Node3D
@onready var _fill := %Fill as Node3D


func lay(priest: SacrificeHierophant, prey: Node3D, m: DemonBossMove) -> void:
	_priest = priest
	_prey = prey
	_move = m
	_left = m.windup + m.duration
	kills_left = priest.own().seal_kills
	hits_left = priest.own().seal_hits
	_rim.scale = Vector3(m.size * 2.0, 1.0, m.size * 2.0)
	_near = priest.rites.demons_near(priest.own().seal_reach)
	_show()


func _physics_process(delta: float) -> void:
	if _move == null or is_queued_for_deletion():
		return
	_left -= delta * TimeManager.arena_scale_for(self)
	# Behind the barrier, or down, the commander is out of its reach.
	if not is_instance_valid(_priest) or not is_instance_valid(_prey) or _priest.hero() != _prey:
		queue_free()
		return
	_count_dead()
	if kills_left <= 0:
		_break()
		return
	_show()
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
	queue_free()


func _go_off() -> void:
	_priest.blast_hero(_prey, _move, 1.0)
	_priest.burst(DemonArea.circle(_prey.global_position * Vector3(1.0, 0.0, 1.0), _move.size))
	_priest._sound_blow()
	queue_free()


func _show() -> void:
	global_position = _prey.global_position * Vector3(1.0, 0.0, 1.0) + Vector3.UP * 0.08
	_count.position.y = HEIGHT
	_count.text = str(ceili(clampf(_left, 0.1, _move.duration)))
	var width := _move.size * 2.0 * clampf(1.0 - _left / (_move.windup + _move.duration), 0.05, 1.0)
	_fill.scale = Vector3(width, 1.0, width)
