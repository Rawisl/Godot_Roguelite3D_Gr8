class_name BulwarkStakes
extends RefCounted
## The Gatebreaker's own moves. He throws the stakes off his back into the ground, then runs up to one
## and hammers it: the ground splits in a line from it toward the commander, then from every other stake
## still standing. Break the stake before the hammer comes down and he strikes at nothing and stands dazed.
## Below half health (or with his armour gone) he hammers a second stake right after the first.
## Bulwark runs it: pick() says which move is possible, begin() starts it, tick() runs on its
## _special_time, cut() ends it early.

const THROW := &"stake_throw"
const HAMMER := &"stake_hammer"
const THROW_ID := 22
const HAMMER_ID := 23
const COUNT := 3
const STAKE := preload("res://entities/enemy/stakes/siege_stake.tscn")
const CLIP_TAKE := &"melee/Melee_Block_Attack"
## Share of the wind-up at which the stake leaves his back.
const TAKE_SHARE := 0.35
const FLIGHT_ARC := 2.4
const THROW_RECOVERY := 0.45
## He judges the commander's run over about this many seconds, not by one frame of it: a sword step, a
## push or a quick turn does not throw his aim.
const WATCH_TIME := 0.12
## How near he expects a commander that runs at him to come.
const MEET_DISTANCE := 2.0
## Turning to his mark, in radians a second.
const AIM_TURN := 9.0
## A line to a stake that passes this close to it would run him through it.
const RUN_CLEARANCE := 1.2

enum Step { RUN, SWING, SPLIT, DAZED }


## One line of ground breaking open: warned at from, open at at (both on the step's clock).
class Crack extends RefCounted:
	var stake: SiegeStake
	var origin := Vector3.ZERO
	var way := Vector3.FORWARD
	var from := 0.0
	var at := 0.0
	var warned := false
	var front := 0.0
	var look: GroundSplit
	var damage := 0
	var hit: Array[Node3D] = []


var left := COUNT
var standing: Array[SiegeStake] = []
var throw_cooldown_left := 0.0
var hammer_cooldown_left := 0.0

var _boss: Bulwark
var _land := Vector3.ZERO
## The spot is picked and its ring shows.
var _locked := false
var _flight := 0.0
## The commander's run as he sees it, and where it was a frame ago.
var _run := Vector3.ZERO
var _seen := Vector3.INF
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flying: Node3D
var _taken := false
var _aim: SiegeStake
var _step := Step.RUN
var _step_start := 0.0
var _way := Vector3.FORWARD
var _origin := Vector3.ZERO
var _cracks: Array[Crack] = []
var _chained := false
var _stars: Node3D


func _init(boss: Bulwark) -> void:
	_boss = boss


## A fresh set on his back, nothing in the field.
func reset() -> void:
	clear_field()
	left = COUNT
	throw_cooldown_left = 0.0
	hammer_cooldown_left = 0.0
	_boss._gear.show_stakes(left)


func clear_field(quiet := false) -> void:
	for stake: Variant in standing:
		if is_instance_valid(stake) and (stake as SiegeStake).is_inside_tree():
			(stake as SiegeStake).crumble(quiet)
	standing.clear()


func cool_down(delta: float) -> void:
	throw_cooldown_left = maxf(0.0, throw_cooldown_left - delta)
	hammer_cooldown_left = maxf(0.0, hammer_cooldown_left - delta)


## Every frame: how the commander is moving.
func watch(delta: float) -> void:
	var cmd := _boss._get_valid_commander() if _boss.style == Bulwark.Style.MACE else null
	if cmd == null or delta <= 0.0:
		_seen = Vector3.INF
		_run = Vector3.ZERO
		return
	if _seen.is_finite():
		var top := float(cmd.call(&"get_move_speed")) if cmd.has_method(&"get_move_speed") else BossEnemy.LEAD_SPEED_MAX
		var now := (_flat(cmd.global_position - _seen) / delta).limit_length(top)
		_run = _run.lerp(now, 1.0 - exp(-delta / WATCH_TIME))
	_seen = cmd.global_position


