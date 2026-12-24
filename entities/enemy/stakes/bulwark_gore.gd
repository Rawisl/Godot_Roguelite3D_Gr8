class_name BulwarkGore
extends RefCounted
## The Butcher's move once the armour has broken and the axe is gone. He calls it; it will not come
## to hand and bites into the ground near the commander. Then he charges bare-handed, three times
## over, each along a marked strip and each quicker than the last. A charge that crosses the axe
## runs him onto it: it cuts him and he reels. So the commander has to get the axe in his way, from
## behind it or in front of it with a late dodge. Walking off only brings the next charge.
## Bulwark runs it: pick(), begin(), tick(), cut().

const GORE := &"axe_gore"
const GORE_ID := 26
const CLIP_CALL := Bulwark.CLIP_SLAM_2H
## How far into that clip his arms are over his head.
const CALL_TOP := 0.16
## His run, slowed, is him pawing the ground; at speed it is the charge.
const PAW_SPEED := 0.4
const DASH_SPEED := 2.4
## Seconds he takes to slow out of a charge and come about before the next strip is laid.
const TURN_TIME := 0.3
## How much of each charge's end is a skid to a stop.
const SKID := 0.6
## Winded, he heaves for breath: per bone, the swing each way (degrees) and how far it runs behind.
const PANT_SWAY := {
	"spine": [Vector3(6, 0, 0), 0.0],
	"chest": [Vector3(10, 0, 0), -0.4],
	"head": [Vector3(-9, 0, 5), -1.0],
	"upperarm.l": [Vector3(5, 0, 7), -0.7],
	"upperarm.r": [Vector3(5, 0, 7), -0.7],
}
const PANT_TIME := 0.7
const CLIP_RECOIL := &"general/Hit_A"
const CLIP_STAND := &"general/Idle_A"
const METER_HEIGHT := 4.8
const METER_COLOR := Color(1.0, 0.65, 0.15)
const SPARK := Color(1.0, 0.92, 0.6)
## The ring round the axe: as it stands, and while the coming charge crosses it.
const MARK_IDLE := Color(1.0, 0.45, 0.2, 0.55)
const MARK_LINED := Color(1.0, 0.95, 0.35, 1.0)
const LEAN := 18.0

enum Step { CALL, AIM, DASH, SPENT, REEL }

var step := Step.CALL
var cooldown_left := 0.0
## Charges made so far this time.
var charges := 0

var _boss: Bulwark
var _since := 0.0
var _axe_from := Vector3.ZERO
var _axe_spot := Vector3.ZERO
var _axe_down := false
var _strip := Vector3.INF
var _model_rest := Vector3.INF
var _meter: BossMeter
var _stars: Node3D
var _mark: MeshInstance3D


func _init(boss: Bulwark) -> void:
	_boss = boss


func reset() -> void:
	var d := _boss.data as BossData
	cooldown_left = d.gore_first_delay if d != null else 0.0


func cool_down(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)


func pick(distance: float) -> StringName:
	var d := _boss.data as BossData
	if not _boss.is_unarmed() or cooldown_left > 0.0 or distance > d.gore_distance:
		return &""
	return GORE


## Where the axe stands, or will.
func axe_spot() -> Vector3:
	return _axe_spot


func begin(from_ai: bool) -> void:
	var d := _boss.data as BossData
	if not _boss.is_unarmed() or _boss._get_valid_commander() == null:
		return
	_boss._begin_special(GORE, GORE_ID, from_ai)
	cooldown_left = d.gore_cooldown
	charges = 0
	_axe_down = false
	_axe_spot = _pick_spot()
	_axe_from = _boss._gear.take_lost_axe(_boss)
	_enter(Step.CALL)
	_face(1.0)
	var speed := _boss._combo_speed()
	_boss.attack_step_started.emit(GORE_ID, &"GORE_CALL", CLIP_CALL, d.gore_call / speed)
	_boss._play_special_clip(CLIP_CALL, speed * CALL_TOP / maxf(0.1, d.gore_call * 0.6), 0.2)
	_meter = BossMeter.open(_boss.get_parent(), _boss, METER_HEIGHT, &"hud.gore", METER_COLOR)
	_meter.set_fill(1.0)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"charge")


