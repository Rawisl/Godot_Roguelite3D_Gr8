class_name NineTailsSkill
extends TimedSkill
## Nine Tails: nine spirit tails open behind the fox model for OPEN_TIME seconds and stay for duration seconds.
## Each tail makes one fireball every FIRE_PERIOD seconds (the nine are spread over the second so they do not
## go off together). A fireball forms at its tail's tip, and LAUNCH_DELAY seconds later leaves on its own: it
## picks the enemy within range of it that the fewest fireballs are chasing (the nearest on a tie), steers
## after it and, on touching any enemy, damages it. It then bounces: it turns to the nearest enemy within
## bounce_range of that spot that it has not hit yet and flies on at it, up to bounces times, hitting each enemy
## once; with no such enemy, or no bounce left, it is gone. With no enemy in range it flies straight on
## the way the model faces and keeps looking; it fizzles after FIREBALL_LIFE seconds in the air. When the time
## is up no new fireball forms, but the ones already made fly on. The cooldown counts from the cast. The skill
## is carried on the commander: it goes when the commander dies or enters Commander mode, and the fireballs
## in the air go with it. It never moves or holds an enemy. Its moments for the sound are "launch" and "hit".
## A single tier skill.

const TAIL_COUNT := 9
## Game seconds the tails take to open before the first fireball forms.
const OPEN_TIME := 0.5
## Game seconds between two fireballs of the same tail.
const FIRE_PERIOD := 1.0
## Game seconds a fireball hangs at its tail before it leaves.
const LAUNCH_DELAY := 0.3
const FIREBALL_SPEED := 13.0
## Radians a second a fireball can turn toward its enemy.
const TURN_RATE := 8.0
## Metres from a fireball's centre within which an enemy is touched.
const HIT_RADIUS := 0.7
## Game seconds a fireball may stay in the air.
const FIREBALL_LIFE := 3.0
## The fan of tails behind the model: metres behind the centre and above the feet where the tails grow, how
## far the tip is from the root, the half spread in degrees and how far the fan tilts up.
const ROOT_BACK := 0.35
const ROOT_HEIGHT := 0.7
const TIP_LENGTH := 2.0
const FAN_HALF_DEG := 75.0
const FAN_PITCH_DEG := 25.0
## How fast the fan swings round behind the model.
const FAN_TURN := 7.0

## A fireball formed at its tail: the tail (0 to TAIL_COUNT - 1) and where it is.
signal fireball_formed(tail: int, point: Vector3)
## A fireball left its tail.
signal fireball_launched(point: Vector3)
## A fireball touched an enemy and went out there.
signal fireball_hit(point: Vector3)
## A fireball ran out of time in the air.
signal fireball_fizzled(point: Vector3)

## Fireballs: {tail, pos, dir, state (0 forming, 1 flying), due, age, target, hit (enemy ids it has hit), bounces (left)}.
var _balls: Array[Dictionary] = []
## How many fireballs each tail has made.
var _made: Array[int] = []
var _fan_facing := Vector3.ZERO


## Game seconds after the cast at which tail index makes its round-th fireball (round 0 is the first).
static func fire_time(index: int, round_index: int) -> float:
	return OPEN_TIME + FIRE_PERIOD * (float(round_index) + float(index) / float(TAIL_COUNT))


## Where tail index points while it hangs, a unit vector, when the model faces facing and the fan is open.
static func tail_dir(facing: Vector3, index: int) -> Vector3:
	var share := float(index) / float(TAIL_COUNT - 1)
	var yaw := lerpf(deg_to_rad(FAN_HALF_DEG), -deg_to_rad(FAN_HALF_DEG), share)
	var pitch := deg_to_rad(FAN_PITCH_DEG)
	var back := (-facing).rotated(Vector3.UP, yaw)
	return (back * cos(pitch) + Vector3.UP * sin(pitch)).normalized()


## Where tail index grows from.
static func tail_root(foot: Vector3, facing: Vector3) -> Vector3:
	return foot - facing * ROOT_BACK + Vector3.UP * ROOT_HEIGHT


## Where the tip of tail index is.
static func tail_tip(foot: Vector3, facing: Vector3, index: int) -> Vector3:
	return tail_root(foot, facing) + tail_dir(facing, index) * TIP_LENGTH


func effect_length() -> float:
	return value(&"duration")


func ends_with_commander() -> bool:
	return true


func _ready() -> void:
	super._ready()
	_made.resize(TAIL_COUNT)
	_made.fill(0)


## The direction the fan hangs away from: the model's facing, smoothed.
func fan_facing() -> Vector3:
	if _fan_facing.is_zero_approx():
		_fan_facing = model_facing()
	return _fan_facing


## Fireballs in the air or forming: {tail, pos, dir, flying, age}, age being the seconds since it left. The picture draws them from this.
func fireball_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ball in _balls:
		out.append({"tail": ball.tail, "pos": ball.pos, "dir": ball.dir, "flying": ball.state == 1, "age": ball.age})
	return out


## How many fireballs have been made so far.
func fireballs_made() -> int:
	var total := 0
	for count in _made:
		total += count
	return total


func _advance(from: float, to: float) -> bool:
	global_position = caster.global_position
	_turn_fan(maxf(to - from, 0.0))
	_form_due(to)
	var delta := maxf(to - from, 0.0)
	for ball in _balls:
		_step(ball, to, delta)
	_balls = _balls.filter(func(ball: Dictionary) -> bool: return not ball.get("done", false))
	return to < effect_length() or not _balls.is_empty()


