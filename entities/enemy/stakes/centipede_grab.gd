class_name CentipedeGrab
extends RefCounted
## The White Bone's own move. It rears up with its chest open, turning with the commander, then
## lunges. A strip on the ground shows the way it will go: it turns with it, stops a moment before
## the leap, and that is the time to get off it. Dodge and it ploughs into the ground, an opening.
## Caught, the commander is clamped in its chest and hauled away from the Fortress while the ribs
## squeeze; swinging the sword over and over tears him out, otherwise it spits him out at the end.
## SkeletalCentipede runs it: begin(), tick(), struggle(), cut().

enum Step { REAR, LUNGE, HOLD, MISS }

## (body) Height of the bar over the head of a held commander, in metres.
const METER_HEIGHT := 2.9
const METER_COLOR := Color(0.95, 0.85, 0.35)
const AIM := &"centipede_grab"
## Seconds of the leap the strip stays on screen for.
const AIM_FLIGHT := 0.2
## Degrees the front of the body tips: reared before the lunge, thrown forward in it, holding, and
## ploughed into the ground after a miss.
const REAR_PITCH := -24.0
## The draw back just before the leap: the cue to dodge.
const COCK_PITCH := -50.0
const COCK_TIME := 0.26
## How far back it draws to spring (body metres).
const COIL := 0.4
const LUNGE_PITCH := 13.0
const HOLD_PITCH := -12.0
const MISS_PITCH := 19.0
## How wide the ribs gape before the lunge (negative opens).
const GAPE := -0.85

var step := Step.REAR
var cooldown_left := 0.0

var _boss: SkeletalCentipede
var _since := 0.0
var _travelled := 0.0
var _held: Node3D
var _presses := 0
var _next_squeeze := 0.0
var _shake := 0.0
var _coiled := false
## Where the strip on the ground starts; INF when none is showing.
var _aim_from := Vector3.INF
var _meter: BossMeter
var _stars: Node3D
var _mouth := CylinderShape3D.new()
var _query := HitboxQuery.new(SkeletalCentipede.HIT_MASK)


func _init(boss: SkeletalCentipede) -> void:
	_boss = boss


func is_holding() -> bool:
	return is_instance_valid(_held)


func held() -> Node3D:
	return _held if is_holding() else null


func torn() -> float:
	return float(_presses) / _boss.cdata.grab_presses if is_holding() else 0.0


## A co-op player's copy: the bar over whom the server's own holds.
func show_held(who: Node3D, share: float) -> void:
	if who == null:
		if is_instance_valid(_meter):
			_meter.queue_free()
		_meter = null
		return
	if not is_instance_valid(_meter):
		_meter = BossMeter.open(_boss.get_parent(), who, METER_HEIGHT, &"hud.grab_struggle", METER_COLOR)
	_meter.set_fill(share)


func cool_down(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)


## Close enough, on its feet and not just tried.
func may_grab(cmd: Node3D) -> bool:
	if cooldown_left > 0.0 or cmd.get(&"is_dead") == true:
		return false
	var offset := (cmd.global_position - _boss.global_position).slide(Vector3.UP)
	# At one behind it turns first.
	return offset.length() <= _boss.cdata.grab_range and _boss._combo_forward().angle_to(offset) <= deg_to_rad(110.0)


## Returns how long the move lasts if nothing is caught.
func begin() -> float:
	var d := _boss.cdata
	cooldown_left = d.grab_cooldown
	_travelled = 0.0
	_presses = 0
	_shake = 0.0
	_coiled = false
	_enter(Step.REAR, 0.0)
	_show_aim()
	return d.grab_rear + d.grab_reach / d.grab_speed + d.grab_miss


func tick(time: float, delta: float) -> void:
	match step:
		Step.REAR:
			_tick_rear(time, delta)
		Step.LUNGE:
			_tick_lunge(time, delta)
		Step.HOLD:
			_tick_hold(time, delta)
		Step.MISS:
			var into := time - _since
			# Down hard, then slowly up again.
			var up := smoothstep(_boss.cdata.grab_miss - 0.45, _boss.cdata.grab_miss, into)
			_boss._pitch_body(lerpf(MISS_PITCH, 0.0, up))
			_boss._set_ribs_close(lerpf(GAPE * 0.3, 0.0, up))


