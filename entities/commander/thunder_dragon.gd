class_name ThunderDragon
extends Node3D
## The dragon of lightning the lightning sword's last blow lets loose, which hunts by itself. It goes for one
## enemy after another, straight through them, gathering speed all the way there: the further off the enemy was,
## the further it slides on behind it before it comes round, always in a wide bow, the wider the faster it is.
## An enemy it touches, with its head or with its body, gets a column of lightning on it that hurts everybody round
## there (ThunderBolts), bosses the same. The next one comes once the enemy was out of the dragon and is touched
## again, or when it has been inside it for so long (bolt_again). The dragon itself does not hurt, push or stagger.
## As long as it flies it also sends out a shock wave as wide as it is long, again and again (ThunderShock).
## Each commander has one of their own and never more than that one, whoever else has theirs out. Once it is gone the
## sword has to rest: call_out() does nothing before.
## What it looks and sounds like is ThunderDragonLook, the way its body lies DragonSpine.
## The numbers are WeaponData params: dragon_time (seconds it stays), dragon_cooldown (seconds from its end to the
## next one), dragon_range (metres from the commander it hunts within), bolt_radius (metres round its foot a column
## hurts), bolt_damage_pct (its damage as a share of a swing's), bolt_again (seconds) and those of the ThunderShock.

enum Phase { GONE, CHASE, SLIDE, LEAVE }

@export_group("Flight")
## Metres a second as it leaves the sword, as it comes round, and at the very most.
@export var call_speed := 10.0
@export var turn_speed := 8.5
@export var top_speed := 21.0
## Metres a second it gains in a second on its way to an enemy.
@export var speed_gain := 17.0
## Radius of the tightest bow it flies, at turn_speed, and how fast it goes into one: radians a second, every second.
@export var turn_circle := 2.5
@export var turn_gain := 11.0
## Degrees it leans into its tightest bow.
@export var lean := 38.0
## Metres it slides on behind an enemy: the least, the share of the way it came, and the most.
@export var least_slide := 1.4
@export var slide_share := 0.55
@export var longest_slide := 8.0
## Metres its middle flies above the ground, how much higher in its tightest bow, and round the commander while there is nobody to hunt.
@export var hover := 1.25
@export var climb := 0.55
@export var idle_circle := 4.2
@export_group("Touch")
## Metres from the middle of the head, and from the line the body lies along, an enemy's hurt box is touched, and
## metres behind the head the body ends.
@export var head_radius := 1.0
@export var body_radius := 0.6
@export var body_to := 17.2
## Seconds an enemy must be out of it before touching it again counts anew.
@export var apart_time := 0.12
@export_group("")
@export var leave_time := 0.7
@export var leave_climb := 5.0

## Seconds between two looks at who touches it, and metres between two places of it they are measured to.
const TOUCH_STEP := 0.05
const TOUCH_GAP := 0.6
## Places of the body its middle is worked out from.
const SHOCK_PLACES := 9

## The way it flew, which its body lies along.
var spine := DragonSpine.new()

var _phase := Phase.GONE
var _caster: Node3D
var _left := 0.0
## Seconds until the sword can let another one loose.
var _rest := 0.0
var _rest_time := 0.0
var _range := 0.0
var _bolt_radius := 0.0
var _bolt_share := 0.0
var _again := 1.0
var _weapon: WeaponData
var _next_shock := 0.0
var _damage_type := Enums.DamageType.MAGIC
var _heading := Vector3.FORWARD
var _speed := 0.0
## Radians a second it turns by now, above 0 to its left.
var _turning := 0.0
var _target: Enemy
## Where the way to the target began.
var _run_from := Vector3.ZERO
var _slide_left := 0.0
## Height of the ground it flies over.
var _ground := 0.0
var _brake := 0.0
## Instance id of an enemy that is in it -> how long.
var _touched: Dictionary[int, Touch] = {}
var _touch_wait := 0.0

@onready var _look := $Look as ThunderDragonLook
@onready var _bolts := $Bolts as ThunderBolts
@onready var _shock := $Shock as ThunderShock


class Touch:
	## Seconds since the last column on it, and since it was last in the dragon.
	var held := 0.0
	var apart := 0.0


func _ready() -> void:
	top_level = true
	set_physics_process(false)


## Metres its middle flies above the ground now.
func above_ground() -> float:
	return global_position.y - _ground


func is_out() -> bool:
	return _phase != Phase.GONE


## Seconds until the sword can let the next one loose, 0 when it can.
func rest_left() -> float:
	return maxf(_rest, 0.0)


