extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Flame elemental, the Inferno's marksman: it stands off and snaps bolts of fire at the Fortress, its
## wall towers and the commander, fast and leading a moving target. Now and then it throws fire onto a
## demon ahead of it: that one runs faster and hits harder while it burns.
## Against the commander it also raises three balls of fire that circle it and looses them in a quick
## burst, each aimed further ahead than the last. While any are left, standing near it burns.
## An elite lights three demons at once; kill it and their fires go out.

const Orb := preload("res://levels/inferno/enemies/fire_orb.gd")
const Buff := preload("res://levels/inferno/enemies/fire_buff.gd")
const RANGE := 11.0
const CAST := 1.3
## Where in the cast the fire leaves the hand.
const RELEASE := 0.94
const FLIGHT := 0.55
## It backs off from a commander nearer than this, between two shots.
const CLOSE := 4.5
## Its bolt: the hand it leaves from, how far off the mark it may stray and how flat it flies.
const HAND := Vector2(0.7, 1.9)
const STRAY := 0.45
const BOLT_ARC := 0.5
const BOLT_SIZE := 0.42
## Seconds it holds to a way back once it has picked one.
const BACK := 0.9
const BALLS := 3
const SUMMON := 0.7
## Where in the summoning the balls appear.
const KINDLE := 0.35
const FLING := 0.3
const LET_GO := 0.16
const BALL_FLIGHT := 0.42
const BALL_RADIUS := 1.35
const BALL_MULT := 1.3
## How far ahead of the commander each ball of a burst is aimed, in flight times.
const LEADS: Array[float] = [1.7, 1.0, 0.0]
## Seconds the new balls circle before the burst, and from one burst to the next three.
const POISE := 0.6
const VOLLEY_REST := 5.0
const VOLLEY_RANGE := 12.0
## Seconds between two buffs it throws.
const BUFF_REST := 11.0
## Demons an elite sets alight in one cast.
const ELITE_LIGHTS := 3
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

## The fires an elite has lit.
var _lit: Array = []


func _ready() -> void:
	super()
	health.died.connect(_drop_balls)
	health.died.connect(_put_out)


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
		# Held on to: a burn that finishes the commander off leaves hero() with nobody.
		var prey := hero()
		if strike_hero(global_position, SCORCH_RADIUS, SCORCH_MULT, 0.0):
			sfx(&"inf_burn")
			Fx.flash(holder(), prey.global_position + Vector3.UP, Fx.FIRE, 1.2)


## Removed without dying (a wave cleared away, the run left) takes them too.
func _exit_tree() -> void:
	super()
	_drop_balls()


func _drop_balls() -> void:
	for ball in balls:
		ball.queue_free()
	balls.clear()


## The fires an elite has lit go out with it.
func _put_out() -> void:
	for fire in _lit:
		if is_instance_valid(fire):
			fire.put_out()
	_lit.clear()


## Raises three balls, or looses the next one, when the commander is in reach of them.
func _volley() -> bool:
	if spawn_grace or is_in_spawn_zone or not is_after_hero() or hero_within(VOLLEY_RANGE) == null:
		return false
	if balls.is_empty():
		if _volley_wait > 0.0:
			return false
		start_skill(&"summon")
		face(hero().global_position)
		play_timed(&"summon", SUMMON)
		sfx(&"inf_orbs")
		return true
	if _next_ball > 0.0:
		return false
	start_skill(&"fling")
	face(hero().global_position)
	play_timed(&"fling", FLING)
	return true


func _kindle() -> void:
	for i in BALLS:
		balls.append(Fx.orb(holder(), global_position + Vector3.UP * ORBIT_HEIGHT, 0.55, Fx.FIRE))
	_next_ball = POISE
	_scorch_wait = 0.0


## Where the commander will be seconds from now, if it runs on as it is.
func _lead(seconds: float) -> Vector3:
	var prey := hero()
	var moving: Variant = prey.get(&"velocity")
	var spot := prey.global_position
	if moving is Vector3:
		spot += Vector3(moving.x, 0.0, moving.z) * seconds
	return Vector3(spot.x, global_position.y, spot.z)


## The wind-up of a shot is the clip "aim"; this is the shot.
func _execute_attack_action() -> void:
	if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
		return
	play_timed(&"shoot")
	var from := ahead(HAND.x, HAND.y)
	var aim := current_target.global_position
	if current_target is CharacterBody3D or current_target is StaticBody3D:
		aim.y += 0.9
	if _is_hero(current_target):
		var led := _lead(flat_distance(aim) / data.projectile_speed)
		var off := Vector2.from_angle(randf() * TAU) * STRAY * randf()
		aim = Vector3(led.x + off.x, aim.y, led.z + off.y)
	var bolt := ARROW_SCENE.instantiate() as Projectile
	var model := bolt.get_node(^"Model") as Node3D
	# Something in it already, or the projectile puts its plain arrow there.
	model.add_child(Node3D.new())
	holder().add_child(bolt)
	Fx.orb(model, from, BOLT_SIZE, Fx.FIRE)
	bolt.launch(from, aim, hit_damage(), self, data.damage_type, true, BOLT_ARC, current_target, data.projectile_speed)
	Fx.flash(holder(), from, Fx.GOLD, 1.3, 0.14)
	sfx(&"inf_flame_throw")