## The stake move he would start now with the commander this far off, empty when neither is possible.
func pick(cmd: Node3D, distance: float) -> StringName:
	var d := _boss.data as BossData
	if hammer_cooldown_left <= 0.0 and _nearest(cmd) != null:
		return HAMMER
	if throw_cooldown_left <= 0.0 and left > 0 and distance >= d.stake_throw_min_distance \
			and distance <= d.stake_throw_max_distance and _can_catch(cmd):
		return THROW
	return &""


func begin(move: StringName, from_ai: bool) -> void:
	if move == THROW:
		_begin_throw(from_ai)
	else:
		_begin_hammer(from_ai)


func tick(delta: float) -> void:
	if _boss._special == THROW:
		_tick_throw(delta * _boss._combo_speed())
	else:
		_tick_hammer(delta)


## Whatever was running stops here. A stake still in his hand goes back on his back.
func cut() -> void:
	if _boss._gear != null:
		_boss._gear.drop_stake()
		_boss._gear.show_stakes(left)
	if is_instance_valid(_flying):
		_flying.queue_free()
	_flying = null
	if _locked:
		_locked = false
		EventBus.telegraph_cancelled.emit(&"stomp", _land)
	for crack in _cracks:
		if crack.look != null:
			crack.look.finish()
		elif crack.warned:
			EventBus.telegraph_cancelled.emit(&"stab", crack.origin)
	_cracks.clear()
	if is_instance_valid(_stars):
		_stars.queue_free()
	_stars = null
	_aim = null


# --- The throw ---------------------------------------------------------------------------------

func _begin_throw(from_ai: bool) -> void:
	var d := _boss.data as BossData
	var cmd := _boss._get_valid_commander()
	if left <= 0 or cmd == null:
		return
	_boss._begin_special(THROW, THROW_ID, from_ai)
	throw_cooldown_left = d.stake_throw_cooldown
	_taken = false
	_locked = false
	_land = _landing(cmd)
	var speed := _boss._combo_speed()
	_boss.attack_step_started.emit(THROW_ID, &"STAKE_WINDUP", CLIP_TAKE, d.stake_throw_windup / speed)
	_boss._play_special_clip(CLIP_TAKE, speed * Bulwark.BASH_CLIP_IMPACT / maxf(0.1, d.stake_throw_windup), 0.2)


## Follows the commander, then picks the spot and shows it.
func _take_aim(delta: float) -> void:
	var d := _boss.data as BossData
	var cmd := _boss._get_valid_commander()
	if not _locked:
		if cmd != null:
			_land = _landing(cmd)
		if _boss._special_time >= d.stake_aim_time:
			_locked = true
			EventBus.telegraph_started.emit(&"stomp", _land, d.stake_radius,
					(d.stake_throw_windup + _flight - _boss._special_time) / _boss._combo_speed())
	_boss.rotation.y = rotate_toward(_boss.rotation.y, _yaw_to(_land), AIM_TURN * delta)
	_boss._special_forward = _boss._combo_forward()


## A commander that will be out of reach before the stake lands is not worth one.
func _can_catch(cmd: Node3D) -> bool:
	return _ahead(cmd, 0.0).length() <= (_boss.data as BossData).stake_reach


## Where the commander will be when the stake comes down, seen from him, time seconds into the throw.
## One that runs at him stops in front of him, it does not run through him.
func _ahead(cmd: Node3D, time: float) -> Vector3:
	var d := _boss.data as BossData
	var here := _flat(cmd.global_position - _boss.global_position)
	var offset := here
	for i in 3:
		_flight = maxf(d.stake_flight_time, offset.length() / d.stake_fly_speed)
		var seconds := (d.stake_throw_windup + _flight - time) / _boss._combo_speed()
		var way := _run * seconds * d.stake_ahead
		var from := Vector2(here.x, here.z)
		var met := Geometry2D.segment_intersects_circle(from, from + Vector2(way.x, way.z), Vector2.ZERO, MEET_DISTANCE)
		if from.length() <= MEET_DISTANCE:
			# There already: whatever is left of its run at him ends here.
			var out := here.normalized()
			way -= out * minf(way.dot(out), 0.0)
		elif met >= 0.0:
			way *= met
		offset = here + way
	return offset


