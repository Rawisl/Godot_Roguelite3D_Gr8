extends "res://levels/cave/enemies/cave_enemy.gd"
## Snow troll. Its club comes down overhead or across by turns. Near the commander it roars and
## goes into a frenzy: two hopping pounds that chase it and a great smash, each with its red circle.
## Left unhurt for a few seconds its flesh knits back, so it has to be kept under fire.
## An elite packs snow into a ball and sends it rolling at a commander that keeps away.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const Clips := preload("res://levels/cave/enemies/troll_clips.gd")
const Snowball := preload("res://levels/cave/enemies/snowball.gd")

const BALL := &"snowball"
## Seconds of the smash clip at which the ball is let go, and the rest after it.
const BALL_RECOVER := 0.8

## Radians a second its heavy body comes round while it walks.
const TURN_RATE := 4.0

## Seconds of one pound, and when in it the arms land.
const POUND_SECONDS := 0.62
const POUND_HIT := 0.38
## The last blow is the Smash clip, played at this speed.
const SMASH_SPEED := 1.0
const SMASH_HIT := 0.84

const REGEN_GLOW := 0.45
const HEAL := Color(0.45, 1.0, 0.55)
const SNOW := Color(0.85, 0.93, 1.0)

var _step := 0
var _step_time := 0.0
var _struck := false
var _way := Vector3.FORWARD
var _swing := 0
var _quiet := 0.0
var _last_hp := 0
var _glow_left := 0.0
var _ball: Node3D
var _ball_left := 0.0


static var _troll_data_defaults: SnowTrollData

## This unit's numbers, from its data (SnowTrollData). The defaults when the data is of another kind,
## as in a preview or a test.
func _troll_data() -> SnowTrollData:
	if data is SnowTrollData:
		return data as SnowTrollData
	if _troll_data_defaults == null:
		_troll_data_defaults = SnowTrollData.new()
	return _troll_data_defaults


func is_regenerating() -> bool:
	return not is_dead and _quiet >= _troll_data().regen_after and health.hp < health.max_hp


func _physics_process(delta: float) -> void:
	var yaw := rotation.y
	super(delta)
	if is_dead:
		return
	var scaled := delta * TimeManager.arena_scale_for(self)
	# A thinking tick after a rested one has turned for both (CrowdTicks).
	_pace_walk(yaw, delta * _ticks_covered)
	_ball_left = maxf(0.0, _ball_left - scaled)
	_quiet = 0.0 if health.hp < _last_hp else _quiet + scaled
	if is_regenerating():
		health.heal_fractional(health.max_hp * _troll_data().regen_rate * scaled)
		_glow_left -= scaled
		if _glow_left <= 0.0:
			_glow_left = REGEN_GLOW
			Fx.cloud(get_parent(), global_position + Vector3.UP * 1.1, 0.9, 6, 0.45, HEAL)
			Fx.ring(get_parent(), global_position, 1.3, HEAL, 0.4, 0.2)
	_last_hp = health.hp


## The walk plays as fast as the ground goes by, so the feet do not skate, and the body comes round
## with weight instead of snapping to each new heading.
func _pace_walk(yaw: float, delta: float) -> void:
	if anim_player == null or anim_player.current_animation != data.anim_walk or skill != &"":
		return
	rotation.y = rotate_toward(yaw, rotation.y, TURN_RATE * delta)
	var real := get_real_velocity()
	var factor := maxf(TimeManager.arena_scale_for(self), 0.01)
	_base_anim_speed = clampf(Vector2(real.x, real.z).length() / factor / Clips.WALK_SPEED, 0.3, 1.8)
	_update_anim_speed()


## Overhead and backhand by turns; both land at the same moment of their clip.
func _play_attack_anim() -> void:
	_swing += 1
	var clip := &"troll/Smash" if _swing % 2 == 1 else &"troll/Swipe"
	play_anim(clip, data.anim_attack_hit_time / maxf(0.05, _get_attack_windup()))
	if anim_player != null and anim_player.current_animation == clip:
		anim_player.seek(0.0, true)


func _execute_melee_strike() -> void:
	super()
	var holder := get_parent()
	if _swing % 2 == 1:
		var at := global_position + _facing() * _troll_data().smash_ahead
		Fx.cracks(holder, at, 1.4)
		Fx.shards(holder, at + Vector3.UP * 0.2, 7, 1.4, 0.24)
		Fx.cloud(holder, at + Vector3.UP * 0.2, 0.9, 10, 0.8, SNOW)
	else:
		Fx.arc(holder, global_position + Vector3.UP * 1.1, rotation.y, 2.7, SNOW, 200.0, 0.1, 0.3, 0.34)


func _try_skill() -> void:
	var hero := hero_within(_troll_data().frenzy_range)
	if hero == null:
		_try_snowball()
		return
	start_skill(&"frenzy")
	face(hero.global_position)
	_step = -1
	_step_time = 0.0
	_struck = false
	play_anim(&"troll/Roar")
	var holder := get_parent()
	Fx.ring(holder, global_position, 3.0, SNOW, 0.6)
	Fx.cloud(holder, global_position + Vector3.UP * 2.2, 0.8, 14, 0.8, SNOW)


