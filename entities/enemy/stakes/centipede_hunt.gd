class_name CentipedeHunt
extends RefCounted
## The Night Blade's own move. The light goes, leaving only its eyes and blades. Twice it rears and
## listens, eyes open: a commander who moves, swings, dodges or casts then is heard and pounced on.
## One who holds still both times is lost: it strikes where it last heard him, and its blades stick
## in the ground, an opening.
## SkeletalCentipede runs it: begin(), tick(), cut().

enum Step { DARKEN, LISTEN, BLINK, POUNCE, CHOP, STUCK }

const REAR_PITCH := -22.0
const LUNGE_PITCH := 12.0
const STUCK_PITCH := 20.0
const METER_HEIGHT := 5.2
const LISTEN_COLOR := Color(1.0, 0.25, 0.2)
## (body) Where the eyes are from the head bone: ahead, up, and to each side.
const EYE_AHEAD := 0.14
const EYE_UP := 0.04
const EYE_SIDE := 0.07

var step := Step.DARKEN
var cooldown_left := 0.0
## True once it has heard the commander this hunt.
var heard := false

var _boss: SkeletalCentipede
var _since := 0.0
var _listened := 0
var _mark := Vector3.ZERO
var _noise_at := Vector3.INF
var _struck := false
var _travelled := 0.0
var _orbit := 1.0
var _night: CentipedeNight
var _meter: BossMeter
var _stars: Node3D
var _shape := CylinderShape3D.new()
var _query := HitboxQuery.new(SkeletalCentipede.HIT_MASK)


func _init(boss: SkeletalCentipede) -> void:
	_boss = boss


func reset() -> void:
	var d := _boss.cdata
	cooldown_left = d.hunt_first_delay if d != null else 0.0


func cool_down(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)


func may_hunt(cmd: Node3D) -> bool:
	if cooldown_left > 0.0 or cmd.get(&"is_dead") == true:
		return false
	return (cmd.global_position - _boss.global_position).slide(Vector3.UP).length() <= _boss.cdata.hunt_range


## Returns how long the move lasts if he is never heard.
func begin() -> float:
	var d := _boss.cdata
	cooldown_left = d.hunt_cooldown
	heard = false
	_listened = 0
	_noise_at = Vector3.INF
	_orbit = 1.0 if randf() < 0.5 else -1.0
	_enter(Step.DARKEN, 0.0)
	if is_instance_valid(_night):
		_night.close()
	_night = CentipedeNight.open(_boss.get_parent())
	return d.hunt_darken + d.hunt_listens * (d.hunt_listen + d.hunt_blink) + d.hunt_rear + 1.0 + d.hunt_stuck


func tick(time: float, delta: float) -> void:
	var cmd := _boss._get_valid_commander()
	if (cmd == null or cmd.get(&"is_dead") == true) and step < Step.STUCK:
		_finish(time)
		return
	if cmd != null and _noisy(cmd):
		_noise_at = cmd.global_position
	var into := time - _since
	match step:
		Step.DARKEN:
			_face(cmd.global_position, 180.0, delta)
			_boss._pitch_body(REAR_PITCH * clampf(into / _boss.cdata.hunt_darken, 0.0, 1.0))
			if into >= _boss.cdata.hunt_darken:
				_listen(time)
		Step.LISTEN:
			_tick_listen(cmd, time, into, delta)
		Step.BLINK:
			_tick_blink(cmd, time, into, delta)
		Step.POUNCE:
			_tick_pounce(cmd, time, into, delta)
		Step.CHOP:
			_tick_chop(time, into)
		Step.STUCK:
			_tick_stuck(time, into)
	_light(cmd)


## Whatever was running stops here.
func cut() -> void:
	_close_meter()
	if is_instance_valid(_night):
		_night.close()
	_night = null
	if is_instance_valid(_stars):
		_stars.queue_free()
	_stars = null
	step = Step.DARKEN
	_boss._pitch_body(0.0)
	_boss._set_ribs_close(0.0)


func is_dazed() -> bool:
	return is_instance_valid(_stars)


## For a co-op player's machine: the step, how full the bar is and whether the night is still down; empty with no hunt.
func pack() -> Array:
	if _boss._move != SkeletalCentipede.MOVE_HUNT:
		return []
	return [step, snappedf(_meter.fill(), 0.05) if _meter != null else 0.0, is_instance_valid(_night) and not _night.is_closing()]


## A co-op player's copy: the night and the bar as the server's pack() has them.
func show(state: Array) -> void:
	var dark: bool = not state.is_empty() and state[2]
	if dark and not is_instance_valid(_night):
		_night = CentipedeNight.open(_boss.get_parent())
	elif not dark and is_instance_valid(_night):
		_night.close()
		_night = null
	if state.is_empty():
		_close_meter()
		return
	step = state[0]
	if step != Step.LISTEN:
		_close_meter()
		return
	if _meter == null:
		_meter = BossMeter.open(_boss.get_parent(), _boss, METER_HEIGHT, &"hud.hunt_still", LISTEN_COLOR)
	_meter.set_fill(state[1])