## The spot itself: within reach and clear of the other stakes.
func _landing(cmd: Node3D) -> Vector3:
	var d := _boss.data as BossData
	var offset := _ahead(cmd, _boss._special_time)
	if offset.length() < 0.1:
		offset = _boss._combo_forward()
	var at := _boss.global_position + offset.normalized() * clampf(offset.length(), d.stake_throw_min_distance, d.stake_reach)
	for stake: Variant in standing:
		if not is_instance_valid(stake) or (stake as SiegeStake).is_dead:
			continue
		var gap := _flat(at - (stake as SiegeStake).global_position)
		if gap.length() < d.stake_apart:
			var side := gap.normalized() if gap.length() > 0.1 else offset.normalized().cross(Vector3.UP)
			at = (stake as SiegeStake).global_position + side * d.stake_apart
			at.y = _boss.global_position.y
	return _boss._clamp_to_navmesh(at)


func _tick_throw(delta: float) -> void:
	var d := _boss.data as BossData
	var time := _boss._special_time
	if time < d.stake_throw_windup:
		_take_aim(delta)
	if not _taken and time >= d.stake_throw_windup * TAKE_SHARE:
		_taken = true
		_boss._gear.show_stakes(left - 1)
		_boss._gear.hold_stake()
	var out := time - d.stake_throw_windup
	if out < 0.0:
		return
	if _boss._special_hits_done == 0:
		_boss._special_hits_done = 1
		left -= 1
		_from = _boss._gear.drop_stake(_boss.global_position + Vector3.UP * 2.0)
		_flying = BossLooks.piece(BossLooks.parts(&"gatebreaker").weapon_piece, BossLooks.material(&"gatebreaker", "_parts"))
		_boss.get_parent().add_child(_flying)
		EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"axe_throw")
		if _boss.anim_player != null:
			_boss.anim_player.speed_scale = _boss._combo_speed()
	if out < _flight:
		_fly(out / _flight)
		return
	if _boss._special_hits_done == 1:
		_boss._special_hits_done = 2
		_plant()
		# The blast may have ended the move.
		if _boss._special != THROW:
			return
	if out >= _flight + THROW_RECOVERY:
		_boss._finish_special()


## Point first along its arc, upright by the time it lands.
func _fly(share: float) -> void:
	var at := _from.lerp(_land, share) + Vector3.UP * sin(share * PI) * FLIGHT_ARC
	var next := _from.lerp(_land, share + 0.02) + Vector3.UP * sin((share + 0.02) * PI) * FLIGHT_ARC
	var up := (at - next).normalized().lerp(Vector3.UP, share * share).normalized()
	_flying.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), at)


func _plant() -> void:
	var d := _boss.data as BossData
	_locked = false
	if is_instance_valid(_flying):
		_flying.queue_free()
	_flying = null
	var stake := STAKE.instantiate() as SiegeStake
	stake.data.base_hp = maxi(roundi(_boss.health.max_hp * d.stake_hp), 40)
	stake.blows_left = d.stake_blows
	stake.in_hazard_room = _boss.in_hazard_room
	stake.position = _land
	_boss.get_parent().add_child(stake)
	stake.global_position = _land
	standing.append(stake)
	# Time to get to it and break it.
	hammer_cooldown_left = maxf(hammer_cooldown_left, d.hammer_first_delay)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"bash")
	EventBus.screen_shake_requested.emit(0.3, &"stomp")
	CentipedeFlair.burst(_boss.get_parent(), _land + Vector3.UP * 0.2, 16, CentipedeFlair.DUST, 1.3, Vector2(1.5, 4.5),
			Vector3(0, -2, 0), 80.0, 0.5)
	var hits: Array[Node3D] = []
	for target in _boss._query_stomp(_land, d.stake_radius):
		if target.has_method(&"take_damage") and _boss._is_target_valid(target) \
				and _boss._apply_combo_hit(target, d.stake_damage, d.stake_knockback):
			hits.append(target)
	_boss.attack_hit.emit(THROW_ID, &"STAKE_LAND", hits)


