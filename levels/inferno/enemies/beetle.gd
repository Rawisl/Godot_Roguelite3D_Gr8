extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Cinder beetle. It scrapes a ball of burning slag together and pushes it at the Fortress, where it
## blows. Strike the ball and it rolls back the other way, through whatever is there.
## An elite's ball is as much bigger as it is, and leaves burning ground behind it.

const Pool := preload("res://levels/inferno/enemies/lava_pool.gd")
const BALL := preload("res://levels/inferno/enemies/units/slag_ball.tscn")
const GATHER := 1.2
## Metres the ball rides in front.
const REACH := 1.35
const PUSH_SPEED := 1.6
## From the Fortress's middle: near enough to blow.
const ARRIVE := 4.2
const BLOW_ON_WALL := 3.0
## An elite's trail: metres between two pools, how wide each is and how long it burns.
const TRAIL_EVERY := 1.3
const TRAIL_WIDE := 0.8
const TRAIL_BURNS := 3.0
## Its plain blow: a step in and a wide toss of the horn that flings the commander off.
const GORE_STEP := 0.8

var ball: Node
var _rolled := 0.0
var _last_pool := Vector3.INF


func _ready() -> void:
	super()
	leads = true


func _attack_lunge() -> float:
	return GORE_STEP if super() > 0.0 else 0.0


## Never picked to work a stone thrower (siege_director): its ball would take it away.
func keeps_own_business() -> bool:
	return true


func _hold_ground(delta: float) -> bool:
	if ball != null and (not is_instance_valid(ball) or ball.is_dead):
		ball = null
		skill_cooldown = 6.0
	var keep := fortress()
	if keep == null or spawn_grace or is_in_spawn_zone:
		return false
	if ball == null:
		if skill_cooldown > 0.0 or flat_distance(keep.global_position) < ARRIVE + 3.0:
			return false
		_gather(keep.global_position)
		return true
	walk_to(keep.global_position)
	var slow := Vector3(velocity.x, 0.0, velocity.z).limit_length(PUSH_SPEED)
	velocity.x = slow.x
	velocity.z = slow.z
	keep_clip(&"push")
	ball.ride(ahead(_reach()), Vector3(velocity.x, 0, velocity.z), delta)
	if has_elite_skill() and (not _last_pool.is_finite() or flat_distance(_last_pool) >= TRAIL_EVERY):
		_last_pool = global_position
		Pool.pour(holder(), global_position, TRAIL_WIDE, TRAIL_BURNS, self)
	_rolled += delta
	if _rolled >= 0.5:
		_rolled = 0.0
		sfx(&"inf_ball_roll", ball.global_position)
	if flat_distance(keep.global_position) <= ARRIVE:
		ball.blow_on(keep, roundi(hit_damage() * BLOW_ON_WALL))
		ball = null
		skill_cooldown = 7.0
	return true


func _reach() -> float:
	return REACH * scale.x


func _gather(toward: Vector3) -> void:
	start_skill(&"gather")
	face(toward)
	play_timed(&"gather", GATHER)
	sfx(&"inf_gather")
	ball = BALL.instantiate()
	ball.owner_unit = self
	ball.position = ahead(_reach())
	ball.scale = scale
	holder().add_child(ball)
	ball.grow(GATHER)


func _tick_skill(delta: float) -> void:
	if skill == &"gather":
		if fmod(skill_time, 0.3) < delta:
			Fx.dust(holder(), ahead(_reach()), 0.7, 4)
		if skill_time >= GATHER:
			end_skill(0.0)
	elif skill_time >= 0.9:
		end_skill(6.0)


## Its ball was knocked back at it: it reels.
func lost_ball() -> void:
	ball = null
	if is_dead:
		return
	cancel_skill(0.0)
	start_skill(&"reel")
	play_timed(&"hit", 0.9)


func _on_skill_cancelled() -> void:
	# Stopped while still scraping it together: what there is falls apart.
	if skill == &"gather" and ball != null and is_instance_valid(ball):
		if is_leaving:
			ball.queue_free()
		else:
			ball.crumble()
		ball = null