## Forms the fireballs whose time has come.
func _form_due(to: float) -> void:
	for index in TAIL_COUNT:
		while fire_time(index, _made[index]) <= to and fire_time(index, _made[index]) < effect_length():
			_form(index, fire_time(index, _made[index]))
			_made[index] += 1


func _form(tail: int, at: float) -> void:
	var pos := tail_tip(caster.global_position, fan_facing(), tail)
	_balls.append({"tail": tail, "pos": pos, "dir": -fan_facing(), "state": 0, "due": at + LAUNCH_DELAY, "age": 0.0, "target": null,
			"hit": {}, "bounces": int(value(&"bounces"))})
	fireball_formed.emit(tail, pos)


func _step(ball: Dictionary, to: float, delta: float) -> void:
	if ball.state == 0:
		ball.pos = tail_tip(caster.global_position, fan_facing(), int(ball.tail))
		if to >= float(ball.due):
			_launch(ball)
		return
	ball.age += delta
	_steer(ball, delta)
	ball.pos = (ball.pos as Vector3) + (ball.dir as Vector3) * FIREBALL_SPEED * delta
	var touched := targets_in_circle(ball.pos, HIT_RADIUS).filter(func(enemy: Node3D) -> bool:
		return not (ball.hit as Dictionary).has(enemy.get_instance_id()))
	if not touched.is_empty():
		_strike(ball, touched[0])
	elif float(ball.age) >= FIREBALL_LIFE:
		ball.done = true
		fireball_fizzled.emit(ball.pos)


func _launch(ball: Dictionary) -> void:
	ball.state = 1
	ball.target = _pick_target(ball)
	ball.dir = _toward(ball, ball.target) if ball.target != null else model_facing()
	EventBus.skill_moment.emit(data.id, &"launch", ball.pos)
	fireball_launched.emit(ball.pos)


func _strike(ball: Dictionary, enemy: Node3D) -> void:
	ball.hit[enemy.get_instance_id()] = true
	EventBus.skill_moment.emit(data.id, &"hit", ball.pos)
	fireball_hit.emit(ball.pos)
	if is_instance_valid(enemy):
		hit(enemy, value(&"damage"), ball.dir)
	var next: Node3D = _bounce_target(ball) if int(ball.bounces) > 0 else null
	if next == null:
		ball.done = true
		return
	ball.bounces = int(ball.bounces) - 1
	ball.target = next
	ball.dir = _toward(ball, next)
	ball.age = 0.0


## The nearest live enemy within bounce_range of the ball that it has not hit yet, null when there is none.
func _bounce_target(ball: Dictionary) -> Node3D:
	var best: Node3D = null
	var best_distance := 0.0
	for enemy in targets_in_circle(ball.pos, value(&"bounce_range")):
		if (ball.hit as Dictionary).has(enemy.get_instance_id()) or not _is_chaseable(enemy):
			continue
		var distance := (enemy.global_position - (ball.pos as Vector3)).length()
		if best == null or distance < best_distance:
			best = enemy
			best_distance = distance
	return best


## Turns the fireball toward its enemy, choosing a new one when the old one is gone.
func _steer(ball: Dictionary, delta: float) -> void:
	if not _is_chaseable(ball.target):
		ball.target = _pick_target(ball)
	if ball.target == null:
		return
	var want := _toward(ball, ball.target)
	var angle := (ball.dir as Vector3).angle_to(want)
	if angle < 0.001:
		return
	var axis := (ball.dir as Vector3).cross(want)
	if axis.is_zero_approx():
		axis = Vector3.UP
	ball.dir = (ball.dir as Vector3).rotated(axis.normalized(), minf(angle, TURN_RATE * delta)).normalized()


## The live enemy within range of the ball that the fewest other fireballs chase, the nearest on a tie.
func _pick_target(ball: Dictionary) -> Node3D:
	var chased: Dictionary = {}
	for other in _balls:
		if other != ball and other.state == 1 and _is_chaseable(other.target):
			chased[(other.target as Node).get_instance_id()] = int(chased.get((other.target as Node).get_instance_id(), 0)) + 1
	var best: Node3D = null
	var best_taken := 0
	var best_distance := 0.0
	for enemy in Enemy.seen_only(targets_in_circle(ball.pos, value(&"range"))):
		if (ball.hit as Dictionary).has(enemy.get_instance_id()):
			continue
		var taken := int(chased.get(enemy.get_instance_id(), 0))
		var distance := (enemy.global_position - (ball.pos as Vector3)).length()
		if best == null or taken < best_taken or (taken == best_taken and distance < best_distance):
			best = enemy
			best_taken = taken
			best_distance = distance
	return best


func _is_chaseable(target: Variant) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var node := target as Node3D
	return not node.is_queued_for_deletion() and node.get("is_dead") != true


## Unit vector from the ball to the chest of the enemy.
func _toward(ball: Dictionary, enemy: Node3D) -> Vector3:
	var aim := enemy.global_position + Vector3.UP * 0.9 - (ball.pos as Vector3)
	return aim.normalized() if not aim.is_zero_approx() else model_facing()


func _turn_fan(delta: float) -> void:
	_fan_facing = eased_facing(fan_facing(), model_facing(), FAN_TURN, delta)