func _tick_rear(time: float, delta: float) -> void:
	var d := _boss.cdata
	var share := clampf((time - _since) / (d.grab_rear * 0.6), 0.0, 1.0)
	var cock := smoothstep(d.grab_rear - COCK_TIME, d.grab_rear - 0.06, time - _since)
	_boss._pitch_body(lerpf(REAR_PITCH * smoothstep(0.0, 1.0, share), COCK_PITCH, cock))
	_boss._set_ribs_close(lerpf(GAPE * share, -1.0, cock))
	if time - _since >= d.grab_rear - COCK_TIME:
		if not _coiled:
			_coiled = true
			_boss._sfx.coil()
			_boss.flair.snap_dust(_boss.global_position)
		_boss._move_body(-_boss._combo_forward() * d.body(COIL) / COCK_TIME * delta)
	if time - _since < d.grab_rear - d.grab_lock:
		_turn_toward_commander(d.grab_turn_deg, delta)
		if _aim_from.is_finite():
			EventBus.telegraph_turned.emit(AIM, _aim_from, _boss._combo_forward())
	if time - _since >= d.grab_rear:
		_enter(Step.LUNGE, time)
		_boss._play_clip(SkeletalCentipede.CLIP_DASH_FRONT, 0.05, _boss._move_clip_speed)
		_boss._sfx.slash(false)


## The strip it will leap along, as long and wide as the jaws reach, filled as it gets there.
func _show_aim() -> void:
	var d := _boss.cdata
	_aim_from = _boss.global_position
	var length := d.body(d.grab_mouth - COIL) + d.grab_reach + d.grab_radius
	EventBus.melee_telegraph_started.emit(AIM, _aim_from, _boss._combo_forward(), length, 0.0, d.grab_radius * 2.0,
			(d.grab_rear + AIM_FLIGHT) / _boss._move_clip_speed)


func _hide_aim() -> void:
	if _aim_from.is_finite():
		EventBus.telegraph_cancelled.emit(AIM, _aim_from)
		_aim_from = Vector3.INF


func _tick_lunge(time: float, delta: float) -> void:
	var d := _boss.cdata
	_turn_toward_commander(d.grab_lunge_turn_deg, delta)
	_boss._pitch_body(lerpf(COCK_PITCH, LUNGE_PITCH, clampf((time - _since) / 0.1, 0.0, 1.0)))
	var run := minf(d.grab_speed * delta, d.grab_reach - _travelled)
	var blocked := _boss._move_body(_boss._combo_forward() * run)
	_travelled += run
	CentipedeFlair.burst(_boss.get_parent(), _boss.global_position + Vector3.UP * 0.2, 4, CentipedeFlair.DUST, 1.2,
			Vector2(1.0, 3.0), Vector3(0, -2, 0), 80.0, 0.4)
	var cmd := _in_the_mouth()
	if cmd != null and cmd.has_method(&"grab") and bool(cmd.call(&"grab", _boss)):
		_catch(cmd, time)
		return
	if blocked or _travelled >= d.grab_reach - 0.001:
		_miss(time)


## The commander, when the jaws are on him. A dodging one passes through.
func _in_the_mouth() -> Node3D:
	var d := _boss.cdata
	_mouth.radius = d.grab_radius
	_mouth.height = 2.5
	_query.set_exclude([_boss.get_rid()])
	_query.set_shape(_mouth)
	var at := _boss.global_position + _boss._combo_forward() * d.body(d.grab_mouth) + Vector3.UP * 1.25
	for target in _boss._valid_targets(_query.hit(_boss.get_world_3d().direct_space_state, Transform3D(Basis.IDENTITY, at))):
		if target.is_in_group(&"commander") and not target.get(&"is_dodging") == true:
			return target
	return null


func _catch(cmd: Node3D, time: float) -> void:
	var d := _boss.cdata
	_hide_aim()
	_held = cmd
	_enter(Step.HOLD, time)
	_next_squeeze = time + d.grab_squeeze
	_boss._move_duration = time + d.grab_hold
	_boss._pitch_body(HOLD_PITCH)
	_boss._set_ribs_close(1.0)
	_boss._play_clip(SkeletalCentipede.CLIP_WALK, 0.1, _boss._move_clip_speed)
	_boss._sfx.slash(true)
	EventBus.screen_shake_requested.emit(0.5, &"stomp")
	_meter = BossMeter.open(_boss.get_parent(), cmd, METER_HEIGHT, &"hud.grab_struggle", METER_COLOR)
	_carry()
	_hurt(d.grab_bite, 0.0)


func _tick_hold(time: float, delta: float) -> void:
	var d := _boss.cdata
	if not is_instance_valid(_held) or _held.get(&"is_dead") == true:
		_let_go(Vector3.ZERO)
		_boss._move_duration = time
		return
	# Something else took him off (a revive, a teleport): he is left where that put him.
	if _held.has_method(&"is_grabbed") and not _held.call(&"is_grabbed"):
		_held = null
		if _meter != null:
			_meter.queue_free()
			_meter = null
		_boss._move_duration = time
		return
	_turn_away(delta)
	_boss._move_body(_boss._combo_forward() * d.grab_drag_speed * delta)
	_shake = maxf(0.0, _shake - delta * 4.0)
	_boss._set_ribs_close(1.0 - _shake * 0.45)
	_carry()
	if time >= _next_squeeze:
		_next_squeeze += d.grab_squeeze
		_hurt(d.grab_squeeze_damage, 0.0)
	if time >= _boss._move_duration - 0.001 and is_holding():
		# Spat out in front.
		var cmd := _held
		_let_go(_boss._combo_forward() * d.grab_throw)
		_boss._strike_target(cmd, d.grab_spit, d.grab_throw, false, _boss._combo_forward())


