extends "res://levels/cave/enemies/two_head_boss.gd"
## Cai Nguc, the jailer. Close in it cleaves and swings; at a distance it casts its grapnel down a
## line, drags the commander it hooks to its feet and stamps. While the chain whirls overhead it
## follows the commander and leads its run; the line shows, fixed, only for the last moment before
## the throw. Dash through it, or cut across it late. Up close, when the hook is spent, it lets the
## chain out round itself and walks on the commander inside the whirl.

const Chain := preload("res://levels/cave/enemies/chain_fx.gd")

const CAST := &"jailer_chain"
const STOMP := &"jailer_stomp"
const CLEAVE := &"jailer_cleave"
const WHIRL := &"jailer_whirl"

const CAST_MIN := 4.5
const CAST_REACH := 16.0
const CAST_WIDTH := 1.8
## Seconds of whirling before the throw, and the last of them with the aim fixed and shown.
const CAST_WARNING := 0.95
const CAST_LOCK := 0.42
const CAST_FLIGHT := 0.11
const CAST_DAMAGE := 0.6
const CAST_COOLDOWN := 6.5
const CAST_COOLDOWN_BROKEN := 4.5
## Radians a second it turns after the commander while it whirls, and how far ahead of a running
## commander it throws (share of where it will be when the hook lands).
const CAST_TURN := 5.0
const CAST_LEAD := 0.75
const PULL_SECONDS := 0.45
## The chain lets go this far from the jailer.
const PULL_STOP := 2.4
const STOMP_RADIUS := 3.8
const STOMP_WARNING := 0.85
const STOMP_DAMAGE := 1.5
const CLEAVE_AHEAD := 2.4
const CLEAVE_RADIUS := 2.6
const CLEAVE_WARNING := 1.1
const CLEAVE_DAMAGE := 1.5

## The whirl: metres it picks it from, the chain's reach, seconds wound up and turning, turns a
## second, its walk, and the least time between two hits of it.
const WHIRL_PICK := 7.0
const WHIRL_REACH := 4.0
const WHIRL_WARNING := 0.7
const WHIRL_SECONDS := 2.4
const WHIRL_TURNS := 1.6
const WHIRL_WALK := 2.4
const WHIRL_HIT_GAP := 0.55
const WHIRL_DAMAGE := 0.7
const WHIRL_KNOCKBACK := 5.0
const WHIRL_COOLDOWN := 12.0

var _cast_left := 2.0
var _whirl_left := 6.0
var _whirl_hit_left := 0.0
var _cleaved := false
var _aim := Vector3.FORWARD
var _caught := false
var _phase_time := 0.0
var _chain: Chain
var _locked := false


func _tick_cooldowns(delta: float) -> void:
	_cast_left = maxf(0.0, _cast_left - delta)
	_whirl_left = maxf(0.0, _whirl_left - delta)


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	if _whirl_left <= 0.0 and _cast_left > 0.0 and distance <= WHIRL_PICK * size:
		return WHIRL
	if distance <= SWING_REACH * size:
		if not is_in_front(cmd):
			return SWING
		return SWING if _cleaved else CLEAVE
	if _cast_left <= 0.0 and distance >= CAST_MIN * size and distance <= CAST_REACH * size:
		return CAST
	return &""


func _begin(id: StringName, _target: Node3D) -> void:
	match id:
		SWING:
			_cleaved = false
			_begin_swing()
		CLEAVE:
			_cleaved = true
			_spot = _ahead(CLEAVE_AHEAD * _size())
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / CLEAVE_WARNING)
			_sound(&"downswing")
			_warn_circle(CLEAVE, _spot, CLEAVE_RADIUS * _size(), CLEAVE_WARNING)
		WHIRL:
			_whirl_hit_left = 0.0
			_chain = Chain.new()
			_chain.with_hook = false
			add_child(_chain)
			play_anim(CHOP_CLIP, CHOP_CLIP_HIT / WHIRL_WARNING)
			_sound(&"slash")
			_warn_circle(WHIRL, global_position, WHIRL_REACH * _size(), WHIRL_WARNING)
		CAST:
			_aim = _facing()
			_caught = false
			_locked = false
			_chain = Chain.new()
			add_child(_chain)
			play_anim(CHOP_CLIP, CHOP_CLIP_HIT / CAST_WARNING)
			_sound(&"slash")