func _try_snowball() -> void:
	var hero := hero_within(_troll_data().ball_range)
	if hero == null or _ball_left > 0.0 or flat_distance(hero.global_position) < _troll_data().ball_min_range \
			or not may_use_elite_skill(BALL, _troll_data().ball_gap):
		return
	start_elite_skill(BALL)
	face(hero.global_position)
	_struck = false
	warn_line(&"troll_snowball", _facing(), _troll_data().ball_reach, sized(_troll_data().ball_radius_to) * 2.0,
			_troll_data().ball_windup)
	play_anim(&"troll/Smash", SMASH_HIT / _troll_data().ball_windup)
	if anim_player != null:
		anim_player.seek(0.0, true)
	_ball = Snowball.make_ball()
	get_parent().add_child(_ball)
	_ball.scale = Vector3.ONE * 0.05


func _tick_snowball() -> void:
	var windup := _troll_data().ball_windup
	if not _struck:
		var share := clampf(skill_time / windup, 0.0, 1.0)
		var size := sized(_troll_data().ball_radius_from) * maxf(0.08, share)
		_ball.global_position = _blow_from + _facing() * 1.9 + Vector3.UP * size
		_ball.scale = Vector3.ONE * size
		_ball.rotation.x = share * TAU
		if share >= 1.0:
			_roll_ball()
	elif skill_time >= windup + BALL_RECOVER:
		_ball_left = _troll_data().ball_cooldown
		end_skill(SkillEnemy.OPENING_DELAY)


func _roll_ball() -> void:
	_struck = true
	_warnings.clear()
	_drop_ball()
	var ball := Snowball.new()
	ball.setup(self, _troll_data(), _facing(), hit_damage(), skill_size_mult())
	get_parent().add_child(ball)
	ball.global_position = _blow_from + _facing() * 1.9
	Fx.cloud(get_parent(), ball.global_position, 0.9, 12, 0.9, SNOW)
	_sound_attack(&"brute_shock")


func _drop_ball() -> void:
	if is_instance_valid(_ball):
		_ball.queue_free()
	_ball = null


func _on_skill_cancelled() -> void:
	if skill == BALL:
		_ball_left = _troll_data().ball_cooldown
	_drop_ball()


func _tick_skill(delta: float) -> void:
	if skill == BALL:
		_tick_snowball()
		return
	_step_time += delta
	if _step < 0:
		if _step_time >= _troll_data().roar_seconds:
			_next_blow()
		return
	if _step < _troll_data().pounds:
		# In the air it closes on the commander.
		if _step_time < POUND_HIT:
			velocity.x = _way.x * _troll_data().pound_step / POUND_HIT
			velocity.z = _way.z * _troll_data().pound_step / POUND_HIT
		elif not _struck:
			_land(_troll_data().pound_ahead, _troll_data().pound_radius, _troll_data().pound_damage, 0.0, 0.18)
		if _step_time >= POUND_SECONDS:
			_next_blow()
		return
	if not _struck and _step_time >= SMASH_HIT / SMASH_SPEED:
		_land(_troll_data().smash_ahead, _troll_data().smash_radius, _troll_data().smash_damage,
				_troll_data().smash_knockback, 0.35)
	if _step_time >= SMASH_HIT / SMASH_SPEED + _troll_data().recover:
		end_skill(_troll_data().frenzy_cooldown)


## Turns on the commander again and raises the next blow.
func _next_blow() -> void:
	_step += 1
	_step_time = 0.0
	_struck = false
	var hero := _get_valid_commander()
	var distance := 0.0
	if hero != null:
		face(hero.global_position)
		distance = flat_distance(hero.global_position)
	var last := _step >= _troll_data().pounds
	# It does not hop past the commander.
	var travel := 0.0 if last else clampf(distance - _troll_data().pound_ahead, 0.0, _troll_data().pound_step)
	_way = _facing() * (travel / _troll_data().pound_step)
	var ahead := _troll_data().smash_ahead if last else _troll_data().pound_ahead
	warn_circle(&"troll_pound", global_position + _facing() * (travel + ahead),
			sized(_troll_data().smash_radius if last else _troll_data().pound_radius),
			SMASH_HIT / SMASH_SPEED if last else POUND_HIT)
	play_anim(&"troll/Smash" if last else &"troll/Pound", SMASH_SPEED if last else 1.0)
	if anim_player != null:
		anim_player.seek(0.0, true)


func _land(ahead: float, size: float, damage: float, knockback: float, shake: float) -> void:
	var radius := sized(size)
	_struck = true
	var at := global_position + _facing() * ahead
	var holder := get_parent()
	Fx.cracks(holder, at, radius)
	Fx.ring(holder, at, radius * 1.15, SNOW, 0.35)
	Fx.shards(holder, at + Vector3.UP * 0.2, roundi(radius * 5.0), radius, 0.3)
	Fx.cloud(holder, at + Vector3.UP * 0.2, radius * 0.6, 14, 1.0, SNOW)
	if knockback > 0.0:
		Fx.spikes(holder, at, radius * 0.7, 9, 1.1, 0.04)
		Fx.flash(holder, at + Vector3.UP * 0.5, Fx.PALE, radius * 1.4)
	EventBus.screen_shake_requested.emit(shake, &"cave_enemy")
	strike_hero(at, radius, damage, knockback)


## Nothing knocks it out of a frenzy but a stun.
func is_steady() -> bool:
	return skill == &"frenzy" or skill == BALL

func is_lunging() -> bool:
	return skill == &"frenzy"


func skill_rest() -> float:
	return _troll_data().frenzy_cooldown
