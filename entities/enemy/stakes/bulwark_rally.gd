class_name BulwarkRally
extends RefCounted
## The Butcher's own move. He springs back, whirls the great axe over his head and lets it fly at
## the commander; it follows. A swing or a skill aimed at it sends it back to him. He catches it and
## throws again, this time swinging it round to come at the commander's flank, then round the other
## side. The last one sent back hits him: he reels, the axe knocked away. Missed, it cuts and comes
## home; a dodge lets it pass. So the commander may keep striking, but must turn to meet the axe:
## swings left on him do not catch the ones from the side.
## Bulwark runs it: pick(), begin(), tick(), cut().

const RALLY := &"axe_rally"
const RALLY_ID := 25
const CLIP_RAISE := Bulwark.CLIP_SLAM_2H
## How far into that clip his arm is over his head.
const RAISE_TOP := 0.16
const CLIP_THROW := &"melee/Melee_2H_Attack"
const THROW_FROM := 0.25
const CLIP_RECOIL := &"general/Hit_A"
const CLIP_STAND := &"general/Idle_A"
const METER_HEIGHT := 4.8
const METER_COLOR := Color(1.0, 0.65, 0.15)
const SPARK := Color(1.0, 0.92, 0.6)
## (body) Where the axe whirls over him, and how wide.
const WHIRL_HEIGHT := 3.6
const WHIRL_RADIUS := 1.3
const FLY_HEIGHT := 1.2
## Metres a second he springs back.
const SPRING_SPEED := 16.0
## Seconds the knocked-away axe flies, and the ones it takes to come back.
const AXE_AWAY := 0.5
const AXE_BACK := 0.5
## Seconds after it is home before he moves on.
const RECOVERY := 0.4

enum Step { WHIRL, FLY, RETURNED, HOME, REEL }

var step := Step.WHIRL
var cooldown_left := 0.0
## How many times this throw has been sent back.
var deflects := 0

var _boss: Bulwark
var _since := 0.0
var _axe_at := Vector3.ZERO
var _heading := Vector3.FORWARD
var _angle := 0.0
var _spin := 0.0
var _near := false
var _past := false
## Which side the throw comes round: 0 straight on.
var _flank := 0.0
var _round_from := Vector3.ZERO
var _round_radius := 0.0
var _round_angle := 0.0
var _hurt := false
var _reeling := false
var _axe_from := Vector3.ZERO
var _axe_down := Vector3.ZERO
var _model_rest := Vector3.INF
var _meter: BossMeter
var _stars: Node3D


func _init(boss: Bulwark) -> void:
	_boss = boss


func reset() -> void:
	var d := _boss.data as BossData
	cooldown_left = d.rally_first_delay if d != null else 0.0


func cool_down(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)


func pick(distance: float) -> StringName:
	var d := _boss.data as BossData
	if not _boss.has_axe() or cooldown_left > 0.0 or distance > d.rally_distance:
		return &""
	return RALLY


## Where the axe is while it is out of his hand.
func axe_position() -> Vector3:
	return _axe_at


func begin(from_ai: bool) -> void:
	var d := _boss.data as BossData
	if not _boss.has_axe():
		return
	_boss._begin_special(RALLY, RALLY_ID, from_ai)
	cooldown_left = d.rally_cooldown
	deflects = 0
	_flank = 0.0
	_hurt = false
	_reeling = false
	_angle = 0.0
	_enter(Step.WHIRL)
	_face(1.0)
	_boss.attack_step_started.emit(RALLY_ID, &"RALLY_WINDUP", CLIP_RAISE, d.rally_windup)
	_raise_arm(d.rally_windup * 0.6)
	_meter = BossMeter.open(_boss.get_parent(), _boss, METER_HEIGHT, &"hud.rally", METER_COLOR)
	_meter.set_fill(0.0)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"charge")


func tick(delta: float) -> void:
	var into := _boss._special_time - _since
	match step:
		Step.WHIRL:
			_tick_whirl(into, delta)
		Step.FLY:
			_tick_fly(into, delta)
		Step.RETURNED:
			_tick_returned(delta)
		Step.HOME:
			_tick_home(into, delta)
		Step.REEL:
			_tick_reel(into, delta)


## Whatever was running stops here.
func cut() -> void:
	_close_meter()
	if is_instance_valid(_stars):
		_stars.queue_free()
	_stars = null
	if _boss._gear != null:
		_boss._gear.catch_axe()
	_lean(NAN)
	step = Step.WHIRL


# --- Whirling it up -----------------------------------------------------------------------------

