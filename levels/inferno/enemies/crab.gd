extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Magma crab. It rears, lunges down a marked line and takes the commander in its claws, squeezing.
## Cut at it until it lets go; a stun frees at once.
## An elite that is not made to let go hurls the commander off, onto ground it sets burning.

const Pool := preload("res://levels/inferno/enemies/lava_pool.gd")
const Pin := preload("res://levels/inferno/enemies/pin.gd")
const WINDUP := 0.7
const LUNGE := 0.35
const LUNGE_SPEED := 13.0
const GRAB_REACH := 1.9
## How far in front the commander is held.
const HELD_AT := 1.5
const HOLD_MAX := 4.0
const SQUEEZE_EVERY := 0.8
const SQUEEZE_MULT := 0.45
## Share of its health that, taken while holding, makes it let go.
const BREAK_SHARE := 0.22
const RELEASE := 0.6
## The throw: metres, the pool where it ends, and seconds before that burns.
const THROW := 5.0
const THROW_MULT := 0.8
const POOL := 1.5
const POOL_BURNS := 3.0
const POOL_AFTER := 0.7

var _way := Vector3.FORWARD
var _grip: Node
var _hp_at_grab := 0
var _squeeze := 0.0
## Seconds before the next lunge, kept while it lets go.
var _rest := 0.0


func _try_skill() -> void:
	if hero_within(5.0) == null or _someone_holds():
		return
	start_skill(&"windup")
	face(hero().global_position)
	_way = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	warn_line(&"inf_grab", _way, LUNGE * LUNGE_SPEED + 1.2, 1.8, WINDUP)
	play_timed(&"grab_windup", WINDUP)
	sfx(&"inf_crab_snap")


## One claw on the commander at a time.
func _someone_holds() -> bool:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		if node != self and node.get_script() == get_script() and node.skill in [&"hold", &"lunge", &"windup"]:
			return true
	return false


func _tick_skill(delta: float) -> void:
	match skill:
		&"windup":
			if skill_time >= WINDUP:
				_warnings.clear()
				skill = &"lunge"
				skill_time = 0.0
				play_timed(&"grab_lunge", LUNGE)
				Fx.dust(holder(), global_position, 1.0, 10)
		&"lunge":
			velocity = _way * LUNGE_SPEED
			if fmod(skill_time, 0.09) < delta:
				Fx.dust(holder(), global_position, 0.6, 4)
			var target := hero()
			if target != null and target.get(&"is_dodging") != true and flat_distance(target.global_position) <= GRAB_REACH:
				_grab(target)
			elif skill_time >= LUNGE:
				_let_go(4.0)
		&"hold":
			var target := hero()
			if target == null:
				_let_go(6.0)
				return
			_squeeze -= delta
			if _squeeze <= 0.0:
				_squeeze = SQUEEZE_EVERY
				hurt_hero(SQUEEZE_MULT)
				sfx(&"inf_crab_squeeze")
				Fx.Cave.bite(holder(), ahead(HELD_AT, 0.9), rotation.y, 1.0, Fx.FIRE)
			if _hp_at_grab - health.hp >= health.max_hp * BREAK_SHARE:
				_let_go(7.0)
			elif skill_time >= HOLD_MAX:
				_let_go(7.0)
				if has_elite_skill():
					_hurl(target)
		&"release":
			if skill_time >= RELEASE:
				end_skill(_rest)


func _grab(target: Node3D) -> void:
	skill = &"hold"
	skill_time = 0.0
	velocity = Vector3.ZERO
	_hp_at_grab = health.hp
	_squeeze = 0.3
	_grip = Pin.new()
	_grip.centre = ahead(HELD_AT)
	target.add_child(_grip)
	play_timed(&"hold")
	sfx(&"inf_crab_grab")
	Fx.Cave.bite(holder(), ahead(HELD_AT, 0.9), rotation.y, 1.5, Fx.GOLD)
	EventBus.screen_shake_requested.emit(0.2, &"inferno_crab")


func _let_go(cooldown: float) -> void:
	var held := _grip != null
	_rest = cooldown
	_drop()
	if held:
		skill = &"release"
		skill_time = 0.0
		play_timed(&"release", RELEASE)
		sfx(&"inf_crab_snap")
	else:
		end_skill(cooldown)


func _hurl(target: Node3D) -> void:
	var way := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	var spot := target.global_position + way * float(clear_run(way, THROW, target.global_position)[0])
	spot.y = global_position.y
	# A knockback of f carries the commander f metres.
	hurt_hero(THROW_MULT, THROW)
	sfx(&"inf_crab_snap")
	Fx.dust(holder(), global_position, 1.2, 12)
	send_area_warning(&"inf_hurl", spot, POOL, POOL_AFTER)
	# Weakly: the crab may be gone by the time the pool is due.
	var from_crab: WeakRef = weakref(self)
	var parent := holder()
	var wait := parent.create_tween()
	wait.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	wait.tween_interval(POOL_AFTER)
	wait.tween_callback(func() -> void:
		var thrower: Node = from_crab.get_ref()
		if thrower != null and not thrower.is_dead:
			Fx.blast(parent, spot, POOL)
			Pool.pour(parent, spot, POOL, POOL_BURNS, thrower))


func _drop() -> void:
	if _grip != null and is_instance_valid(_grip):
		_grip.set_physics_process(false)
		_grip.queue_free()
	_grip = null


func is_steady() -> bool:
	return skill == &"lunge" or skill == &"hold"


func _on_skill_cancelled() -> void:
	_drop()


func _exit_tree() -> void:
	super()
	_drop()
