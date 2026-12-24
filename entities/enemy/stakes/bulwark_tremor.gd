class_name BulwarkTremor
extends RefCounted
## The Iron Wall's move once the gate is gone. He beats the ground with the mace, several times over,
## turn about: now all round his feet, so the commander has to get out; now everywhere but there, so
## the commander has to run in to him. Which comes first is a toss. After the last the mace is stuck
## and he is open. The red on the floor says it all, so nothing is written over his head.
## Bulwark runs it: pick(), begin(), tick(), cut().

const TREMOR := &"gate_tremor"
const TREMOR_ID := 27
const DUST_BURSTS := 14
## Stuck, he heaves at the mace: per bone, the swing each way (degrees) and how far it runs behind.
const TUG_SWAY := {
	"spine": [Vector3(11, 0, 0), 0.0],
	"chest": [Vector3(9, 0, 4), -0.3],
	"head": [Vector3(-14, 0, 0), -0.6],
	"upperarm.r": [Vector3(9, 0, 0), -0.2],
	"lowerarm.r": [Vector3(12, 0, 0), -0.4],
	"upperarm.l": [Vector3(14, 0, 8), -0.9],
}
const TUG_TIME := 0.8
## Seconds at the end of it in which the mace comes free and he stands up.
const RISE := 0.7

enum Step { RAISE, STUCK }

var step := Step.RAISE
var cooldown_left := 0.0
## Blows landed this time.
var beats := 0

var _boss: Bulwark
var _since := 0.0
## Whether the coming blow is the one round his feet.
var _close := true
var _centre := Vector3.INF
var _rising := false


func _init(boss: Bulwark) -> void:
	_boss = boss


func reset() -> void:
	var d := _boss.data as BossData
	cooldown_left = d.tremor_first_delay if d != null else 0.0


func cool_down(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)


func pick(distance: float) -> StringName:
	var d := _boss.data as BossData
	if not _boss.lost_gate() or cooldown_left > 0.0 or distance > d.tremor_distance:
		return &""
	return TREMOR


## True while the coming blow lands round his feet, false while it lands everywhere else.
func is_close_blow() -> bool:
	return _close


func begin(from_ai: bool) -> void:
	var d := _boss.data as BossData
	if not _boss.lost_gate():
		return
	_boss._begin_special(TREMOR, TREMOR_ID, from_ai)
	cooldown_left = d.tremor_cooldown
	beats = 0
	_close = randf() < 0.5
	_raise()


func tick(_delta: float) -> void:
	var d := _boss.data as BossData
	var into := _boss._special_time - _since
	match step:
		Step.RAISE:
			if into >= _windup():
				_land()
		Step.STUCK:
			if not _rising and into >= d.tremor_stuck - RISE:
				_rise()
			if into >= d.tremor_stuck:
				_boss._finish_special()


## Whatever was running stops here.
func cut() -> void:
	if _centre.is_finite():
		EventBus.telegraph_cancelled.emit(&"stomp", _centre)
		_centre = Vector3.INF
	step = Step.RAISE


func _windup() -> float:
	var d := _boss.data as BossData
	return d.tremor_windup - d.tremor_quicken * beats


func _raise() -> void:
	var d := _boss.data as BossData
	step = Step.RAISE
	_since = _boss._special_time
	var speed := _boss._combo_speed()
	var long := _windup() / speed
	_centre = _boss.global_position
	if _close:
		EventBus.telegraph_started.emit(&"stomp", _centre, d.tremor_inner, long)
	else:
		EventBus.band_telegraph_started.emit(&"stomp", _centre, d.tremor_inner, d.tremor_outer, long)
	_boss.attack_step_started.emit(TREMOR_ID, &"TREMOR_OUT" if _close else &"TREMOR_IN", Bulwark.CLIP_SLAM_2H, long)
	_boss._play_special_clip(Bulwark.CLIP_SLAM_2H, speed * Bulwark.STOMP_CLIP_IMPACT / maxf(0.1, _windup()),
			0.15 if beats == 0 else 0.3)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"charge")


func _land() -> void:
	var d := _boss.data as BossData
	var at := _centre
	_centre = Vector3.INF
	var close := _close
	beats += 1
	EventBus.screen_shake_requested.emit(d.stomp_screen_shake, &"stomp")
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"impact")
	if close:
		EventBus.boss_slam_impacted.emit(at, d.tremor_inner)
	else:
		for i in DUST_BURSTS:
			var turn := TAU * i / DUST_BURSTS
			var spot := at + Vector3(sin(turn), 0.0, cos(turn)) * lerpf(d.tremor_inner, d.tremor_outer, 0.35)
			CentipedeFlair.burst(_boss.get_parent(), spot + Vector3.UP * 0.2, 8, CentipedeFlair.DUST, 1.4,
					Vector2(2.0, 5.0), Vector3(0, -5, 0), 60.0, 0.55)
	var cmd := _boss._get_valid_commander()
	if cmd != null and _caught(cmd, at, close):
		if _boss._apply_combo_hit(cmd, d.tremor_damage, d.tremor_knockback):
			_boss.attack_hit.emit(TREMOR_ID, &"TREMOR", [cmd])
	# The blow may have ended the move.
	if _boss._special != TREMOR:
		return
	_close = not _close
	if beats < d.tremor_beats:
		_raise()
		return
	step = Step.STUCK
	_since = _boss._special_time
	_boss.attack_step_started.emit(TREMOR_ID, &"TREMOR_STUCK", Bulwark.CLIP_SLAM_2H, d.tremor_stuck)
	_rising = false
	var player := _boss.anim_player
	if player != null and player.has_animation(Bulwark.CLIP_SLAM_2H):
		player.speed_scale = _boss._combo_speed()
		player.play(BulwarkMarch.reel_clip(player, Bulwark.CLIP_SLAM_2H, Bulwark.STOMP_CLIP_IMPACT, &"tug",
				TUG_SWAY, TUG_TIME), 0.2)


## The mace tears out of the ground and he stands up with it: the end of the slam's own clip.
func _rise() -> void:
	_rising = true
	var player := _boss.anim_player
	if player != null and player.has_animation(Bulwark.CLIP_SLAM_2H):
		player.speed_scale = (Bulwark.STOMP_CLIP_RECOVERED - Bulwark.STOMP_CLIP_IMPACT) / RISE * _boss._combo_speed()
		player.play(Bulwark.CLIP_SLAM_2H, 0.15)
		player.seek(Bulwark.STOMP_CLIP_IMPACT, true)
	CentipedeFlair.burst(_boss.get_parent(), _boss.get_stomp_center() + Vector3.UP * 0.2, 12, CentipedeFlair.DUST, 1.0,
			Vector2(2.0, 4.0), Vector3(0, -6, 0), 70.0, 0.45)


## Whether the blow at that centre finds the commander; one up on the wall is out of it.
func _caught(cmd: Node3D, at: Vector3, close: bool) -> bool:
	var d := _boss.data as BossData
	var offset := cmd.global_position - at
	if absf(offset.y) >= d.stomp_hit_height:
		return false
	offset.y = 0.0
	var apart := offset.length()
	return apart <= d.tremor_inner if close else apart > d.tremor_inner and apart <= d.tremor_outer
