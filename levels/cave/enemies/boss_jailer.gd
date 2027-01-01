extends "res://levels/cave/enemies/two_head_boss.gd"
## Cai Nguc, the jailer. Close in it cleaves and swings; at a distance it casts its grapnel down a
## line, drags the commander it hooks to its feet and stamps. While the chain whirls overhead it
## follows the commander and leads its run; the line shows, fixed, only for the last moment before
## the throw. Dash through it, or cut across it late. Hooked, the commander gets its dash back as it
## lands at the jailer's feet: the stamp reaches further than it can run, not than it can dash. Up close, when the hook is spent, it lets the
## chain out round itself and walks on the commander inside the whirl.

const Chain := preload("res://levels/cave/enemies/chain_fx.gd")
const BossFx := preload("res://levels/cave/enemies/boss_fx.gd")

const CAST := &"jailer_chain"
const STOMP := &"jailer_stomp"
const CLEAVE := &"jailer_cleave"
const WHIRL := &"jailer_whirl"


var _cast_left := 2.0
var _whirl_left := 6.0
var _whirl_hit_left := 0.0
var _cleaved := false
var _aim := Vector3.FORWARD
var _caught := false
var _phase_time := 0.0
var _chain: Chain
var _locked := false

static var _jailer_data_defaults: CaveJailerBossData

## This boss's numbers, from its data (CaveJailerBossData). The defaults when the data is of another kind,
## as in a preview or a test.
func _jailer_data() -> CaveJailerBossData:
	if data is CaveJailerBossData:
		return data as CaveJailerBossData
	if _jailer_data_defaults == null:
		_jailer_data_defaults = CaveJailerBossData.new()
	return _jailer_data_defaults


func _tick_cooldowns(delta: float) -> void:
	_cast_left = maxf(0.0, _cast_left - delta)
	_whirl_left = maxf(0.0, _whirl_left - delta)


func _pick_move(cmd: Node3D, distance: float) -> StringName:
	var size := _size()
	if _whirl_left <= 0.0 and _cast_left > 0.0 and distance <= _jailer_data().whirl_pick * size:
		return WHIRL
	if distance <= _two_head_data().swing_reach * size:
		if not is_in_front(cmd):
			return SWING
		return SWING if _cleaved else CLEAVE
	if _cast_left <= 0.0 and distance >= _jailer_data().cast_min * size and distance <= _jailer_data().cast_reach * size:
		return CAST
	return &""


func _begin(id: StringName, _target: Node3D) -> void:
	match id:
		SWING:
			_cleaved = false
			_swing_color = BossFx.EMBER
			_swing_mist = BossFx.SMOKE
			_begin_swing()
		CLEAVE:
			_cleaved = true
			_spot = _ahead(_jailer_data().cleave_ahead * _size())
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / _jailer_data().cleave_warning)
			_sound(&"downswing")
			_warn_circle(CLEAVE, _spot, _jailer_data().cleave_radius * _size(), _jailer_data().cleave_warning)
		WHIRL:
			_whirl_hit_left = 0.0
			_chain = Chain.new()
			add_child(_chain)
			play_anim(CHOP_CLIP, CHOP_CLIP_HIT / _jailer_data().whirl_warning)
			_sound(&"slash")
			_warn_circle(WHIRL, global_position, _jailer_data().whirl_reach * _size(), _jailer_data().whirl_warning)
		CAST:
			_aim = _facing()
			_caught = false
			_locked = false
			_chain = Chain.new()
			add_child(_chain)
			play_anim(CHOP_CLIP, CHOP_CLIP_HIT / _jailer_data().cast_warning)
			_sound(&"slash")


func _tick_move(_delta: float) -> void:
	match move:
		SWING:
			_tick_swing()
		CLEAVE:
			if _strikes == 0 and move_time >= _jailer_data().cleave_warning:
				_strikes = 1
				_land(_spot, _jailer_data().cleave_radius * _size())
				_strike_hero(_spot, _jailer_data().cleave_radius * _size(), _jailer_data().cleave_damage, 7.0)
				if not _at_hero:
					_execute_melee_strike()
			if move_time >= _jailer_data().cleave_warning + 0.8:
				_end_move()
		CAST:
			_tick_cast()
		WHIRL:
			_tick_whirl(_delta)
		STOMP:
			_tick_stomp()


