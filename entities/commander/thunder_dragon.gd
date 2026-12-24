class_name ThunderDragon
extends Node3D
## The dragon of lightning the lightning sword's last blow lets loose, a head that hunts by itself. It goes for one
## enemy after another, straight through them, gathering speed all the way there: the further off the enemy was,
## the further it slides on behind it before it can come round. Every enemy it touches on its way takes a share of
## its full health, bosses a smaller one, whatever armour they wear, and takes it again each time the dragon
## comes back through it. It does not push or stagger. There is only ever one of them: call_out() does nothing
## while it is out. What it looks and sounds like is ThunderDragonLook.
## The numbers are WeaponData params: dragon_time (seconds it stays), dragon_damage_pct and dragon_boss_damage_pct
## (share of the full health a pass takes) and dragon_range (metres from the commander it hunts within).

enum Phase { GONE, CHASE, SLIDE, LEAVE }

@export_group("Flight")
## Metres a second as it leaves the sword, as it comes round, and at the very most.
@export var call_speed := 11.0
@export var turn_speed := 7.0
@export var top_speed := 30.0
## Metres a second it gains in a second on its way to an enemy.
@export var speed_gain := 24.0
## Degrees a second it comes round at turn_speed; the faster it flies the wider it turns.
@export var turn_rate := 420.0
## Metres it slides on behind an enemy: the least, the share of the way it came, and the most.
@export var least_slide := 1.6
@export var slide_share := 0.85
@export var longest_slide := 11.0
## It would rather go for an enemy at least this far off than circle in the middle of a crowd.
@export var least_run := 3.0
## Metres its middle flies above the ground, and round the commander while there is nobody to hunt.
@export var hover := 1.25
@export var idle_circle := 3.4
@export_group("Bite")
@export var bite_radius := 1.2
@export var bite_height := 3.2
## Seconds an enemy must be out of its way before it can be hurt again.
@export var apart_time := 0.12
@export_group("")
@export var leave_time := 0.4

var _phase := Phase.GONE
var _caster: Node3D
var _left := 0.0
var _share := 0.0
var _boss_share := 0.0
var _range := 0.0
var _heading := Vector3.FORWARD
var _speed := 0.0
var _target: Enemy
## Where the way to the target began.
var _run_from := Vector3.ZERO
var _slide_left := 0.0
var _brake := 0.0
## Instance id of an enemy it is touching -> seconds since it last did.
var _touching: Dictionary[int, float] = {}
var _circle := CylinderShape3D.new()
var _query: HitboxQuery

@onready var _look := $Look as ThunderDragonLook


func _ready() -> void:
	top_level = true
	_query = SkillGeometry.make_query(_circle, &"thunder_dragon")
	set_physics_process(false)


func is_out() -> bool:
	return _phase != Phase.GONE


## Lets the dragon loose from a point along way. False while one is still out.
func call_out(from: Vector3, way: Vector3, weapon: WeaponData, caster: Node3D) -> bool:
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	_left = weapon.get_param(&"dragon_time")
	if is_out() or flat.is_zero_approx() or _left <= 0.0:
		return false
	_caster = caster
	_share = weapon.get_param(&"dragon_damage_pct")
	_boss_share = weapon.get_param(&"dragon_boss_damage_pct")
	_range = weapon.get_param(&"dragon_range")
	_heading = flat
	_speed = call_speed
	_touching.clear()
	global_position = Vector3(from.x, caster.global_position.y + hover * 0.5, from.z)
	_begin_run(null)
	_look.appear(_heading)
	set_physics_process(true)
	return true


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	if _phase == Phase.GONE:
		return
	_left -= delta
	if _phase == Phase.LEAVE:
		global_position += _heading * _speed * delta
		if _left <= 0.0:
			_phase = Phase.GONE
			set_physics_process(false)
			_look.vanish()
		return
	if _left <= 0.0 or not is_instance_valid(_caster) or _caster.get(&"is_dead") == true:
		_phase = Phase.LEAVE
		_left = leave_time
		_look.leave(leave_time)
		return
	if _phase == Phase.CHASE:
		_chase(delta)
	else:
		_slide(delta)
	var ground := _target.global_position.y if _is_prey(_target) else _caster.global_position.y
	global_position.y = lerpf(global_position.y, ground + hover, 1.0 - exp(-7.0 * delta))
	_bite(delta)
	_look.fly(_heading, _speed, _turning_to(), _gap_to_target())


#region Flight
func _begin_run(last: Enemy) -> void:
	_phase = Phase.CHASE
	_run_from = global_position
	_target = _pick_target(last)