func tick(delta: float) -> void:
	var into := _boss._special_time - _since
	match step:
		Step.CALL:
			_tick_call(into, delta)
		Step.AIM:
			_tick_aim(into, delta)
		Step.DASH:
			_tick_dash(into)
		Step.SPENT:
			_tick_spent(into)
		Step.REEL:
			_tick_reel(into, delta)


## Whatever was running stops here. The axe stays where it stands.
func cut() -> void:
	_cancel_strip()
	_close_meter()
	if is_instance_valid(_stars):
		_stars.queue_free()
	_stars = null
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null
	# Cut while it was still coming: it lands all the same.
	if step == Step.CALL and _boss._special == GORE:
		_boss._gear.stick_axe(_axe_spot, _boss.rotation.y)
	_lean(NAN)
	step = Step.CALL


# --- Calling it ---------------------------------------------------------------------------------

func _tick_call(into: float, delta: float) -> void:
	var d := _boss.data as BossData
	_face(1.0 - exp(-8.0 * delta))
	var flight := d.gore_call * 0.8
	if not _axe_down:
		var share := clampf(into / flight, 0.0, 1.0)
		var at := _axe_from.lerp(_axe_spot + Vector3.UP, share) + Vector3.UP * sin(share * PI) * 4.0
		_boss._gear.move_lost_axe(at, _boss.rotation.y, share * TAU * 3.0)
		if share >= 1.0:
			_land_axe()
	if into >= d.gore_call:
		_aim()


func _land_axe() -> void:
	_axe_down = true
	_boss._gear.stick_axe(_axe_spot, _boss.rotation.y)
	_mark = _ring((_boss.data as BossData).gore_axe_reach)
	CentipedeFlair.burst(_boss.get_parent(), _axe_spot + Vector3.UP * 0.3, 16, CentipedeFlair.DUST, 0.9,
			Vector2(2.0, 5.0), Vector3(0, -6, 0), 80.0, 0.5)
	EventBus.screen_shake_requested.emit(0.35, &"stomp")
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"impact")


# --- Charging -----------------------------------------------------------------------------------

func _aim() -> void:
	var d := _boss.data as BossData
	_enter(Step.AIM)
	_boss.attack_step_started.emit(GORE_ID, &"GORE_AIM", Bulwark.CLIP_CHARGE_RUN, _windup() / _boss._combo_speed())
	_stride(PAW_SPEED if charges == 0 else DASH_SPEED)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"charge")


## The warning, laid once he has come about.
func _lay_strip(left: float) -> void:
	var d := _boss.data as BossData
	_strip = _boss.global_position
	EventBus.melee_telegraph_started.emit(&"stab", _strip, _boss._combo_forward(), d.gore_length, 0.0,
			d.gore_width, left / _boss._combo_speed())


## His run at that rate, carried on from whatever stride he is in.
func _stride(rate: float) -> void:
	var player := _boss.anim_player
	if player == null or not player.has_animation(Bulwark.CLIP_CHARGE_RUN):
		return
	if player.assigned_animation != Bulwark.CLIP_CHARGE_RUN:
		player.play(Bulwark.CLIP_CHARGE_RUN, 0.2)
	player.speed_scale = rate


func _windup() -> float:
	var d := _boss.data as BossData
	return d.gore_windup - d.gore_quicken * charges