# --- The hammer --------------------------------------------------------------------------------

## The nearest stake in reach whose split could get to the commander.
func _nearest(cmd: Node3D, but: SiegeStake = null) -> SiegeStake:
	var d := _boss.data as BossData
	standing = standing.filter(func(stake: Variant) -> bool: return is_instance_valid(stake) and not stake.is_dead)
	var best: SiegeStake = null
	var best_distance := d.hammer_reach
	for stake in standing:
		if stake == but or (cmd != null and _flat(cmd.global_position - stake.global_position).length() > d.split_length):
			continue
		var distance := _flat(stake.global_position - _boss.global_position).length()
		if distance <= best_distance:
			best = stake
			best_distance = distance
	return best


func _begin_hammer(from_ai: bool, but: SiegeStake = null) -> void:
	var d := _boss.data as BossData
	var cmd := _boss._get_valid_commander()
	var stake := _nearest(cmd, but)
	if stake == null:
		return
	_boss._begin_special(HAMMER, HAMMER_ID, from_ai)
	hammer_cooldown_left = d.hammer_cooldown
	_chained = but != null
	_aim = stake
	_from = _boss.global_position
	_to = stand_for(stake.global_position, _boss.get_stomp_forward_offset(), cmd)
	_step = Step.RUN
	_step_start = 0.0
	var seconds := _run_time()
	if seconds > 0.05:
		_boss.rotation.y = _yaw_to(_to)
		_boss.attack_step_started.emit(HAMMER_ID, &"HAMMER_RUN", Bulwark.CLIP_CHARGE_RUN, seconds / _boss._combo_speed())
		_boss._play_special_clip(Bulwark.CLIP_CHARGE_RUN, Bulwark.RUSH_CLIP_SPEED * 0.75 * _boss._combo_speed())
		EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"charge")


## Where he stands with something in the field an arm's length in front of him. Behind it as the
## commander sees it, unless running there would take him through it.
func stand_for(at: Vector3, arm: float, cmd: Node3D) -> Vector3:
	var here := _flat(_boss.global_position - at)
	var near := at + (here.normalized() if here.length() > 0.1 else -_boss._combo_forward()) * arm
	near.y = _boss.global_position.y
	if cmd == null:
		return _boss._clamp_to_navmesh(near)
	var behind := _flat(at - cmd.global_position)
	if behind.length() < 0.1:
		return _boss._clamp_to_navmesh(near)
	var far := at + behind.normalized() * arm
	far.y = _boss.global_position.y
	var closest := Geometry3D.get_closest_point_to_segment(at, _boss.global_position, far)
	var walkable := _flat(_boss._clamp_to_navmesh(far) - far).length() < 0.5
	return far if walkable and _flat(closest - at).length() > RUN_CLEARANCE else _boss._clamp_to_navmesh(near)


func _run_time() -> float:
	return _flat(_to - _from).length() / maxf(1.0, (_boss.data as BossData).hammer_run_speed)


func _tick_hammer(delta: float) -> void:
	var d := _boss.data as BossData
	var into := _boss._special_time - _step_start
	match _step:
		Step.RUN:
			if not is_instance_valid(_aim) or _aim.is_dead:
				_boss._finish_special()
				return
			var share := clampf(into / maxf(0.01, _run_time()), 0.0, 1.0)
			var motion := _flat(_from.lerp(_to, share) - _boss.global_position)
			if motion.length_squared() > 0.000001:
				_boss.move_and_collide(motion)
			if share >= 1.0:
				_swing()
		Step.SWING:
			if into >= d.hammer_windup:
				_strike()
		Step.SPLIT:
			for crack: Crack in _cracks.duplicate():
				_tick_crack(crack, into, delta * _boss._combo_speed())
				# The hit may have ended the move.
				if _boss._special != HAMMER:
					return
			if into >= d.hammer_recovery and _cracks.is_empty():
				_after_split()
		Step.DAZED:
			if into >= d.hammer_miss_time:
				_boss._finish_special()