func _tick_whirl(into: float, delta: float) -> void:
	var d := _boss.data as BossData
	var first := deflects == 0
	var long := d.rally_windup if first else d.rally_rewind
	_face(1.0 - exp(-10.0 * delta))
	# He springs back, before every throw, far enough that the axe has a way to fly.
	var cmd := _boss._get_valid_commander()
	if cmd != null:
		var short := d.rally_space - (cmd.global_position - _boss.global_position).slide(Vector3.UP).length()
		if short > 0.0:
			_boss.move_and_collide(-_boss._combo_forward() * minf(short, SPRING_SPEED * delta))
	_hold_arm()
	# It leaves his hand and circles over him, faster and faster.
	var lift := 0.25 if first else 0.0
	if into >= lift:
		if first and _boss._gear.held_visible():
			_axe_at = _boss._gear.launch_axe(_boss)
		var share := clampf((into - lift) / maxf(0.05, long - lift), 0.0, 1.0)
		_angle += TAU * lerpf(1.2, 3.2, share) * delta
		var size := _boss.scale.x
		var over := _boss.global_position + Vector3.UP * WHIRL_HEIGHT * size \
				+ Vector3(cos(_angle), 0.0, sin(_angle)) * WHIRL_RADIUS * size
		_fly_to(_axe_at.lerp(over, minf(1.0, 14.0 * delta)), delta)
	_lean(-14.0 * smoothstep(0.0, long * 0.8, into))
	if into >= long:
		_throw()


func _throw() -> void:
	var d := _boss.data as BossData
	_enter(Step.FLY)
	_near = false
	_past = false
	var cmd := _boss._get_valid_commander()
	_heading = _boss._combo_forward()
	if cmd != null:
		var toward := (cmd.global_position - _axe_at).slide(Vector3.UP)
		if toward.length_squared() > 0.04:
			_heading = toward.normalized()
		var back := (_axe_at - cmd.global_position).slide(Vector3.UP)
		_round_from = _axe_at
		_round_radius = maxf(back.length(), d.rally_space - 1.0)
		_round_angle = atan2(back.x, back.z)
	_boss.attack_step_started.emit(RALLY_ID, &"RALLY_THROW", CLIP_THROW, 0.3)
	_boss._play_special_clip(CLIP_THROW, 1.8, 0.05)
	_boss.anim_player.seek(THROW_FROM, true)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"axe_throw")


# --- In the air ---------------------------------------------------------------------------------

func _tick_fly(into: float, delta: float) -> void:
	var d := _boss.data as BossData
	var cmd := _boss._get_valid_commander()
	_lean(12.0 * (1.0 - smoothstep(0.2, 0.7, into)))
	if cmd == null or cmd.get(&"is_dead") == true:
		_go_home()
		return
	if _flank != 0.0 and not _past:
		_tick_round(cmd, into, delta)
		return
	var toward := (cmd.global_position - _axe_at).slide(Vector3.UP)
	var apart := toward.length()
	_near = _near or apart <= d.rally_reach
	# Once it has gone by it does not turn back on him.
	_past = _past or (_near and _heading.dot(toward) < 0.0 and apart > d.rally_contact)
	if not _past and apart > 0.1:
		var turn := deg_to_rad(d.rally_turn) * delta
		_heading = _heading.rotated(Vector3.UP, clampf(_heading.signed_angle_to(toward, Vector3.UP), -turn, turn))
	var speed := d.rally_speed + d.rally_speed_step * deflects
	var next := _axe_at + _heading * speed * delta
	next.y = lerpf(_axe_at.y, cmd.global_position.y + FLY_HEIGHT, minf(1.0, 9.0 * delta))
	_fly_to(next, delta)
	if not _past and _meet(cmd, apart):
		return
	if into >= d.rally_miss_time or (_past and apart > d.rally_reach + 2.0):
		_go_home()


## The way round: it swings out to his side first and comes in from there, following him.
func _tick_round(cmd: Node3D, into: float, delta: float) -> void:
	var d := _boss.data as BossData
	var long := d.rally_round_time - d.rally_round_quicken * (deflects - 1)
	var share := clampf(into / long, 0.0, 1.0)
	var angle := _round_angle + _flank * deg_to_rad(d.rally_round_angle) * smoothstep(0.0, 0.5, share)
	var apart := _round_radius * (1.0 - share)
	var next := cmd.global_position + Vector3(sin(angle), 0.0, cos(angle)) * apart
	next.y = cmd.global_position.y + FLY_HEIGHT
	next = _round_from.lerp(next, smoothstep(0.0, 0.2, share))
	var moved := (next - _axe_at).slide(Vector3.UP)
	if moved.length_squared() > 0.0001:
		_heading = moved.normalized()
	_fly_to(next, delta)
	var real := (cmd.global_position - next).slide(Vector3.UP).length()
	if not _meet(cmd, real) and share >= 1.0:
		_go_home()