func _tick_aim(into: float, delta: float) -> void:
	var d := _boss.data as BossData
	_lean(LEAN * smoothstep(0.0, 0.4, into))
	if charges > 0:
		_stride(lerpf(DASH_SPEED, PAW_SPEED, smoothstep(0.0, TURN_TIME, into)))
	if into < _windup() - d.gore_lock:
		_face(1.0 - exp(-12.0 * delta))
	if not _strip.is_finite():
		if into < TURN_TIME:
			return
		_lay_strip(_windup() - into)
	elif into < _windup() - d.gore_lock:
		EventBus.telegraph_turned.emit(&"stab", _strip, _boss._combo_forward())
	_light_mark(_crosses_axe(_boss.global_position, _boss._combo_forward()) >= 0.0)
	if into >= _windup():
		_dash()


## How far along a charge from there that way meets the axe; below zero, it does not.
func _crosses_axe(from: Vector3, forward: Vector3) -> float:
	var d := _boss.data as BossData
	var to := (_axe_spot - from).slide(Vector3.UP)
	var along := forward.dot(to)
	if along < 1.0 or along > d.gore_length or (to - forward * along).length() > d.gore_axe_reach:
		return -1.0
	return along


func _dash() -> void:
	var d := _boss.data as BossData
	_enter(Step.DASH)
	_strip = Vector3.INF
	var forward := _boss._combo_forward()
	_boss._special_forward = forward
	_boss._charge_from = _boss.global_position
	_boss._charge_to = _boss._clamp_to_navmesh(_boss.global_position + forward * d.gore_length)
	_boss._charge_dash_time = _boss._charge_from.distance_to(_boss._charge_to) / maxf(1.0, d.gore_speed)
	_boss._charge_checked.clear()
	_boss._charge_stopped = false
	_boss.attack_step_started.emit(GORE_ID, &"GORE_DASH", Bulwark.CLIP_CHARGE_RUN, _boss._charge_dash_time)
	_stride(DASH_SPEED)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"downswing")


func _tick_dash(into: float) -> void:
	var d := _boss.data as BossData
	var share := clampf(into / maxf(0.01, _boss._charge_dash_time), 0.0, 1.0)
	# He skids into the end of it rather than stopping dead.
	share = lerpf(share, sin(share * PI * 0.5), SKID)
	var point := _boss._charge_from.lerp(_boss._charge_to, share)
	var axe := _crosses_axe(_boss._charge_from, _boss._special_forward)
	# His chest reaches it a little before his feet do.
	if axe >= 0.0 and _boss._charge_from.distance_to(point) + d.gore_axe_reach >= axe:
		_crash(maxf(0.0, axe - d.gore_axe_reach))
		return
	_boss._dash_to(point, d.gore_width, d.gore_damage, d.gore_knockback, GORE_ID, &"GORE")
	if _boss._special != GORE:
		return
	if share < 1.0 and not _boss._charge_stopped:
		return
	_charge_done()


func _charge_done() -> void:
	var d := _boss.data as BossData
	charges += 1
	CentipedeFlair.burst(_boss.get_parent(), _boss.global_position + Vector3.UP * 0.2, 10, CentipedeFlair.DUST, 1.1,
			Vector2(1.5, 3.5), Vector3(0, -4, 0), 80.0, 0.45)
	if _meter != null:
		_meter.set_fill(1.0 - float(charges) / d.gore_charges)
	if charges < d.gore_charges:
		_aim()
		return
	_enter(Step.SPENT)
	_close_meter()
	_light_mark(false)
	_boss.attack_step_started.emit(GORE_ID, &"GORE_SPENT", CLIP_STAND, d.gore_spent)
	var player := _boss.anim_player
	if player != null and player.has_animation(CLIP_STAND):
		player.speed_scale = _boss._combo_speed()
		player.play(BulwarkMarch.reel_clip(player, CLIP_STAND, 0.0, &"pant", PANT_SWAY, PANT_TIME), 0.3)


func _tick_spent(into: float) -> void:
	# Bent over, getting his breath.
	_lean(LEAN * (1.0 - smoothstep(0.5, 1.0, into / (_boss.data as BossData).gore_spent)))
	if into >= (_boss.data as BossData).gore_spent:
		_boss._finish_special()


# --- Onto his own axe ---------------------------------------------------------------------------

