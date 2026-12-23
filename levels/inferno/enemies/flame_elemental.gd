extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Flame elemental. It hangs back and throws fire onto the demons ahead of it: they run faster and
## hit harder while they burn.
## Against the commander it raises three balls of fire that circle it and looses them one by one at
## where the commander is heading. While any are left, standing near it burns.

const Orb := preload("res://levels/inferno/enemies/fire_orb.gd")
const Buff := preload("res://levels/inferno/enemies/fire_buff.gd")
const RANGE := 11.0
const CAST := 1.3
## Where in the cast the fire leaves the hand.
const RELEASE := 0.94
const FLIGHT := 0.55
## It backs off from a commander nearer than CLOSE, and stands watching one nearer than STAND.
const CLOSE := 4.5
const STAND := 8.5
## Seconds it holds to a way back once it has picked one.
const BACK := 0.9
const BALLS := 3
const SUMMON := 0.9
## Where in the summoning the balls appear.
const KINDLE := 0.5
const FLING := 0.45
const LET_GO := 0.24
const BALL_FLIGHT := 0.6
const BALL_RADIUS := 1.35
const BALL_MULT := 1.1
## Seconds between one ball and the next, and from the last ball to the next three.
const BETWEEN := 1.0
const VOLLEY_REST := 5.0
const VOLLEY_RANGE := 10.0
const ORBIT := 1.6
const ORBIT_HEIGHT := 1.35
const ORBIT_SPEED := 2.8
const SCORCH_RADIUS := 2.1
const SCORCH_EVERY := 0.6
const SCORCH_MULT := 0.35

var _ally: Node
var _backing := 0.0
var _away := Vector3.ZERO
var balls: Array[Node3D] = []
var _volley_wait := 1.5
var _next_ball := 0.0
var _scorch_wait := 0.0
var _turn := 0.0


func _ready() -> void:
	super()
	health.died.connect(_drop_balls)


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or balls.is_empty() and _volley_wait <= 0.0:
		return
	delta *= TimeManager.arena_scale_for(self)
	_volley_wait = maxf(0.0, _volley_wait - delta)
	if balls.is_empty():
		return
	_next_ball -= delta
	_turn += ORBIT_SPEED * delta
	for i in balls.size():
		var angle := _turn + TAU * i / balls.size()
		balls[i].global_position = global_position \
				+ Vector3(cos(angle) * ORBIT, ORBIT_HEIGHT + 0.15 * sin(angle * 2.0), sin(angle) * ORBIT)
	_scorch_wait -= delta
	if _scorch_wait <= 0.0 and hero_within(SCORCH_RADIUS) != null:
		_scorch_wait = SCORCH_EVERY
		if strike_hero(global_position, SCORCH_RADIUS, SCORCH_MULT, 0.0):
			sfx(&"inf_burn")
			Fx.flash(holder(), hero().global_position + Vector3.UP, Fx.FIRE, 1.2)


func _drop_balls() -> void:
	for ball in balls:
		ball.queue_free()
	balls.clear()


## Raises three balls, or looses the next one, when the commander is in reach of them.
func _volley() -> bool:
	if spawn_grace or is_in_spawn_zone or not is_after_hero() or hero_within(VOLLEY_RANGE) == null:
		return false
	if balls.is_empty():
		if _volley_wait > 0.0:
			return false
		start_skill(&"summon")
		face(hero().global_position)
		act(&"summon", SUMMON)
		sfx(&"inf_orbs")
		return true
	if _next_ball > 0.0:
		return false
	start_skill(&"fling")
	face(hero().global_position)
	act(&"fling", FLING)
	return true


func _kindle() -> void:
	for i in BALLS:
		balls.append(Fx.orb(holder(), global_position + Vector3.UP * ORBIT_HEIGHT, 0.55, Fx.FIRE))
	_next_ball = BETWEEN
	_scorch_wait = 0.0


## Where the commander will be when the ball lands, if it runs on as it is.
func _lead() -> Vector3:
	var prey := hero()
	var moving: Variant = prey.get(&"velocity")
	var spot := prey.global_position
	if moving is Vector3:
		spot += Vector3(moving.x, 0.0, moving.z) * BALL_FLIGHT
	return Vector3(spot.x, global_position.y, spot.z)