func _chase(delta: float) -> void:
	if not _is_prey(_target):
		_target = _pick_target(null)
	var goal := _goal()
	var to := _flat(goal - global_position)
	var off := _heading.signed_angle_to(to, Vector3.UP) if not to.is_zero_approx() else 0.0
	var most := deg_to_rad(turn_rate) * minf(turn_speed / maxf(_speed, 0.1), 1.0) * delta
	_heading = _heading.rotated(Vector3.UP, clampf(off, -most, most)).normalized()
	var straight := absf(off) < deg_to_rad(40.0) and _target != null
	_speed = move_toward(_speed, top_speed if straight else turn_speed, speed_gain * delta)
	global_position += _heading * _speed * delta
	if _target == null:
		_run_from = global_position
		return
	var left := _flat(goal - global_position)
	if left.dot(_heading) <= 0.0 and left.length() <= bite_radius + _speed * delta:
		_begin_slide()


## Behind the enemy: it can only slow down, over a way as long as the way it came asks for.
func _begin_slide() -> void:
	_phase = Phase.SLIDE
	_slide_left = slide_length(_flat(global_position - _run_from).length())
	_brake = maxf(_speed * _speed - turn_speed * turn_speed, 0.0) / (2.0 * _slide_left)


## Metres it slides on after a run of that many metres.
func slide_length(run: float) -> float:
	return minf(least_slide + run * slide_share, longest_slide)


func _slide(delta: float) -> void:
	_speed = maxf(_speed - _brake * delta, turn_speed)
	var step := minf(_speed * delta, _slide_left)
	global_position += _heading * step
	_slide_left -= step
	if _slide_left <= 0.0:
		_begin_run(_target)


## Where it is going: the enemy, or round the commander while there is none.
func _goal() -> Vector3:
	if _target != null:
		return _target.get_flat_hit_point(global_position) if _target.is_boss() else _target.global_position
	var out := _flat(global_position - _caster.global_position)
	if out.is_zero_approx():
		out = _heading
	return _caster.global_position + out.normalized().rotated(Vector3.UP, 0.9) * idle_circle


## The way its face turns: to the enemy it goes for next, even while it still slides the other way.
func _turning_to() -> Vector3:
	if _phase != Phase.SLIDE:
		return _heading
	var next := _pick_target(_target)
	return _flat(next.global_position - global_position).normalized() if next != null else _heading


func _gap_to_target() -> float:
	return _flat(_target.global_position - global_position).length() if _phase == Phase.CHASE and _is_prey(_target) else INF


## The nearest enemy that leaves it a run of least_run, else the one furthest off; not the one it just came
## through as long as there is another.
func _pick_target(last: Enemy) -> Enemy:
	var best: Enemy = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if not _is_prey(enemy) or _flat(enemy.global_position - _caster.global_position).length() > _range:
			continue
		var gap := _flat(enemy.global_position - global_position).length()
		var score := gap if gap >= least_run else 1000.0 - gap
		if enemy == last:
			score += 10000.0
		if score < best_score:
			best_score = score
			best = enemy
	return best


func _is_prey(enemy: Enemy) -> bool:
	return is_instance_valid(enemy) and not enemy.is_dead and enemy.can_be_targeted() \
			and enemy.in_hazard_room == (_caster.has_method(&"is_in_hazard_room") and _caster.call(&"is_in_hazard_room"))


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)
#endregion


#region Bite
func _bite(delta: float) -> void:
	for id: int in _touching.keys():
		_touching[id] += delta
	var world := get_world_3d()
	if world == null:
		return
	_circle.radius = bite_radius
	_circle.height = bite_height
	var foot := global_position - Vector3.UP * hover
	for node in SkillGeometry.damageable(_query.hit(world.direct_space_state, SkillGeometry.standing_transform(foot, bite_height))):
		var enemy := node as Enemy
		if enemy == null:
			continue
		var id := enemy.get_instance_id()
		var came_through := not _touching.has(id)
		_touching[id] = 0.0
		if came_through:
			_shock(enemy)
	for id: int in _touching.keys():
		if _touching[id] > apart_time:
			_touching.erase(id)


func _shock(enemy: Enemy) -> void:
	var share := _boss_share if enemy.is_boss() else _share
	var info := DamageInfo.true_damage(maxi(1, roundi(enemy.health.max_hp * share)), _caster)
	info.is_weapon_effect = true
	info.is_area = true
	enemy.take_damage(info)
	_look.bite(enemy.global_position + Vector3.UP * hover, _heading)
#endregion