func _next(step: Step) -> void:
	_step = step
	_step_start = _boss._special_time


## Lifts the hammer; the line the ground will split along is fixed and drawn now.
func _swing() -> void:
	var d := _boss.data as BossData
	_next(Step.SWING)
	_origin = Vector3(_aim.global_position.x, _boss.global_position.y, _aim.global_position.z)
	_boss.rotation.y = _yaw_to(_origin)
	_boss._special_forward = _boss._combo_forward()
	_way = _way_from(_origin, d.hammer_windup, d.split_ahead)
	var speed := _boss._combo_speed()
	EventBus.melee_telegraph_started.emit(&"stab", _origin, _way, d.split_length, 0.0, d.split_width, d.hammer_windup / speed)
	_boss.attack_step_started.emit(HAMMER_ID, &"HAMMER_WINDUP", Bulwark.CLIP_SLAM_2H, d.hammer_windup / speed)
	_boss._play_special_clip(Bulwark.CLIP_SLAM_2H, speed * Bulwark.STOMP_CLIP_IMPACT / maxf(0.1, d.hammer_windup))
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"downswing")


## From a stake toward where the commander will be.
func _way_from(origin: Vector3, seconds: float, share: float) -> Vector3:
	var cmd := _boss._get_valid_commander()
	if cmd == null:
		return _boss._combo_forward()
	var ahead := _boss.lead_commander(cmd, seconds / _boss._combo_speed(), share)
	var offset := _flat(ahead - origin)
	return offset.normalized() if offset.length() > 0.3 else _boss._combo_forward()


func _strike() -> void:
	var d := _boss.data as BossData
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"impact")
	if not is_instance_valid(_aim) or _aim.is_dead:
		_miss()
		return
	_next(Step.SPLIT)
	EventBus.boss_slam_impacted.emit(_origin, d.stake_radius)
	EventBus.screen_shake_requested.emit(d.stomp_screen_shake, &"stomp")
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"bash")
	_aim.drive()
	_boss.anim_player.speed_scale = _boss._combo_speed()
	_boss.attack_step_started.emit(HAMMER_ID, &"GROUND_SPLIT", Bulwark.CLIP_SLAM_2H, d.hammer_recovery / _boss._combo_speed())
	var crack := Crack.new()
	crack.stake = _aim
	crack.origin = _origin
	crack.way = _way
	crack.warned = true
	crack.damage = d.split_damage
	_cracks.append(crack)
	var next := 0.0
	var cmd := _boss._get_valid_commander()
	for stake: Variant in standing:
		if not is_instance_valid(stake) or stake == _aim or (stake as SiegeStake).is_dead or cmd == null \
				or _flat(cmd.global_position - (stake as SiegeStake).global_position).length() > d.split_length:
			continue
		var echo := Crack.new()
		echo.stake = stake
		echo.from = next
		echo.at = next + d.echo_lead
		echo.damage = d.echo_damage
		_cracks.append(echo)
		next += d.echo_gap


## Nothing under the hammer: it sticks in the ground and he stands dazed over it.
func _miss() -> void:
	var d := _boss.data as BossData
	_next(Step.DAZED)
	EventBus.telegraph_cancelled.emit(&"stab", _origin)
	EventBus.screen_shake_requested.emit(0.3, &"stomp")
	_boss.attack_step_started.emit(HAMMER_ID, &"HAMMER_MISS", Bulwark.CLIP_SLAM_2H, d.hammer_miss_time / _boss._combo_speed())
	# Hauling at the stuck hammer: he is dazed, not stopped.
	var player := _boss.anim_player
	if player != null and player.has_animation(Bulwark.CLIP_SLAM_2H):
		player.speed_scale = _boss._combo_speed()
		player.play(BulwarkMarch.reel_clip(player, Bulwark.CLIP_SLAM_2H, Bulwark.STOMP_CLIP_IMPACT, &"tug",
				BulwarkTremor.TUG_SWAY, BulwarkTremor.TUG_TIME), 0.2)
	_stars = daze(_boss)