## One swing of the sword from inside.
func struggle() -> void:
	if not is_holding():
		return
	var d := _boss.cdata
	_presses += 1
	_shake = 1.0
	if _meter != null:
		_meter.set_fill(float(_presses) / d.grab_presses)
	CentipedeFlair.burst(_boss.get_parent(), _held.global_position + Vector3.UP, 5, CentipedeFlair.BONE, 0.14,
			Vector2(2.0, 4.0), Vector3(0, -10, 0), 90.0, 0.2)
	if _presses < d.grab_presses:
		return
	var side := _boss._combo_forward().cross(Vector3.UP)
	_let_go(side * d.grab_throw)
	_boss._sfx.slash(true)
	# Torn open from inside, it reels.
	_miss(_boss._move_time)


func _miss(time: float) -> void:
	_enter(Step.MISS, time)
	_boss._move_duration = time + _boss.cdata.grab_miss
	_boss._play_clip(SkeletalCentipede.CLIP_IDLE, 0.1, 0.4)
	_boss.flair.snap_dust(_boss.global_position + _boss._combo_forward() * _boss.cdata.body(_boss.cdata.grab_mouth))
	_stars = BulwarkStakes.daze(_boss)


## The commander rides in the chest.
func _carry() -> void:
	var d := _boss.cdata
	_held.global_position = _boss.global_position + _boss._combo_forward() * d.body(d.grab_hold_at) \
			+ Vector3.UP * d.body(d.grab_hold_height)


## Drops him on the ground in front and throws him along fling.
func _let_go(fling: Vector3) -> void:
	var cmd := _held
	_held = null
	if _meter != null:
		_meter.queue_free()
		_meter = null
	# On the way out of the level he may have left the tree already.
	if not is_instance_valid(cmd) or not cmd.is_inside_tree():
		return
	var d := _boss.cdata
	var ground := _boss.global_position + _boss._combo_forward() * d.body(d.grab_mouth)
	cmd.global_position = Vector3(ground.x, _boss.global_position.y + 0.1, ground.z)
	if cmd.has_method(&"release_grab"):
		cmd.call(&"release_grab", fling)


func _hurt(damage: int, knockback: float) -> void:
	if not is_holding():
		return
	if _boss._strike_target(_held, damage, knockback, true):
		_boss.move_hit.emit(SkeletalCentipede.MOVE_GRAB, 0, [_held])


func _enter(next: Step, time: float) -> void:
	step = next
	_since = time


func _turn_toward_commander(degrees_per_second: float, delta: float) -> void:
	var cmd := _boss._get_valid_commander()
	if cmd == null:
		return
	var at := cmd.global_position
	if step == Step.REAR:
		# Ahead of a running commander: where he will be as the jaws get there.
		var d := _boss.cdata
		# Twice over: one running off is farther by the time the jaws get there.
		for pass_ in 2:
			var gap := maxf(0.0, (at - _boss.global_position).slide(Vector3.UP).length() - d.body(d.grab_mouth - COIL) - d.grab_radius)
			at = _boss.lead_commander(cmd, d.grab_lock + gap / d.grab_speed, d.grab_lead)
	var offset := (at - _boss.global_position).slide(Vector3.UP)
	if offset.length_squared() > 0.04:
		_boss.rotation.y = rotate_toward(_boss.rotation.y, atan2(offset.x, offset.z), deg_to_rad(degrees_per_second) * delta)


## Round to face away from the Fortress, so it hauls him out of the towers' reach.
func _turn_away(delta: float) -> void:
	if _boss.in_hazard_trial or _boss.in_hazard_room:
		return
	var fortress := _boss.get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress == null:
		return
	var away := (_boss.global_position - fortress.global_position).slide(Vector3.UP)
	if away.length_squared() > 0.04:
		_boss.rotation.y = rotate_toward(_boss.rotation.y, atan2(away.x, away.z), deg_to_rad(_boss.cdata.grab_drag_turn_deg) * delta)


func is_dazed() -> bool:
	return is_instance_valid(_stars)


## The move stops here, whatever it was doing.
func cut() -> void:
	_hide_aim()
	_let_go(Vector3.ZERO)
	if is_instance_valid(_stars):
		_stars.queue_free()
	_stars = null
	step = Step.REAR
	_boss._pitch_body(0.0)