## Lets the dragon loose from a point along way. False while one is still out or the sword rests after it.
func call_out(from: Vector3, way: Vector3, weapon: WeaponData, caster: Node3D) -> bool:
	var flat := _flat(way).normalized()
	var time := weapon.get_param(&"dragon_time")
	if is_out() or _rest > 0.0 or flat.is_zero_approx() or time <= 0.0:
		return false
	_left = time
	_rest_time = weapon.get_param(&"dragon_cooldown")
	_caster = caster
	_range = weapon.get_param(&"dragon_range")
	_bolt_radius = weapon.get_param(&"bolt_radius")
	_bolt_share = weapon.get_param(&"bolt_damage_pct")
	_again = weapon.get_param(&"bolt_again", 1.0)
	_damage_type = weapon.damage_type
	_weapon = weapon
	_next_shock = weapon.get_param(&"shock_every")
	_heading = flat
	_speed = call_speed
	_turning = 0.0
	_touched.clear()
	_touch_wait = 0.0
	_ground = caster.global_position.y
	global_position = Vector3(from.x, _ground + hover * 0.5, from.z)
	spine.begin(global_position, _heading)
	_begin_run(null)
	_look.appear(_heading)
	set_physics_process(true)
	EventBus.sword_call_changed.emit(&"DRAGON", &"OUT", time, time, 1)
	return true


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	if _phase == Phase.GONE:
		_rest -= delta
		if _rest <= 0.0:
			set_physics_process(false)
			EventBus.sword_call_changed.emit(&"DRAGON", &"GONE", 0.0, 0.0, 0)
		return
	_left -= delta
	if _phase == Phase.LEAVE:
		_leave(delta)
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
	_ground = lerpf(_ground, _target.global_position.y if _is_prey(_target) else _caster.global_position.y, 1.0 - exp(-7.0 * delta))
	var bow := absf(_turning) * turn_circle / turn_speed
	global_position.y = lerpf(global_position.y, _ground + hover + climb * bow, 1.0 - exp(-5.0 * delta))
	_trail()
	_touch(delta)
	_send_shocks(delta)
	_look.fly(_heading * _speed, _gap_to_target())


## It climbs away and breaks up.
func _leave(delta: float) -> void:
	_turning = move_toward(_turning, 0.0, turn_gain * delta)
	global_position += (_heading * _speed + Vector3.UP * leave_climb * (1.0 - _left / leave_time)) * delta
	_trail()
	if _left > 0.0:
		return
	_phase = Phase.GONE
	_rest = _rest_time
	_look.vanish()
	EventBus.sword_call_changed.emit(&"DRAGON", &"REST", _rest, _rest_time, 0)


func _send_shocks(delta: float) -> void:
	var every := _weapon.get_param(&"shock_every")
	if every <= 0.0:
		return
	_next_shock -= delta
	if _next_shock <= 0.0:
		_next_shock += every
		_shock.send(_body_middle(), _weapon, _caster)


## The middle of all there is of its body now, on the ground.
func _body_middle() -> Vector3:
	var out := minf(body_to, spine.flown)
	var sum := Vector3.ZERO
	for i in SHOCK_PLACES:
		var at := spine.place(out * i / (SHOCK_PLACES - 1))
		sum += Vector3(at.x, 0.0, at.z)
	return sum / SHOCK_PLACES + Vector3.UP * _ground


## The body comes along. The faster it flies, the straighter it lies.
func _trail() -> void:
	var lies := -clampf(_turning * turn_circle / turn_speed, -1.0, 1.0) * deg_to_rad(lean)
	spine.add(global_position, _heading, lies, 1.0 - clampf(turn_speed / maxf(_speed, 0.1), 0.35, 1.0))


#region Flight
func _begin_run(last: Enemy) -> void:
	_phase = Phase.CHASE
	_run_from = global_position
	_target = _pick_target(last)


func _chase(delta: float) -> void:
	if not _is_prey(_target):
		_target = _pick_target(null)
	var goal := _goal()
	var straight := _steer(goal, delta) and _target != null
	_speed = move_toward(_speed, top_speed if straight else turn_speed, speed_gain * delta)
	global_position += _heading * _speed * delta
	if _target == null:
		_run_from = global_position
		return
	var left := _flat(goal - global_position)
	if left.dot(_heading) <= 0.0 and left.length() <= head_radius + _speed * delta:
		_begin_slide()


## Turns it towards goal in a bow no tighter than its speed allows. True once it flies nearly straight at it.
func _steer(goal: Vector3, delta: float) -> bool:
	var to := _flat(goal - global_position)
	var off := _heading.signed_angle_to(to, Vector3.UP) if not to.is_zero_approx() else 0.0
	# For what lies behind it, it goes on round the way it already turns.
	if absf(off) > 2.2 and absf(_turning) > 0.5 and signf(off) != signf(_turning):
		off += TAU * signf(_turning)
	var bow := _bow()
	var most := _speed / bow
	var wants := clampf(off * 5.0, -most, most)
	# Nothing inside its own bow can be reached by turning: it flies on first until it can come round to it.
	if to.length() < 2.0 * bow * sin(minf(absf(off), PI * 0.5)) * 0.95:
		wants = 0.0
	_turning = move_toward(_turning, wants, turn_gain * delta)
	_heading = _heading.rotated(Vector3.UP, _turning * delta).normalized()
	return absf(off) < 0.6


## Radius of the tightest bow it can fly now.
func _bow() -> float:
	return turn_circle * pow(maxf(_speed / turn_speed, 1.0), 2.0)