## The axe near the commander: sent back, cutting him, or let by. True if the flight is over.
func _meet(cmd: Node3D, apart: float) -> bool:
	var d := _boss.data as BossData
	if apart <= d.rally_reach and _struck(cmd):
		_send_back(cmd)
		return true
	if _hurt or apart > d.rally_contact:
		return false
	if cmd.get(&"is_dodging") == true:
		_past = true
		return false
	_hurt = true
	if _boss._apply_combo_hit(cmd, d.rally_damage, d.rally_knockback):
		_boss.attack_hit.emit(RALLY_ID, &"RALLY", [cmd])
	EventBus.screen_shake_requested.emit(0.4, &"stomp")
	_go_home()
	return true


## True if a swing or a skill of his is out, aimed at the axe.
func _struck(cmd: Node3D) -> bool:
	if cmd.get(&"is_attacking") != true and cmd.get(&"is_using_skill") != true:
		return false
	if not cmd.has_method(&"swing_direction"):
		return true
	var swing: Vector3 = cmd.call(&"swing_direction")
	var toward := (_axe_at - cmd.global_position).slide(Vector3.UP)
	var cone := cos(deg_to_rad((_boss.data as BossData).rally_face))
	return swing == Vector3.ZERO or swing.normalized().dot(toward.normalized()) >= cone


func _send_back(cmd: Node3D) -> void:
	var d := _boss.data as BossData
	deflects += 1
	_enter(Step.RETURNED)
	if _meter != null:
		_meter.set_fill(float(deflects) / d.rally_volleys)
	_spark(_axe_at, 22)
	EventBus.screen_shake_requested.emit(0.25, &"stomp")
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"block")
	_boss.attack_step_started.emit(RALLY_ID, &"RALLY_DEFLECT", CLIP_STAND, 0.3)


func _tick_returned(delta: float) -> void:
	var d := _boss.data as BossData
	_face(1.0 - exp(-10.0 * delta))
	_lean(0.0)
	var chest := _boss.global_position + Vector3.UP * 2.0 * _boss.scale.x
	var speed := (d.rally_speed + d.rally_speed_step * deflects) * d.rally_back_mult
	var next := _axe_at.move_toward(chest, speed * delta)
	_fly_to(next, delta)
	if next.distance_to(chest) > 0.3:
		return
	if deflects >= d.rally_volleys:
		_hit_himself()
		return
	_enter(Step.WHIRL)
	# The next one comes round a side, the one after round the other; the bar says so as he winds up.
	_flank = -_flank if _flank != 0.0 else (1.0 if randf() < 0.5 else -1.0)
	if _meter != null:
		_meter.say(&"hud.rally_round", METER_COLOR)
	_raise_arm(d.rally_rewind)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"charge")


# --- It comes home ------------------------------------------------------------------------------

func _go_home() -> void:
	_enter(Step.HOME)
	_close_meter()


func _tick_home(into: float, delta: float) -> void:
	var d := _boss.data as BossData
	_face(1.0 - exp(-6.0 * delta))
	_lean(0.0)
	if not _boss._gear.held_visible():
		var hand := _boss.global_position + Vector3.UP * 2.4 * _boss.scale.x
		var next := _axe_at.move_toward(hand, maxf(d.rally_speed, _axe_at.distance_to(hand) * 2.5) * delta)
		_fly_to(next, delta)
		if next.distance_to(hand) > 0.3 and into < 2.0:
			return
		_boss._gear.catch_axe()
		_since = _boss._special_time
	elif into >= RECOVERY:
		_boss._finish_special()


# --- Beaten at it -------------------------------------------------------------------------------

