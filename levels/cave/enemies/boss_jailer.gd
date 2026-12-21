extends "res://levels/cave/enemies/two_head_boss.gd"
## Cai Nguc, the jailer. Close in it cleaves and swings; at a distance it casts its chain down a
## line, drags the commander it hooks to its feet and stamps. Step off the line, or dash through it.

const Chain := preload("res://levels/cave/enemies/chain_fx.gd")

const CAST := &"jailer_chain"
const STOMP := &"jailer_stomp"
const CLEAVE := &"jailer_cleave"

const CAST_MIN := 4.5
const CAST_REACH := 14.0
const CAST_WIDTH := 1.6
const CAST_WARNING := 1.0
const CAST_FLIGHT := 0.18
const CAST_DAMAGE := 0.6
const CAST_COOLDOWN := 8.0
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

var _cast_left := 2.0
var _cleaved := false
var _aim := Vector3.FORWARD
var _caught := false
var _phase_time := 0.0
var _chain: Chain


func _tick_cooldowns(delta: float) -> void:
	_cast_left = maxf(0.0, _cast_left - delta)


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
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
		CAST:
			_aim = _facing()
			_caught = false
			_chain = Chain.new()
			add_child(_chain)
			play_anim(CHOP_CLIP, CHOP_CLIP_HIT / CAST_WARNING)
			_sound(&"slash")
			_warn_line(CAST, _aim, CAST_REACH * _size(), CAST_WIDTH, CAST_WARNING)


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
		STOMP:
			_tick_stomp()


func _tick_cast() -> void:
	var from := _hand_position(&"handslot.l")
	var end := global_position + _aim * CAST_REACH * _size() + Vector3.UP
	if move_time < CAST_WARNING:
		# The chain swings round overhead while it is wound up.
		var turn := move_time * 11.0
		_chain.span(from, from + Vector3(cos(turn) * 1.3, 0.9, sin(turn) * 1.3))
		return
	var out := clampf((move_time - CAST_WARNING) / CAST_FLIGHT, 0.0, 1.0)
	_chain.span(from, from.lerp(end, out))
	if out < 1.0:
		return
	if _strikes == 0:
		_strikes = 1
		_cast_left = CAST_COOLDOWN
		_hook()
	if _caught:
		var cmd := _get_valid_commander()
		if cmd != null:
			_chain.span(from, cmd.global_position + Vector3.UP)
		if move_time >= CAST_WARNING + CAST_FLIGHT + PULL_SECONDS:
			_chain.multimesh.visible_instance_count = 0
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