## A co-op player's copy lights that player's own commander, its eyes and its blades.
func light_here() -> void:
	_light(_boss._get_valid_commander())


## Anything it can hear: running, a swing, a dodge or a cast.
func _noisy(cmd: Node3D) -> bool:
	var run: Variant = cmd.get(&"velocity")
	if run is Vector3:
		# Being shoved is not a sound he makes.
		var own: Vector3 = run - (cmd.call(&"pushed_velocity") if cmd.has_method(&"pushed_velocity") else Vector3.ZERO)
		if own.slide(Vector3.UP).length() > _boss.cdata.hunt_noise_speed:
			return true
	return cmd.get(&"is_attacking") == true or cmd.get(&"is_dodging") == true or cmd.get(&"is_using_skill") == true


func _listen(time: float) -> void:
	_enter(Step.LISTEN, time)
	_boss._play_clip(SkeletalCentipede.CLIP_IDLE, 0.15, 0.5)
	_boss._sfx.coil()
	_meter = BossMeter.open(_boss.get_parent(), _boss, METER_HEIGHT, &"hud.hunt_still", LISTEN_COLOR)


func _tick_listen(cmd: Node3D, time: float, into: float, delta: float) -> void:
	var d := _boss.cdata
	# Its head hunts from side to side.
	var sweep := Vector3.UP.cross(cmd.global_position - _boss.global_position).normalized() * sin(into * 4.5) * 3.0
	_face(cmd.global_position + sweep, 90.0, delta)
	_boss._pitch_body(REAR_PITCH + sin(into * 9.0) * 2.0)
	if _meter != null:
		_meter.set_fill(1.0 - into / d.hunt_listen)
	if into >= d.hunt_react and _noisy(cmd):
		heard = true
		_pounce(time, cmd.global_position)
		_boss._sfx.roar()
		return
	if into < d.hunt_listen:
		return
	_listened += 1
	_close_meter()
	if _listened < d.hunt_listens:
		_orbit = -_orbit
		_enter(Step.BLINK, time)
		_boss._play_clip(SkeletalCentipede.CLIP_WALK, 0.15, 1.4)
	else:
		_pounce(time, _blind_spot(cmd))


## Eyes shut, it creeps round him.
func _tick_blink(cmd: Node3D, time: float, into: float, delta: float) -> void:
	var d := _boss.cdata
	var from := (_boss.global_position - cmd.global_position).slide(Vector3.UP)
	var away := from.normalized()
	var along := Vector3.UP.cross(away) * _orbit
	var motion := (along + away * clampf(d.hunt_circle - from.length(), -1.0, 1.0)).normalized()
	_boss._move_body(motion * d.hunt_creep * delta)
	_face(cmd.global_position, 240.0, delta)
	_boss._pitch_body(0.0)
	if into >= d.hunt_blink:
		_listen(time)


## Where it strikes once it has lost him: the last noise, never close enough to reach him.
func _blind_spot(cmd: Node3D) -> Vector3:
	var d := _boss.cdata
	var clear := d.hunt_radius + d.hunt_clear
	if _noise_at.is_finite() and (_noise_at - cmd.global_position).slide(Vector3.UP).length() >= clear:
		return _noise_at
	var toward := (cmd.global_position - _boss.global_position).slide(Vector3.UP).normalized()
	return cmd.global_position + Vector3.UP.cross(toward) * clear * _orbit


func _pounce(time: float, at: Vector3) -> void:
	_close_meter()
	_mark = at
	_travelled = 0.0
	_struck = false
	_enter(Step.POUNCE, time)
	_boss._play_clip(SkeletalCentipede.CLIP_IDLE, 0.1, 1.0)


func _tick_pounce(cmd: Node3D, time: float, into: float, delta: float) -> void:
	var d := _boss.cdata
	if into < d.hunt_rear:
		# Heard, it follows him until just before it goes.
		if heard and into < d.hunt_rear - 0.12:
			_mark = cmd.global_position
		_face(_mark, 540.0, delta)
		_boss._pitch_body(lerpf(REAR_PITCH, -34.0, into / d.hunt_rear))
		return
	if _travelled <= 0.0:
		_boss._play_clip(SkeletalCentipede.CLIP_DASH_FRONT, 0.05, _boss._move_clip_speed)
		_boss._sfx.slash(false)
	_boss._pitch_body(LUNGE_PITCH)
	var left := (_mark - _boss.global_position).slide(Vector3.UP).length() - d.body(d.hunt_mouth)
	var run := minf(d.hunt_speed * delta, maxf(left, 0.0))
	var blocked := _boss._move_body(_boss._combo_forward() * run)
	_travelled += maxf(run, 0.001)
	CentipedeFlair.burst(_boss.get_parent(), _boss.global_position + Vector3.UP * 0.2, 4, CentipedeFlair.DUST, 1.2,
			Vector2(1.0, 3.0), Vector3(0, -2, 0), 80.0, 0.4)
	if blocked or left - run <= 0.05 or _travelled >= d.hunt_reach:
		_chop(time)