## Behind the enemy: it can only slow down, over a way as long as the way it came asks for.
func _begin_slide() -> void:
	_phase = Phase.SLIDE
	_slide_left = slide_length(_flat(global_position - _run_from).length())
	_brake = maxf(_speed * _speed - turn_speed * turn_speed, 0.0) / (2.0 * _slide_left)


## Metres it slides on after a run of that many metres.
func slide_length(run: float) -> float:
	return minf(least_slide + run * slide_share, longest_slide)


func _slide(delta: float) -> void:
	_turning = move_toward(_turning, 0.0, turn_gain * delta)
	_heading = _heading.rotated(Vector3.UP, _turning * delta).normalized()
	_speed = maxf(_speed - _brake * delta, turn_speed)
	var step := minf(_speed * delta, _slide_left)
	global_position += _heading * step
	_slide_left -= step
	if _slide_left <= 0.0:
		_begin_run(_target if is_instance_valid(_target) else null)


## Where it is going: the enemy, or round the commander while there is none.
func _goal() -> Vector3:
	if _target != null:
		return _target.get_flat_hit_point(global_position) if _target.is_boss() else _target.global_position
	var out := _flat(global_position - _caster.global_position)
	if out.is_zero_approx():
		out = _heading
	return _caster.global_position + out.normalized().rotated(Vector3.UP, 0.9) * idle_circle


func _gap_to_target() -> float:
	return _flat(_target.global_position - global_position).length() if _phase == Phase.CHASE and _is_prey(_target) else INF


## The enemy it gets to soonest, what it has to turn for it counted in; not the one it just came through as long
## as there is another.
func _pick_target(last: Enemy) -> Enemy:
	var best: Enemy = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if not _is_prey(enemy) or not Enemy.is_seen(enemy) or _flat(enemy.global_position - _caster.global_position).length() > _range:
			continue
		var to := _flat(enemy.global_position - global_position)
		var off := _heading.angle_to(to) if not to.is_zero_approx() else 0.0
		var score := to.length() + off * turn_circle
		if to.length() < 2.0 * turn_circle * sin(minf(off, PI * 0.5)):
			score += TAU * turn_circle
		if enemy == last:
			score += 10000.0
		if score < best_score:
			best_score = score
			best = enemy
	return best


## enemy may be one that is gone from the field already.
func _is_prey(enemy: Variant) -> bool:
	return is_instance_valid(enemy) and not enemy.is_dead and enemy.can_be_targeted() \
			and enemy.in_hazard_room == (_caster.has_method(&"is_in_hazard_room") and _caster.call(&"is_in_hazard_room"))


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)
#endregion


#region Touch
## Calls a column of lightning down on whoever it touches, with its head or its body.
func _touch(delta: float) -> void:
	for touch: Touch in _touched.values():
		touch.held += delta
		touch.apart += delta
	_touch_wait -= delta
	if _touch_wait > 0.0:
		return
	_touch_wait = TOUCH_STEP
	var lies := PackedVector3Array()
	var behind := 0.0
	while behind <= minf(body_to, spine.flown):
		var at := spine.place(behind)
		lies.append(Vector3(at.x, at.y, at.z))
		behind += TOUCH_GAP
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if not _is_prey(enemy):
			continue
		var part := _touching(enemy, lies)
		if part < 0:
			continue
		var id := enemy.get_instance_id()
		var came_in := not _touched.has(id)
		if came_in:
			_touched[id] = Touch.new()
		var touch := _touched[id]
		touch.apart = 0.0
		if came_in or touch.held >= _again:
			touch.held = 0.0
			_strike(enemy, lies[part])
			if came_in and part * TOUCH_GAP < head_radius:
				_look.bite(enemy.global_position + Vector3.UP * hover, _heading)
	for id: int in _touched.keys():
		if _touched[id].apart > apart_time:
			_touched.erase(id)


## Which of the places it lies at touches the enemy, or -1.
func _touching(enemy: Enemy, lies: PackedVector3Array) -> int:
	if enemy.is_boss():
		# Its hurt boxes may lie far from its middle.
		for i in lies.size():
			if _is_touched(enemy, lies[i], i):
				return i
		return -1
	var nearest := 0
	for i in lies.size():
		if lies[i].distance_squared_to(enemy.global_position) < lies[nearest].distance_squared_to(enemy.global_position):
			nearest = i
	return nearest if _is_touched(enemy, lies[nearest], nearest) else -1


func _is_touched(enemy: Enemy, at: Vector3, part: int) -> bool:
	var radius := head_radius if part * TOUCH_GAP < head_radius else body_radius
	return enemy.flat_hit_distance_sq(at) <= radius * radius


func _strike(enemy: Enemy, touched_at: Vector3) -> void:
	var at := enemy.get_flat_hit_point(touched_at) if enemy.is_boss() else enemy.global_position
	at.y = enemy.global_position.y
	var raw: float = _caster.get_sword_attack(_weapon) * _bolt_share
	_bolts.call_down(at, _bolt_radius, raw, _caster.get_sword_dealt_mult(), _damage_type, _caster)
#endregion