func _hit_himself() -> void:
	var d := _boss.data as BossData
	var cmd := _boss._get_valid_commander()
	var forward := _boss._combo_forward()
	_enter(Step.REEL)
	_reeling = false
	_close_meter()
	_lean(NAN)
	_axe_from = _axe_at
	_axe_down = _boss.global_position - forward * 6.0 * _boss.scale.x \
			+ _boss.global_basis.x.normalized() * 2.0 * _boss.scale.x + Vector3.UP * 0.25
	_boss.attack_step_started.emit(RALLY_ID, &"RALLY_STRUCK", CLIP_RECOIL, d.rally_reel)
	_boss._play_special_clip(CLIP_RECOIL, 1.0, 0.06)
	_stars = BulwarkStakes.daze(_boss)
	_stars.position = Vector3(0.0, 3.2, 0.2)
	_spark(_axe_at, 30)
	EventBus.screen_shake_requested.emit(0.6, &"stomp")
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"shield_break")
	# His own axe bites him. It may break his armour or kill him, which ends the move.
	if cmd != null:
		_boss.take_damage(DamageInfo.new(int(_boss.health.max_hp * d.rally_self_damage), Enums.DamageType.PHYSICAL,
				cmd, 0.0, -forward))


## Thrown back on his heels, axeless and swaying, until the axe comes back to him.
func _tick_reel(into: float, delta: float) -> void:
	var d := _boss.data as BossData
	var player := _boss.anim_player
	var back := d.rally_reel - AXE_BACK
	if into < 0.35:
		_boss.move_and_collide(-_boss._combo_forward() * d.rally_slide / 0.35 * delta)
	if not _reeling and into >= 0.45 and player != null:
		_reeling = true
		player.speed_scale = 1.0
		player.play(BulwarkMarch.reel_clip(player, CLIP_STAND, 0.0, &"reel"), 0.2)
	if _reeling and into < back:
		_lean(-7.0 + 4.0 * sin(TAU * into / 1.1), 9.0 * sin(TAU * into / BulwarkMarch.DAZE_TIME))
	var yaw := _boss.rotation.y
	if into < AXE_AWAY:
		var share := into / AXE_AWAY
		_boss._gear.move_axe(_axe_from.lerp(_axe_down, share) + Vector3.UP * sin(share * PI) * 2.5, yaw, share * TAU * 2.0)
	elif into < back:
		_boss._gear.move_axe(_axe_down, yaw, 0.0)
	elif into < d.rally_reel:
		var share := (into - back) / AXE_BACK
		var hand := _boss.global_position + Vector3.UP * 2.4 * _boss.scale.x
		_lean(NAN)
		_boss._gear.move_axe(_axe_down.lerp(hand, share) + Vector3.UP * sin(share * PI) * 1.5, yaw, -share * TAU * 2.0)
	if into >= d.rally_reel:
		_boss._finish_special()


# --- Shared -------------------------------------------------------------------------------------

func _fly_to(at: Vector3, delta: float) -> void:
	_spin += 16.0 * delta
	_axe_at = at
	_boss._gear.move_axe(at, _boss.rotation.y, _spin)
	if step == Step.FLY or step == Step.RETURNED:
		_spark(at, 1)


func _spark(at: Vector3, amount: int) -> void:
	CentipedeFlair.burst(_boss.get_parent(), at, amount, SPARK, 0.2, Vector2(0.5, 1.5) if amount == 1 else Vector2(3.0, 8.0),
			Vector3(0, -4, 0), 180.0, 0.25)


func _raise_arm(seconds: float) -> void:
	_boss._play_special_clip(CLIP_RAISE, RAISE_TOP / maxf(0.1, seconds), 0.2)


func _hold_arm() -> void:
	var player := _boss.anim_player
	if player != null and player.assigned_animation == CLIP_RAISE and player.current_animation_position >= RAISE_TOP:
		player.speed_scale = 0.0


func _face(share: float) -> void:
	var cmd := _boss._get_valid_commander()
	if cmd == null:
		return
	var offset := (cmd.global_position - _boss.global_position).slide(Vector3.UP)
	if offset.length_squared() > 0.04:
		_boss.rotation.y = lerp_angle(_boss.rotation.y, atan2(offset.x, offset.z), share)


func _enter(next: Step) -> void:
	step = next
	_since = _boss._special_time


func _close_meter() -> void:
	if _meter != null:
		_meter.queue_free()
		_meter = null


## Tips the body (and rolls it sideways), degrees; NAN stands it up again.
func _lean(degrees: float, roll := 0.0) -> void:
	var model := _boss.get_node_or_null(^"Model") as Node3D
	if model == null:
		return
	if is_nan(degrees):
		if _model_rest.is_finite():
			model.rotation = _model_rest
			_model_rest = Vector3.INF
		return
	if not _model_rest.is_finite():
		_model_rest = model.rotation
	model.rotation = _model_rest + Vector3(deg_to_rad(degrees), 0.0, deg_to_rad(roll))