func _tick_move(_delta: float) -> void:
	match move:
		SWING:
			_tick_swing()
		CLEAVE:
			if _strikes == 0 and move_time >= CLEAVE_WARNING:
				_strikes = 1
				_land(_spot, CLEAVE_RADIUS * _size())
				_strike_hero(_spot, CLEAVE_RADIUS * _size(), CLEAVE_DAMAGE, 7.0)
				if not _at_hero:
					_execute_melee_strike()
			if move_time >= CLEAVE_WARNING + 0.8:
				_end_move()
		CAST:
			_tick_cast()
		WHIRL:
			_tick_whirl(_delta)
		STOMP:
			_tick_stomp()


func _tick_cast() -> void:
	var from := _hand_position(&"handslot.l")
	var end := global_position + _aim * CAST_REACH * _size() + Vector3.UP
	if move_time < CAST_WARNING:
		# The chain swings round overhead while it is wound up, faster as the throw nears.
		var turn := move_time * (9.0 + 8.0 * move_time / CAST_WARNING)
		_chain.span(from, from + Vector3(cos(turn) * 1.4, 0.9, sin(turn) * 1.4))
		if move_time < CAST_WARNING - CAST_LOCK:
			_track(get_physics_process_delta_time())
		elif not _locked:
			_locked = true
			_aim = _facing()
			_warn_line(CAST, _aim, CAST_REACH * _size(), CAST_WIDTH, CAST_WARNING - move_time)
		return
	var out := clampf((move_time - CAST_WARNING) / CAST_FLIGHT, 0.0, 1.0)
	_chain.span(from, from.lerp(end, out))
	if out < 1.0:
		return
	if _strikes == 0:
		_strikes = 1
		_cast_left = CAST_COOLDOWN_BROKEN if phase_broken else CAST_COOLDOWN
		_hook()
	if _caught:
		var cmd := _get_valid_commander()
		if cmd != null:
			_chain.span(from, cmd.global_position + Vector3.UP)
		if move_time >= CAST_WARNING + CAST_FLIGHT + PULL_SECONDS:
			_chain.hide_all()
			move = STOMP
			move_time = 0.0
			_strikes = 0
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / STOMP_WARNING)
			_sound(&"downswing")
			_warn_circle(STOMP, global_position, STOMP_RADIUS * _size(), STOMP_WARNING)
		return
	# Missed: it hauls the chain back in.
	var back := clampf((move_time - CAST_WARNING - CAST_FLIGHT) / 0.45, 0.0, 1.0)
	_chain.span(from, end.lerp(from, back))
	if back >= 1.0:
		_end_move()


## The chain out round it at waist height, the jailer walking on the commander inside it. It hits
## what the chain passes over, no more often than WHIRL_HIT_GAP.
func _tick_whirl(delta: float) -> void:
	var hand := _hand_position(&"handslot.l")
	var reach := WHIRL_REACH * _size()
	var spin := move_time * TAU * WHIRL_TURNS * clampf(move_time / WHIRL_WARNING, 0.35, 1.0)
	var length := lerpf(1.2, reach, clampf(move_time / WHIRL_WARNING, 0.0, 1.0))
	var tip := global_position + Vector3(cos(spin), 0.0, sin(spin)) * length + Vector3.UP * 1.0
	_chain.span(hand, tip)
	var model := get_node(^"Model") as Node3D
	if move_time >= WHIRL_WARNING:
		# The body turns with the chain, its arm on it.
		model.rotation.y = PI * 0.5 - spin - rotation.y
	if move_time < WHIRL_WARNING:
		return
	if _strikes == 0:
		_strikes = 1
		_sound(&"impact")
	_whirl_hit_left -= delta
	var cmd := _get_valid_commander() as Node3D
	if cmd != null:
		var to := cmd.global_position - global_position
		to.y = 0.0
		if to.length() > 1.5:
			var way := to.normalized() * WHIRL_WALK * get_slow_factor()
			velocity.x = way.x
			velocity.z = way.z
		var tip_way := Vector3(cos(spin), 0.0, sin(spin))
		if _whirl_hit_left <= 0.0 and to.length() <= reach and to.normalized().angle_to(tip_way) < 0.45:
			_whirl_hit_left = WHIRL_HIT_GAP
			_strike_hero(global_position, reach, WHIRL_DAMAGE, WHIRL_KNOCKBACK, tip_way.cross(Vector3.UP))
	if fmod(move_time, 0.3) < delta:
		Fx.ring(get_parent(), global_position, reach, Fx.PALE, 0.25)
	if move_time >= WHIRL_WARNING + WHIRL_SECONDS:
		_whirl_left = WHIRL_COOLDOWN
		_end_move()