## The ball flies on its own, so it lands even if the elemental dies meanwhile.
func _loose() -> void:
	var ball: Node3D = balls.pop_back()
	var from := ball.global_position
	var goal := _lead(BALL_FLIGHT * LEADS[balls.size() % LEADS.size()])
	sfx(&"inf_flame_throw")
	Fx.flash(holder(), from, Fx.GOLD, 1.0, 0.14)
	EventBus.telegraph_started.emit(&"inf_orb", goal, BALL_RADIUS, BALL_FLIGHT)
	# Weakly: the elemental may be gone by the time the ball lands.
	var from_elemental: WeakRef = weakref(self)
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
		var thrower: Node = from_elemental.get_ref()
		if thrower != null and not thrower.is_dead:
			thrower.strike_hero(goal, BALL_RADIUS, BALL_MULT, 0.0))


func _hold_ground(delta: float) -> bool:
	if _volley():
		return true
	if skill_cooldown <= 0.0 and not spawn_grace and not is_in_spawn_zone:
		_ally = _pick()
		if _ally != null:
			start_skill(&"cast")
			face(_ally.global_position)
			play_timed(&"cast", CAST)
			sfx(&"inf_flame_cast")
			return true
		skill_cooldown = 0.6
	# It drifts back from a commander on top of it; a taunt holds it there, and a shot being drawn
	# is loosed first.
	if taunted_by_player or not is_after_hero() or _is_mid_swing():
		return false
	var prey := hero_within(CLOSE + 1.5)
	if prey == null:
		_backing = 0.0
		return false
	_backing -= delta
	if _backing <= 0.0 and flat_distance(prey.global_position) < CLOSE:
		_away = _way_back(prey)
		_backing = BACK if _away != Vector3.ZERO else 0.0
	if _backing <= 0.0:
		return false
	walk_along(_away)
	keep_clip(&"walk")
	# Facing the commander: it drifts back, it does not turn and run.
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


## The nearest demon worth lighting that is not in but.
func _pick(but: Array = []) -> Node:
	var best: Node = null
	var nearest := RANGE
	for other in others_within(RANGE):
		if other in but or other.get_script() == get_script() or other.is_boss() or other.spawn_grace or other.is_in_spawn_zone \
				or other.has_node(^"FireBuff") or other.data.move_speed <= 0.0 or other.is_in_group(&"siege_wagon"):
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
			if balls.is_empty():
				_volley_wait = VOLLEY_REST
		if skill_time >= FLING:
			if balls.is_empty() or hero() == null:
				end_skill(skill_cooldown)
			else:
				# The next of the burst.
				skill_time = 0.0
				play_timed(&"fling", FLING)
		return
	if _ally != null and is_instance_valid(_ally) and skill_time < RELEASE:
		face(_ally.global_position)
	if skill_time >= RELEASE and skill_time - delta < RELEASE and _ally != null and is_instance_valid(_ally):
		var chosen: Array = [_ally]
		if has_elite_skill():
			while chosen.size() < ELITE_LIGHTS:
				var next := _pick(chosen)
				if next == null:
					break
				chosen.append(next)
		for lit: Node in chosen:
			_throw_fire(lit)
		sfx(&"inf_flame_throw")
	if skill_time >= CAST:
		end_skill(BUFF_REST)


func _throw_fire(lit: Node) -> void:
	var orb := Orb.new()
	orb.from = ahead(0.6, 2.2)
	orb.target = lit
	orb.seconds = FLIGHT
	orb.color = Fx.GOLD
	# Weakly: either of the two may be gone by the time the fire lands.
	var from_elemental: WeakRef = weakref(self)
	var on: WeakRef = weakref(lit)
	orb.arrived.connect(func() -> void:
		var thrower: Node = from_elemental.get_ref()
		var target: Node = on.get_ref()
		if target != null and not target.is_dead and not target.has_node(^"FireBuff"):
			var elite: bool = thrower != null and thrower.has_elite_skill()
			# An elite's fire hangs on its life: one that lands after it fell does not take.
			if elite and thrower.is_dead:
				return
			var buff := Buff.new()
			buff.name = "FireBuff"
			target.add_child(buff)
			if elite:
				thrower._lit.append(buff)
			EventBus.sfx_requested.emit(&"inf_flame_land", target.global_position, -1))
	holder().add_child(orb)