func _chop(time: float) -> void:
	var d := _boss.cdata
	_enter(Step.CHOP, time)
	var speed := d.slash_hit_window.x / maxf(0.05, d.hunt_chop)
	_boss._play_clip(SkeletalCentipede.CLIP_SLASH_3, 0.08, speed)
	if _boss._fx != null:
		_boss._fx.play_slash(SkeletalCentipede.VFX_SLASH_3, speed)


func _tick_chop(time: float, into: float) -> void:
	var d := _boss.cdata
	_boss._pitch_body(LUNGE_PITCH * 0.5)
	if not _struck and into >= d.hunt_chop:
		_struck = true
		var at := _boss.global_position + _boss._combo_forward() * d.body(d.hunt_mouth)
		_boss.flair.snap_dust(at)
		EventBus.screen_shake_requested.emit(0.45, &"stomp")
		_hit(at)
	if into < d.hunt_chop + 0.25:
		return
	if is_instance_valid(_night):
		_night.close()
	if heard:
		if into >= d.hunt_chop + d.hunt_recovery:
			_finish(time)
		return
	_enter(Step.STUCK, time)
	_boss._play_clip(SkeletalCentipede.CLIP_IDLE, 0.2, 0.4)
	_stars = BulwarkStakes.daze(_boss)


func _hit(at: Vector3) -> void:
	var d := _boss.cdata
	_shape.radius = d.hunt_radius
	_shape.height = 2.5
	_query.set_exclude([_boss.get_rid()])
	_query.set_shape(_shape)
	var hits: Array[Node3D] = []
	for target in _boss._valid_targets(_query.hit(_boss.get_world_3d().direct_space_state,
			Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.25))):
		if _boss._is_hero(target) and _boss._strike_target(target, d.hunt_damage, d.hunt_knockback, true):
			hits.append(target)
	_boss.move_hit.emit(SkeletalCentipede.MOVE_HUNT, 0, hits)


## Tugging its blades out of the ground.
func _tick_stuck(time: float, into: float) -> void:
	var d := _boss.cdata
	var up := smoothstep(d.hunt_stuck - 0.5, d.hunt_stuck, into)
	var tug := maxf(0.0, sin(into * 7.0))
	_boss._pitch_body(lerpf(STUCK_PITCH - tug * 14.0, 0.0, up))
	_boss._set_ribs_close(sin(into * 7.0) * 0.4 * (1.0 - up))
	if into >= d.hunt_stuck:
		_finish(time)


func _finish(time: float) -> void:
	cut()
	_boss._move_duration = time


## The commander, its eyes and its two blades are all that stay lit.
func _light(cmd: Node3D) -> void:
	if not is_instance_valid(_night) or _night.is_closing():
		return
	var d := _boss.cdata
	var spots: Array[Array] = []
	if cmd != null:
		spots.append([cmd.global_position + Vector3.UP, 2.2, 0.0])
	var head := _boss.get_node_or_null(^"Model/CentipedeFx/Head") as Node3D
	if head != null and step != Step.BLINK:
		var forward := _boss._combo_forward()
		var side := Vector3.UP.cross(forward)
		var open := 1.0 if step in [Step.LISTEN, Step.POUNCE, Step.CHOP] else 0.6
		for sign_ in [-1.0, 1.0]:
			var at: Vector3 = head.global_position + forward * d.body(EYE_AHEAD) + Vector3.UP * d.body(EYE_UP) \
					+ side * d.body(EYE_SIDE) * sign_
			spots.append([at, 0.55 if step == Step.LISTEN else 0.4, open])
	for path: NodePath in [^"Model/CentipedeFx/ScytheR/BladeGlowR", ^"Model/CentipedeFx/ScytheL/BladeGlowL"]:
		var blade := _boss.get_node_or_null(path) as Node3D
		if blade != null:
			spots.append([blade.global_position, 1.3, 0.0])
	_night.light(spots)


func _face(point: Vector3, degrees_per_second: float, delta: float) -> void:
	var offset := (point - _boss.global_position).slide(Vector3.UP)
	if offset.length_squared() > 0.04:
		_boss.rotation.y = rotate_toward(_boss.rotation.y, atan2(offset.x, offset.z), deg_to_rad(degrees_per_second) * delta)


func _enter(next: Step, time: float) -> void:
	step = next
	_since = time


func _close_meter() -> void:
	if _meter != null:
		_meter.queue_free()
		_meter = null