func _tick_cast() -> void:
	var from := _hand_position(&"handslot.l")
	var end := global_position + _aim * _jailer_data().cast_reach * _size() + Vector3.UP
	if move_time < _jailer_data().cast_warning:
		# The chain swings round overhead while it is wound up, faster as the throw nears.
		var turn := move_time * (9.0 + 8.0 * move_time / _jailer_data().cast_warning)
		_chain.span(from, from + Vector3(cos(turn) * 1.4, 0.9, sin(turn) * 1.4))
		if move_time < _jailer_data().cast_warning - _jailer_data().cast_lock:
			_track(get_physics_process_delta_time())
		elif not _locked:
			_locked = true
			_aim = _facing()
			_warn_line(CAST, _aim, _jailer_data().cast_reach * _size(), _jailer_data().cast_width, _jailer_data().cast_warning - move_time)
		return
	var out := clampf((move_time - _jailer_data().cast_warning) / _jailer_data().cast_flight, 0.0, 1.0)
	_chain.span(from, from.lerp(end, out))
	if out < 1.0:
		return
	if _strikes == 0:
		_strikes = 1
		_cast_left = _jailer_data().cast_cooldown_broken if phase_broken else _jailer_data().cast_cooldown
		_hook()
	if _caught:
		var cmd := _get_valid_commander()
		if cmd != null:
			_chain.span(from, cmd.global_position + Vector3.UP)
			_haul(cmd)
		if move_time >= _jailer_data().cast_warning + _jailer_data().cast_flight + _jailer_data().pull_seconds:
			_chain.hide_all()
			_free_dash(cmd)
			move = STOMP
			move_time = 0.0
			_strikes = 0
			play_anim(SLAM_CLIP, SLAM_CLIP_HIT / _jailer_data().jailer_stomp_warning)
			_sound(&"downswing")
			_warn_circle(STOMP, global_position, _jailer_data().jailer_stomp_radius, _jailer_data().jailer_stomp_warning)
		return
	# Missed: it hauls the chain back in.
	var back := clampf((move_time - _jailer_data().cast_warning - _jailer_data().cast_flight) / 0.45, 0.0, 1.0)
	_chain.span(from, end.lerp(from, back))
	if back >= 1.0:
		_end_move()


## The chain out round it at waist height, the jailer walking on the commander inside it. It hits
## what the chain passes over, no more often than whirl_hit_gap.
func _tick_whirl(delta: float) -> void:
	var hand := _hand_position(&"handslot.l")
	var reach := _jailer_data().whirl_reach * _size()
	var spin := move_time * TAU * _jailer_data().whirl_turns * clampf(move_time / _jailer_data().whirl_warning, 0.35, 1.0)
	# The hook's points, not the last link, reach the edge of the warned ring.
	var length := lerpf(1.2, reach - Chain.HOOK_LENGTH, clampf(move_time / _jailer_data().whirl_warning, 0.0, 1.0))
	var tip := global_position + Vector3(cos(spin), 0.0, sin(spin)) * length + Vector3.UP * 1.0
	_chain.span(hand, tip)
	var model := get_node(^"Model") as Node3D
	if move_time >= _jailer_data().whirl_warning:
		# The body turns with the chain, its arm on it, taking the turn up over the first moments.
		var to_chain := angle_difference(rotation.y, PI * 0.5 - spin)
		# Held within half a turn, so a whirl cut short eases back the short way.
		model.rotation.y = wrapf(lerp_angle(model.rotation.y, to_chain,
				clampf((move_time - _jailer_data().whirl_warning) / 0.25, 0.0, 1.0)), -PI, PI)
	if move_time < _jailer_data().whirl_warning:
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
			var way := to.normalized() * _jailer_data().whirl_walk * get_slow_factor()
			velocity.x = way.x
			velocity.z = way.z
		var tip_way := Vector3(cos(spin), 0.0, sin(spin))
		if _whirl_hit_left <= 0.0 and to.length() <= reach and to.normalized().angle_to(tip_way) < 0.45:
			_whirl_hit_left = _jailer_data().whirl_hit_gap
			_strike_hero(global_position, reach, _jailer_data().whirl_damage, _jailer_data().whirl_knockback, tip_way.cross(Vector3.UP))
	if fmod(move_time, 0.3) < delta:
		Fx.ring(get_parent(), global_position, reach, BossFx.EMBER, 0.25)
	# The hook drags along the floor.
	if fmod(move_time, 0.08) < delta:
		BossFx.sparks(get_parent(), Vector3(tip.x, global_position.y + 0.25, tip.z), 5, 0.8,
				Vector3(-sin(spin), 0.0, cos(spin)) * 1.8)
	if move_time >= _jailer_data().whirl_warning + _jailer_data().whirl_seconds:
		_whirl_left = _jailer_data().whirl_cooldown
		_keep_turn()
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
		lead *= (_jailer_data().cast_warning - move_time + _jailer_data().cast_flight) * _jailer_data().cast_lead
	var at := cmd.global_position + lead - global_position
	if Vector2(at.x, at.z).length_squared() < 0.01:
		return
	rotation.y = rotate_toward(rotation.y, atan2(at.x, at.z), _jailer_data().cast_turn * delta)


