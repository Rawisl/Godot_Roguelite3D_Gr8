extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Lava champion. It calls the commander out: a ring of fire closes round the two of them, and it
## fights with three blows in a row. No one leaves until it dies or the fire sinks.
## An elite's ring closes in, and a fourth blow comes after the three: wide, marked on the ground.

const Arena := preload("res://levels/inferno/enemies/arena.gd")
const CHALLENGE := 1.3
const RING_AT := 0.62
const COMBO := 2.4
## [second of the clip, yaw of the arc drawn, damage, reach, sound].
const BLOWS: Array[Array] = [[0.55, 0.5, 0.8, 3.0], [1.06, -0.5, 0.8, 3.0], [1.8, 0.0, 1.6, 3.4]]
const RECHALLENGE := 16.0
## The fourth: the second of the combo's clip it picks up at, the blow after that, and all of it.
const FINISH_FROM := 0.95
const FINISH_HIT := 0.85
const FINISH := 1.45
const FINISH_RADIUS := 3.0
const FINISH_MULT := 2.0

var arena: Node
var _challenge_wait := 2.0
var _struck := 0


func _update_state(delta: float) -> void:
	if arena == null or not is_instance_valid(arena):
		_challenge_wait -= delta
	super(delta)


func _try_skill() -> void:
	if (arena == null or not is_instance_valid(arena)) and _challenge_wait <= 0.0 and hero_within(6.0) != null \
			and get_tree().get_first_node_in_group(&"inferno_arena") == null:
		start_skill(&"challenge")
		face(hero().global_position)
		play_timed(&"challenge", CHALLENGE)
		sfx(&"inf_challenge")
	elif hero_within(3.2) != null:
		start_skill(&"combo")
		face(hero().global_position)
		play_timed(&"combo", COMBO)
		_struck = 0


func _tick_skill(delta: float) -> void:
	if skill == &"challenge":
		if skill_time >= RING_AT and skill_time - delta < RING_AT and hero() != null:
			arena = Arena.new()
			arena.champion = self
			arena.closes_in = has_elite_skill()
			arena.centre = (global_position + hero().global_position) * 0.5
			holder().add_child(arena)
			_challenge_wait = RECHALLENGE
			Fx.blast(holder(), global_position, 2.0)
			EventBus.screen_shake_requested.emit(0.3, &"inferno_arena")
		if skill_time >= CHALLENGE:
			end_skill(0.4)
		return
	if skill == &"finish":
		_tick_finish()
		return
	if _struck < BLOWS.size():
		var blow := BLOWS[_struck]
		var target := hero()
		# It turns after the commander between blows, not through them.
		if target != null and skill_time < blow[0] - 0.25:
			face(target.global_position)
		# Each blow steps in.
		if skill_time >= blow[0] - 0.2 and skill_time < blow[0] and hero_within(1.8) == null:
			velocity = Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * 4.0
		if skill_time >= blow[0]:
			_struck += 1
			_land(blow)
	if skill_time >= COMBO:
		if has_elite_skill() and hero_within(7.0) != null:
			_start_finish()
		else:
			end_skill(1.2)


func _start_finish() -> void:
	start_skill(&"finish")
	face(hero().global_position)
	play_timed(&"combo", COMBO)
	if anim_player != null and anim_player.has_animation(&"combo"):
		anim_player.seek(FINISH_FROM * anim_player.get_animation(&"combo").length / COMBO, true)
	sfx(&"inf_challenge")
	_struck = 0
	warn_circle(&"inf_finish", ahead(1.5), FINISH_RADIUS, FINISH_HIT)


func _tick_finish() -> void:
	if _struck == 0 and skill_time >= FINISH_HIT:
		_struck = 1
		_warnings.clear()
		var centre := ahead(1.5)
		sfx(&"inf_slam")
		Fx.cracks(holder(), centre, FINISH_RADIUS)
		Fx.blast(holder(), centre, FINISH_RADIUS)
		EventBus.screen_shake_requested.emit(0.4, &"inferno_slam")
		strike_hero(centre, FINISH_RADIUS, FINISH_MULT, 2.5)
	if skill_time >= FINISH:
		end_skill(1.6)


func _land(blow: Array) -> void:
	var centre := ahead(1.5)
	sfx(&"inf_swing_heavy")
	Fx.arc(holder(), global_position + Vector3.UP * 1.3, rotation.y + blow[1], blow[3], Fx.FIRE, 170.0,
			0.35 if blow[1] > 0.0 else -0.35)
	strike_hero(centre, blow[3] * 0.6, blow[2], 1.0 + blow[2])
	if blow[1] == 0.0:
		sfx(&"inf_slam")
		Fx.cracks(holder(), centre, 2.4)
		Fx.blast(holder(), centre, 1.6)
		EventBus.screen_shake_requested.emit(0.25, &"inferno_slam")


func is_steady() -> bool:
	return skill == &"challenge" or skill == &"finish"


func _exit_tree() -> void:
	super()
	if arena != null and is_instance_valid(arena):
		arena.close()
