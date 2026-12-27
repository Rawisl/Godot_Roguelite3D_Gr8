class_name CrowdTicks
extends Node
## Shares the thinking of a crowd out over the physics ticks. Choosing a target, finding the way and moving is most
## of what a tick with 70 units costs, and a machine that falls behind runs several ticks in one frame. While at
## least min_units enemies are up, a regular unit that only walks or waits thinks every other tick, half of them in
## one tick and half in the next. In the tick between it keeps going the way it went, and the tick after that covers
## the time of both, so its speed and its clocks are the same as ever.
## Who thinks every tick: bosses, units near a commander, and whoever is in the middle of something
## (Enemy.can_rest_tick): a swing, a skill, a push, a stun, a charge.
## A level without this node, or with fewer units, runs as if it were not there.

## Enemies in the level from which on they take turns.
@export var min_units := 24
## Metres around a commander in which every unit thinks every tick.
@export var near_hero := 3.0

var _is_crowd := false
var _odd := 0
## The half of the crowd the next unit joins.
var _next_half := 0
var _heroes: Array[Vector3] = []


func _init() -> void:
	# Before the units of the same tick.
	process_physics_priority = -100


func _enter_tree() -> void:
	Enemy.crowd_ticks = self


func _exit_tree() -> void:
	if Enemy.crowd_ticks == self:
		Enemy.crowd_ticks = null


func _physics_process(_delta: float) -> void:
	_odd = Engine.get_physics_frames() & 1
	_is_crowd = get_tree().get_node_count_in_group(&"enemy") >= min_units
	_heroes.clear()
	for hero in get_tree().get_nodes_in_group(&"commander"):
		if hero is Node3D:
			_heroes.append((hero as Node3D).global_position)


## True when unit may let this tick pass. It never asks twice in a row (Enemy._physics_process).
func lets_rest(unit: Enemy) -> bool:
	if not _is_crowd:
		return false
	if unit.crowd_half < 0:
		unit.crowd_half = _next_half
		_next_half = 1 - _next_half
	if unit.crowd_half != _odd or not unit.can_rest_tick():
		return false
	var at := unit.global_position
	for hero in _heroes:
		if at.distance_squared_to(hero) <= near_hero * near_hero:
			return false
	return true