## The chain lands down the line: a commander standing in it is dragged in, unless it dashes through.
## It is thrown, so it cannot be parried.
func _hook() -> void:
	_sound(&"impact")
	BossFx.sparks(get_parent(), global_position + _aim * _jailer_data().cast_reach * _size() + Vector3.UP * 0.6, 14, 1.8, _aim)
	var cmd := _get_valid_commander()
	if cmd == null:
		return
	var to := cmd.global_position - global_position
	to.y = 0.0
	var ahead := to.dot(_aim)
	if ahead < 0.0 or ahead > _jailer_data().cast_reach * _size() or (to - _aim * ahead).length() > _jailer_data().cast_width * 0.5 + 0.35:
		return
	_thrown = true
	var caught := _strike_hero(cmd.global_position, 0.5, _jailer_data().cast_damage, 0.0)
	_thrown = false
	if not caught:
		return
	_caught = true
	Fx.flash(get_parent(), cmd.global_position + Vector3.UP, Color(1.0, 0.75, 0.4), 2.2, 0.2)
	BossFx.sparks(get_parent(), cmd.global_position + Vector3.UP, 16, 1.6, -_aim)


## Hauls the hooked commander in so it is at pull_stop as the pull ends. Topped up every tick, by as
## much as it runs, so running against the chain does not leave it halfway out of the stamp.
func _haul(cmd: Node3D) -> void:
	if not cmd.has_method(&"apply_strong_pull"):
		return
	var left := _jailer_data().cast_warning + _jailer_data().cast_flight + _jailer_data().pull_seconds - move_time
	var pull := _flat_distance(cmd.global_position) - _jailer_data().pull_stop
	if pull <= 0.0:
		return
	var run: float = cmd.get_move_speed() if cmd.has_method(&"get_move_speed") else 0.0
	cmd.apply_strong_pull(global_position, pull / maxf(left, 0.05) + run, 0.1, _jailer_data().pull_stop)


## A dash spent on the hook comes back, so there is always an answer to the stamp.
func _free_dash(cmd: Node3D) -> void:
	if cmd == null or not cmd.has_method(&"ready_dodge_now"):
		return
	cmd.ready_dodge_now()


func _tick_stomp() -> void:
	if _strikes == 0 and move_time >= _jailer_data().jailer_stomp_warning:
		_strikes = 1
		_land(global_position, _jailer_data().jailer_stomp_radius)
		_strike_hero(global_position, _jailer_data().jailer_stomp_radius, _jailer_data().jailer_stomp_damage, 9.0)
	if move_time >= _jailer_data().jailer_stomp_warning + 0.9:
		_end_move()


func _land(at: Vector3, radius: float) -> void:
	_sound(&"impact")
	BossFx.iron_blow(get_parent(), at, radius)
	EventBus.screen_shake_requested.emit(0.45, &"cave_boss")


func _clear_move() -> void:
	super()
	if is_instance_valid(_chain):
		_chain.queue_free()
	_chain = null


func _on_cut(id: StringName) -> void:
	if id == CAST or id == STOMP:
		_cast_left = _jailer_data().cast_cooldown
	elif id == WHIRL:
		_whirl_left = _jailer_data().whirl_cooldown