## The ball flies on its own, so it lands even if the elemental dies meanwhile.
func _loose() -> void:
	var ball: Node3D = balls.pop_back()
	var from := ball.global_position
	var goal := _lead()
	sfx(&"inf_flame_throw")
	EventBus.telegraph_started.emit(&"inf_orb", goal, BALL_RADIUS, BALL_FLIGHT)
	var thrower: Node = self
	var parent := holder()
	var tween := ball.create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(u: float) -> void:
		ball.global_position = from.lerp(goal + Vector3.UP * 0.3, u) + Vector3.UP * 1.6 * 4.0 * u * (1.0 - u), 0.0, 1.0, BALL_FLIGHT)
	tween.tween_callback(func() -> void:
		Fx.flash(parent, goal + Vector3.UP * 0.5, Fx.FIRE, BALL_RADIUS * 2.0)
		Fx.ring(parent, goal, BALL_RADIUS, Fx.FIRE, 0.3, 0.3)
		Fx.embers(parent, goal + Vector3.UP * 0.3, 14, 3.5, Fx.FIRE, 0.5)
		EventBus.sfx_requested.emit(&"inf_orb_burst", goal, -1)
		ball.queue_free()
		if is_instance_valid(thrower) and not thrower.is_dead:
			thrower.strike_hero(goal, BALL_RADIUS, BALL_MULT, 0.0))


func _hold_ground(delta: float) -> bool:
	if _volley():
		return true
	if skill_cooldown <= 0.0 and not spawn_grace and not is_in_spawn_zone:
		_ally = _pick()
		if _ally != null:
			start_skill(&"cast")
			face(_ally.global_position)
			act(&"cast", CAST)
			sfx(&"inf_flame_cast")
			return true
		skill_cooldown = 0.6
	# Behind the fight, not in it; a taunt drags it in.
	if taunted_by_player or not is_after_hero() or others_within(8.0).is_empty():
		return false
	var prey := hero_within(STAND)
	if prey == null:
		return false
	_backing -= delta
	if _backing <= 0.0 and flat_distance(prey.global_position) < CLOSE:
		_away = _way_back(prey)
		_backing = BACK if _away != Vector3.ZERO else 0.0
	if _backing > 0.0:
		walk_along(_away)
		keep_clip(&"walk")
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		keep_clip(&"idle")
	# Facing the commander either way: it drifts back, it does not turn and run.
	face(prey.global_position)
	return true


## A direction away from the commander that has floor to go to, or nothing: cornered, it stands.
func _way_back(prey: Node3D) -> Vector3:
	var out := global_position - prey.global_position
	out.y = 0.0
	out = out.normalized()
	if not _has_navmesh():
		return out
	var map := get_world_3d().navigation_map
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var way := out.rotated(Vector3.UP, turn)
		var goal := global_position + way * 2.5
		var floor_at := NavigationServer3D.map_get_closest_point(map, goal)
		if Vector2(floor_at.x - goal.x, floor_at.z - goal.z).length() < 0.6:
			return way
	return Vector3.ZERO


func _pick() -> Node:
	var best: Node = null
	var nearest := RANGE
	for other in others_within(RANGE):
		if other.get_script() == get_script() or other.is_boss() or other.spawn_grace or other.is_in_spawn_zone \
				or other.has_node(^"FireBuff") or other.data.move_speed <= 0.0:
			continue
		var distance := flat_distance(other.global_position)
		if distance < nearest:
			nearest = distance
			best = other
	return best


func _tick_skill(delta: float) -> void:
	if skill == &"summon":
		if skill_time >= KINDLE and skill_time - delta < KINDLE:
			_kindle()
		if skill_time >= SUMMON:
			end_skill(skill_cooldown)
		return
	if skill == &"fling":
		if hero() != null:
			face(hero().global_position)
		if skill_time >= LET_GO and skill_time - delta < LET_GO and not balls.is_empty() and hero() != null:
			_loose()
			_next_ball = BETWEEN
			if balls.is_empty():
				_volley_wait = VOLLEY_REST
		if skill_time >= FLING:
			end_skill(skill_cooldown)
		return
	if _ally != null and is_instance_valid(_ally) and skill_time < RELEASE:
		face(_ally.global_position)
	if skill_time >= RELEASE and skill_time - delta < RELEASE and _ally != null and is_instance_valid(_ally):
		var orb := Orb.new()
		orb.from = ahead(0.6, 2.2)
		orb.target = _ally
		orb.seconds = FLIGHT
		orb.color = Fx.GOLD
		var lit: Node = _ally
		orb.arrived.connect(func() -> void:
			if is_instance_valid(lit) and not lit.is_dead and not lit.has_node(^"FireBuff"):
				var buff := Buff.new()
				buff.name = "FireBuff"
				lit.add_child(buff)
				EventBus.sfx_requested.emit(&"inf_flame_land", lit.global_position, -1))
		holder().add_child(orb)
		sfx(&"inf_flame_throw")
	if skill_time >= CAST:
		end_skill(5.0)