## Turns after where the commander will be when the hook lands.
func _track(delta: float) -> void:
	var cmd := _get_valid_commander() as Node3D
	if cmd == null:
		return
	var lead := Vector3.ZERO
	if cmd is CharacterBody3D:
		lead = (cmd as CharacterBody3D).velocity
		lead.y = 0.0
		lead *= (CAST_WARNING - move_time + CAST_FLIGHT) * CAST_LEAD
	var at := cmd.global_position + lead - global_position
	if Vector2(at.x, at.z).length_squared() < 0.01:
		return
	rotation.y = rotate_toward(rotation.y, atan2(at.x, at.z), CAST_TURN * delta)


## The chain lands down the line: a commander standing in it is dragged in, unless it dashes through.
func _hook() -> void:
	_sound(&"impact")
	var cmd := _get_valid_commander()
	if cmd == null:
		return
	var to := cmd.global_position - global_position
	to.y = 0.0
	var ahead := to.dot(_aim)
	if ahead < 0.0 or ahead > CAST_REACH * _size() or (to - _aim * ahead).length() > CAST_WIDTH * 0.5 + 0.35:
		return
	if not _strike_hero(cmd.global_position, 0.5, CAST_DAMAGE, 0.0):
		return
	_caught = true
	Fx.flash(get_parent(), cmd.global_position + Vector3.UP, Color(1.0, 0.75, 0.4), 2.2, 0.2)
	if cmd.has_method(&"apply_strong_pull"):
		var pull := maxf(0.0, to.length() - PULL_STOP)
		cmd.apply_strong_pull(global_position, 2.0 * pull / PULL_SECONDS, PULL_SECONDS, PULL_STOP)


func _tick_stomp() -> void:
	if _strikes == 0 and move_time >= STOMP_WARNING:
		_strikes = 1
		_land(global_position, STOMP_RADIUS * _size())
		_strike_hero(global_position, STOMP_RADIUS * _size(), STOMP_DAMAGE, 9.0)
	if move_time >= STOMP_WARNING + 0.9:
		_end_move()


func _land(at: Vector3, radius: float) -> void:
	_sound(&"impact")
	var holder := get_parent()
	Fx.flash(holder, at + Vector3.UP * 0.5, Fx.PALE, radius * 1.3, 0.2)
	Fx.cracks(holder, at, radius, 2.0)
	Fx.ring(holder, at, radius * 1.15, Fx.PALE, 0.45)
	Fx.spikes(holder, at, radius * 0.8, 10, 1.3, 0.04)
	Fx.shards(holder, at + Vector3.UP * 0.3, 14, 3.0, 0.35, 0.65)
	Fx.cloud(holder, at + Vector3.UP * 0.2, radius * 0.6, 16, 1.0, Fx.FROST)
	EventBus.screen_shake_requested.emit(0.45, &"cave_enemy")


func _clear_move() -> void:
	super()
	if is_instance_valid(_chain):
		_chain.queue_free()
	_chain = null


func _on_cut(id: StringName) -> void:
	if id == CAST or id == STOMP:
		_cast_left = CAST_COOLDOWN
	elif id == WHIRL:
		_whirl_left = WHIRL_COOLDOWN