func _crash(run: float) -> void:
	var d := _boss.data as BossData
	var forward := _boss._special_forward
	var stop := _boss._charge_from + forward * run
	_boss.move_and_collide((stop - _boss.global_position).slide(Vector3.UP))
	_enter(Step.REEL)
	_close_meter()
	_lean(NAN)
	_boss.attack_step_started.emit(GORE_ID, &"GORE_STRUCK", CLIP_RECOIL, d.gore_reel)
	_boss._play_special_clip(CLIP_RECOIL, 1.0, 0.06)
	_stars = BulwarkStakes.daze(_boss)
	_stars.position = Vector3(0.0, 3.2, 0.2)
	CentipedeFlair.burst(_boss.get_parent(), _axe_spot + Vector3.UP * 1.6, 30, SPARK, 0.2, Vector2(3.0, 8.0),
			Vector3(0, -10, 0), 180.0, 0.3)
	EventBus.screen_shake_requested.emit(0.6, &"stomp")
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"shield_break")
	# It may kill him, which ends the move.
	var cmd := _boss._get_valid_commander()
	if cmd != null:
		_boss.take_damage(DamageInfo.new(int(_boss.health.max_hp * d.gore_self_damage), Enums.DamageType.PHYSICAL,
				cmd, 0.0, -forward))


func _tick_reel(into: float, delta: float) -> void:
	var d := _boss.data as BossData
	var player := _boss.anim_player
	# Thrown back off it.
	if into < 0.3:
		_boss.move_and_collide(-_boss._combo_forward() * 1.5 / 0.3 * delta)
	if player != null and into >= 0.45 and player.assigned_animation == CLIP_RECOIL:
		player.speed_scale = 1.0
		player.play(BulwarkMarch.reel_clip(player, CLIP_STAND, 0.0, &"reel"), 0.2)
	if into >= 0.45:
		# Easing upright before the end, so he does not snap straight.
		var held := 1.0 - smoothstep(d.gore_reel - 0.5, d.gore_reel, into)
		_lean((-7.0 + 4.0 * sin(TAU * into / 1.1)) * held, 9.0 * sin(TAU * into / BulwarkMarch.DAZE_TIME) * held)
	if into >= d.gore_reel:
		_boss._finish_special()


# --- Shared -------------------------------------------------------------------------------------

## Off the line from him to the commander, so it is not in the way until the commander makes it so.
func _pick_spot() -> Vector3:
	var d := _boss.data as BossData
	var cmd := _boss._get_valid_commander()
	var line := (cmd.global_position - _boss.global_position).slide(Vector3.UP).normalized()
	if line == Vector3.ZERO:
		line = _boss._combo_forward()
	var side := 1.0 if randf() < 0.5 else -1.0
	var best := cmd.global_position
	var far := -1.0
	for turn: float in [side, -side]:
		var way := line.rotated(Vector3.UP, turn * deg_to_rad(d.gore_axe_angle))
		var spot := _boss._clamp_to_navmesh(cmd.global_position + way * d.gore_axe_offset)
		var apart := (spot - cmd.global_position).slide(Vector3.UP).length()
		# A wall on that side leaves it at his feet: try the other.
		if apart > far:
			best = spot
			far = apart
		if apart >= d.gore_axe_offset * 0.8:
			break
	best.y = _boss.global_position.y
	return best


func _ring(radius: float) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.12
	torus.outer_radius = radius
	torus.rings = 40
	torus.ring_segments = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = MARK_IDLE
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_boss.get_parent().add_child(ring)
	ring.global_position = _axe_spot + Vector3.UP * 0.08
	return ring


func _light_mark(lined: bool) -> void:
	if is_instance_valid(_mark):
		(_mark.material_override as StandardMaterial3D).albedo_color = MARK_LINED if lined else MARK_IDLE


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


func _cancel_strip() -> void:
	if _strip.is_finite():
		EventBus.telegraph_cancelled.emit(&"stab", _strip)
		_strip = Vector3.INF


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
