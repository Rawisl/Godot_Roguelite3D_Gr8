class_name DemonEliteMove
extends RefCounted
## The one move only the elite of a kind has, over the ones every demon of that kind has. The unit ticks it; its numbers
## are the Elite group of DemonData. While it runs the unit stands and does nothing else; what it leaves behind goes on
## in _linger(). A stagger, a stun or death cuts it short, and it is back sooner then.
## No more than MOST_AT_ONCE elites are in the middle of one.

const GROUP := &"demon_elite_move"
const MOST_AT_ONCE := 2
## Share of the rest a move that was cut short still costs.
const CUT_REST_SHARE := 0.5
## Game seconds between two looks at whether it can begin.
const LOOK_INTERVAL := 0.2

var unit: DemonEnemy
var running := false
## Game seconds since it began.
var age := 0.0
var rest_left := 0.0
var _look_left := 0.0


func setup(owner_unit: DemonEnemy) -> void:
	unit = owner_unit
	rest_left = data().elite_first


func data() -> DemonData:
	return unit.demon()


## Does this tick. True while the unit has to stand for it. can_begin: nothing else keeps the unit busy.
func tick(delta: float, can_begin: bool) -> bool:
	_linger(delta)
	if running:
		age += delta
		_run(delta)
		return true
	rest_left = maxf(0.0, rest_left - delta)
	if rest_left > 0.0 or not can_begin:
		return false
	_look_left -= delta
	if _look_left > 0.0:
		return false
	_look_left = LOOK_INTERVAL
	if unit.get_tree().get_nodes_in_group(GROUP).size() >= MOST_AT_ONCE or not _wants():
		return false
	begin()
	return true


func begin() -> void:
	running = true
	age = 0.0
	unit.add_to_group(GROUP)
	_begin()


func finish(rest: float = data().elite_rest) -> void:
	running = false
	rest_left = rest
	if unit.is_in_group(GROUP):
		unit.remove_from_group(GROUP)


## The unit was staggered or stunned, or died.
func cut() -> void:
	if not running:
		return
	finish(data().elite_rest * CUT_REST_SHARE)
	_cut()


## Whether there is something to use it on now. Override.
func _wants() -> bool:
	return false


func _begin() -> void:
	pass


func _run(_delta: float) -> void:
	finish()


## Takes back what a move cut short had shown. Override.
func _cut() -> void:
	pass


## What goes on whether it runs or not. Override.
func _linger(_delta: float) -> void:
	pass


## The unit is gone for good. Override.
func end() -> void:
	pass


#region Help for the moves
func hero() -> Node3D:
	return unit._get_valid_commander()


## The commander when it is within reach metres with nothing between, else null.
func hero_within(reach: float) -> Node3D:
	var who := hero()
	return who if who != null and unit._flat_distance_to(who) <= reach and unit._has_clear_way(who.global_position) else null


func hit(share: float) -> DemonStrike:
	return DemonStrike.new(unit, maxi(1, roundi(unit.hit_damage() * share)))


func face(point: Vector3) -> Vector3:
	var way := (point - unit.global_position) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length_squared() > 0.001 else unit._facing()
	unit.rotation.y = atan2(way.x, way.z)
	return way


## Puts something of its own on the field, flat on the ground.
func put_down(scene_path: String, at: Vector3) -> Node3D:
	var thing := (load(scene_path) as PackedScene).instantiate() as Node3D
	thing.position = at * Vector3(1.0, 0.0, 1.0)
	unit.get_parent().add_child(thing)
	return thing


func feet() -> Vector3:
	return unit.global_position * Vector3(1.0, 0.0, 1.0)
#endregion