## Stars round the head of a boss bent over what he missed. The caller frees them.
static func daze(boss: Node3D) -> Node3D:
	var stars := StunStars.new()
	stars.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	boss.add_child(stars)
	stars.position = Vector3(0.0, 1.9, 1.5)
	return stars


## Warns, then runs the crack out along its line and hurts what stands over it as it passes.
func _tick_crack(crack: Crack, into: float, step: float) -> void:
	var d := _boss.data as BossData
	if not _boss.is_inside_tree() or into < crack.from:
		return
	if not crack.warned:
		# Broken in time: it stays quiet.
		if not is_instance_valid(crack.stake) or crack.stake.is_dead:
			_cracks.erase(crack)
			return
		crack.warned = true
		crack.origin = Vector3(crack.stake.global_position.x, _boss.global_position.y, crack.stake.global_position.z)
		crack.way = _way_from(crack.origin, d.echo_lead, d.echo_ahead)
		crack.stake.quiver(d.echo_lead / _boss._combo_speed())
		EventBus.melee_telegraph_started.emit(&"stab", crack.origin, crack.way, d.split_length, 0.0, d.split_width,
				d.echo_lead / _boss._combo_speed())
	if into < crack.at:
		return
	if crack.look == null:
		# Broken while it shook: its line stays shut.
		if crack.at > 0.0 and (not is_instance_valid(crack.stake) or crack.stake.is_dead):
			EventBus.telegraph_cancelled.emit(&"stab", crack.origin)
			_cracks.erase(crack)
			return
		crack.look = GroundSplit.new()
		_boss.get_parent().add_child(crack.look)
		crack.look.global_transform = Transform3D(Basis(Vector3.UP, atan2(crack.way.x, crack.way.z)), crack.origin)
		crack.look.setup(d.split_length, d.split_width)
		if crack.at > 0.0:
			EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"impact")
			EventBus.screen_shake_requested.emit(0.25, &"stomp")
	var from := crack.front
	crack.front = minf(from + d.split_speed * step, d.split_length)
	crack.look.reach(crack.front)
	var height := d.swing_hit_height
	_boss._stab_shape.size = Vector3(d.split_width, height, crack.front - from)
	_boss._swing_query.set_shape(_boss._stab_shape)
	var middle := crack.origin + crack.way * (from + crack.front) * 0.5 + Vector3.UP * height * 0.5
	for target in _boss._swing_query.hit(_boss.get_world_3d().direct_space_state,
			Transform3D(Basis.looking_at(crack.way, Vector3.UP), middle)):
		if crack.hit.has(target) or not target.has_method(&"take_damage") or not _boss._is_target_valid(target):
			continue
		crack.hit.append(target)
		if _boss._apply_combo_hit(target, crack.damage, d.split_knockback):
			_boss.attack_hit.emit(HAMMER_ID, &"GROUND_SPLIT", [target])
			if _boss._special != HAMMER:
				return
	if crack.front >= d.split_length:
		crack.look.finish()
		_cracks.erase(crack)


func _after_split() -> void:
	var last := _aim if is_instance_valid(_aim) else null
	if not _chained and _is_angry() and _nearest(_boss._get_valid_commander(), last) != null:
		_begin_hammer(_boss._special_from_ai, last)
		return
	_boss._finish_special()


## His second half: at wave 5 he has no armour to lose, so his health tells.
func _is_angry() -> bool:
	return _boss.get_hp_fraction() < (_boss.data as BossData).stake_chain_hp or (_boss.phase_broken and not _boss.armorless)


func _yaw_to(point: Vector3) -> float:
	var offset := _flat(point - _boss.global_position)
	return atan2(offset.x, offset.z) if offset.length_squared() > 0.01 else _boss.rotation.y


static func _flat(offset: Vector3) -> Vector3:
	return Vector3(offset.x, 0.0, offset.z)
