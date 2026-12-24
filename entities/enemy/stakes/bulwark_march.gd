class_name BulwarkMarch
extends RefCounted
## The Iron Wall's own move. He sinks behind his gate and marches on the Fortress: towers' shots
## break on it. The commander's blows wear at his stance (a skill counts for more, a blow from behind
## double); broken, the gate swings aside and he drops to a knee, open to everything. Not broken in
## time, or at the Fortress, he slams the gate down: a great blow all round, and he patches his
## armour. So it is worth his skills, right now.
## Bulwark runs it like BulwarkStakes: pick(), begin(), tick(), feed(), cut().

const MARCH := &"gate_march"
const MARCH_ID := 24
const WALK_LIBRARY := &"gate_march"
const WALK := &"gate_march/walk"
## The kneel: the fall, stopped on the knee.
const CLIP_KNEEL := &"general/Death_A"
const KNEEL_AT := 0.8
const KNEEL_SPEED := 1.6
## Down there he reels: no pack clip has it, so it is built on the kneel. Per bone, the swing each
## way (degrees) and how far behind the head it runs (radians).
const DAZE := &"gate_march/daze"
const DAZE_TIME := 1.6
const DAZE_KEYS := 12
const DAZE_SWAY := {
	"head": [Vector3(14, 20, 22), 0.0],
	"chest": [Vector3(9, 6, 10), 0.6],
	"spine": [Vector3(5, 0, 7), 0.9],
	"upperarm.l": [Vector3(12, 0, 9), -0.8],
	"upperarm.r": [Vector3(12, 0, 9), -0.8],
	"lowerarm.l": [Vector3(0, 0, 14), -1.4],
	"lowerarm.r": [Vector3(0, 0, 14), -1.4],
}
## The whole body rocks with it (degrees).
const DAZE_ROCK := 5.0
## Seconds it takes to get up again.
const RISE := 0.6
## Bones that keep walking while the rest holds the gate up.
const LEG_BONES: Array[String] = ["root", "hips", "upperleg", "lowerleg", "foot", "toes"]
## Forward lean on the march (degrees).
const LEAN := 11.0
const STEP_DUST := 0.42
## A skill hit counts only this often, so one many-ticked skill is not the whole stance.
const SKILL_GAP := 0.3
const METER_HEIGHT := 4.6
const METER_COLOR := Color(1.0, 0.55, 0.1)
const SPARK := Color(1.0, 0.8, 0.4)

enum Step { RAISE, MARCH, BROKEN, SLAM }

var step := Step.RAISE
var cooldown_left := 0.0
## How much of his stance has been worn away.
var worn := 0.0

var _boss: Bulwark
var _since := 0.0
var _skill_gap := 0.0
var _dust_left := 0.0
var _shove_left := 0.0
var _spark_left := 0.0
var _spot := Vector3.INF
var _model_rest := Vector3.INF
var _meter: BossMeter
var _stars: Node3D
var _rising := false


func _init(boss: Bulwark) -> void:
	_boss = boss


func reset() -> void:
	var d := _boss.data as BossData
	cooldown_left = d.march_first_delay if d != null else 0.0


func cool_down(delta: float) -> void:
	cooldown_left = maxf(0.0, cooldown_left - delta)


## True while his gate is up in front of him.
func is_guarding() -> bool:
	return _boss._special == MARCH and step in [Step.RAISE, Step.MARCH]


func pick(distance: float) -> StringName:
	var d := _boss.data as BossData
	if not _boss.has_shield() or cooldown_left > 0.0 or distance > d.march_distance:
		return &""
	return MARCH


func begin(from_ai: bool) -> void:
	var d := _boss.data as BossData
	if not _boss.has_shield():
		return
	_boss._begin_special(MARCH, MARCH_ID, from_ai)
	cooldown_left = d.march_cooldown
	worn = 0.0
	_dust_left = 0.0
	_shove_left = 0.0
	_enter(Step.RAISE)
	_face(_goal(), 1.0)
	var speed := _boss._combo_speed()
	_boss.attack_step_started.emit(MARCH_ID, &"MARCH_WINDUP", Bulwark.CLIP_BLOCKING, d.march_raise / speed)
	_boss._play_special_clip(Bulwark.CLIP_BLOCKING, speed, 0.2)
	_meter = BossMeter.open(_boss.get_parent(), _boss, METER_HEIGHT, &"hud.posture_break", METER_COLOR)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"charge")


func tick(delta: float) -> void:
	var d := _boss.data as BossData
	var into := _boss._special_time - _since
	_skill_gap = maxf(0.0, _skill_gap - delta)
	_spark_left = maxf(0.0, _spark_left - delta)
	match step:
		Step.RAISE:
			_lean(LEAN * clampf(into / d.march_raise, 0.0, 1.0))
			if into >= d.march_raise:
				_set_off()
		Step.MARCH:
			_advance(delta)
			_shove(delta)
			if into >= d.march_time or _at_the_fortress():
				_wind_slam()
		Step.BROKEN:
			_tick_broken(into)
		Step.SLAM:
			_tick_slam(into)


## One hit on him while the gate is up.
func feed(info: DamageInfo) -> void:
	if not is_guarding() or not info.is_from_commander() or info.is_dot or info.is_passive:
		return
	var d := _boss.data as BossData
	var points := 1.0
	if info.is_skill:
		if _skill_gap > 0.0:
			return
		_skill_gap = SKILL_GAP
		points = d.march_skill_points
	var cmd := _boss._get_valid_commander()
	if cmd != null and _boss._combo_forward().dot((cmd.global_position - _boss.global_position).slide(Vector3.UP).normalized()) < -0.2:
		points *= d.march_back_mult
	worn += points
	if _meter != null:
		_meter.set_fill(worn / d.march_break_points)
	if worn >= d.march_break_points:
		_break()


## A tower's shot stopping on the gate shows it.
func take_shot() -> void:
	if _spark_left > 0.0:
		return
	_spark_left = 0.12
	var at := _boss.global_position + _boss._combo_forward() * 1.4 \
			+ Vector3(randf_range(-0.6, 0.6), randf_range(1.4, 2.6), randf_range(-0.6, 0.6))
	CentipedeFlair.burst(_boss.get_parent(), at, 8, SPARK, 0.16, Vector2(2.0, 5.0), Vector3(0, -10, 0), 70.0, 0.1)


## Whatever was running stops here.
func cut() -> void:
	if _spot.is_finite():
		EventBus.telegraph_cancelled.emit(&"stomp", _spot)
		_spot = Vector3.INF
	_close_meter()
	if is_instance_valid(_stars):
		_stars.queue_free()
	_stars = null
	_lean(NAN)
	step = Step.RAISE


# --- On the march ------------------------------------------------------------------------------

func _set_off() -> void:
	var d := _boss.data as BossData
	_enter(Step.MARCH)
	var speed := _walk_speed()
	_boss.attack_step_started.emit(MARCH_ID, &"MARCH", WALK, d.march_time)
	_boss._play_special_clip(_walk_clip(), speed / Bulwark.WALK_ANIM_BASE_SPEED, 0.2)


func _walk_speed() -> float:
	var d := _boss.data as BossData
	return d.move_speed * d.march_speed_mult * _boss._combo_speed() * _boss.get_slow_factor()


## The Fortress, or the commander where there is none.
func _goal() -> Vector3:
	if not _boss.in_hazard_trial and not _boss.in_hazard_room:
		var fortress := _boss.get_tree().get_first_node_in_group(&"fortress") as Node3D
		if fortress != null:
			return _boss._get_attack_point(fortress)
	var cmd := _boss._get_valid_commander()
	return cmd.global_position if cmd != null else _boss.global_position + _boss._combo_forward() * 10.0


func _at_the_fortress() -> bool:
	if _boss.in_hazard_trial or _boss.in_hazard_room or _boss.get_tree().get_first_node_in_group(&"fortress") == null:
		return false
	return (_goal() - _boss.global_position).slide(Vector3.UP).length() <= (_boss.data as BossData).march_reach


func _face(point: Vector3, share: float) -> void:
	var offset := (point - _boss.global_position).slide(Vector3.UP)
	if offset.length_squared() > 0.04:
		_boss.rotation.y = lerp_angle(_boss.rotation.y, atan2(offset.x, offset.z), share)


func _advance(delta: float) -> void:
	var goal := _goal()
	var next := goal
	var nav := _boss.nav
	if nav != null and nav.get_navigation_map().is_valid() \
			and not NavigationServer3D.map_get_regions(nav.get_navigation_map()).is_empty():
		nav.target_position = goal
		var step_to := nav.get_next_path_position()
		if (step_to - _boss.global_position).slide(Vector3.UP).length() > 0.3:
			next = step_to
	_face(next, 1.0 - exp(-4.0 * delta))
	var motion := _boss._combo_forward() * _walk_speed() * delta
	var hit := _boss.move_and_collide(motion)
	if hit != null:
		_boss.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	_dust_left -= delta
	if _dust_left <= 0.0:
		_dust_left = STEP_DUST
		CentipedeFlair.burst(_boss.get_parent(), _boss.global_position + _boss._combo_forward() + Vector3.UP * 0.2, 10,
				CentipedeFlair.DUST, 1.3, Vector2(1.0, 3.0), Vector3(0, -2, 0), 80.0, 0.6)
		EventBus.screen_shake_requested.emit(0.1, &"stomp")
		EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"block")


## Whoever stands before the gate is driven back.
func _shove(delta: float) -> void:
	var d := _boss.data as BossData
	_shove_left = maxf(0.0, _shove_left - delta)
	var cmd := _boss._get_valid_commander()
	if cmd == null or _shove_left > 0.0:
		return
	var offset := (cmd.global_position - _boss.global_position).slide(Vector3.UP)
	if offset.length() > d.march_shove_reach or _boss._combo_forward().dot(offset.normalized()) < 0.5:
		return
	_shove_left = 0.8
	_boss._apply_combo_hit(cmd, d.march_shove_damage, d.march_shove_knockback)


# --- Broken ------------------------------------------------------------------------------------

func _break() -> void:
	var d := _boss.data as BossData
	_enter(Step.BROKEN)
	_rising = false
	_close_meter()
	_lean(NAN)
	_boss.attack_step_started.emit(MARCH_ID, &"MARCH_BROKEN", CLIP_KNEEL, d.march_broken_time)
	_boss._play_special_clip(CLIP_KNEEL, KNEEL_SPEED, 0.08)
	_stars = BulwarkStakes.daze(_boss)
	_stars.position = Vector3(0.0, 2.9, 0.5)
	CentipedeFlair.burst(_boss.get_parent(), _boss.global_position + _boss._combo_forward() * 1.4 + Vector3.UP * 2.0, 18,
			SPARK, 0.2, Vector2(3.0, 7.0), Vector3(0, -12, 0), 80.0, 0.3)
	EventBus.screen_shake_requested.emit(0.5, &"stomp")
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"shield_break")


## Down on a knee, reeling there, and up again at the end.
func _tick_broken(into: float) -> void:
	var d := _boss.data as BossData
	var player := _boss.anim_player
	if player != null and player.has_animation(CLIP_KNEEL):
		if into >= d.march_broken_time - RISE:
			if not _rising:
				_rising = true
				_lean(NAN)
				player.speed_scale = -KNEEL_AT / RISE
				player.play(CLIP_KNEEL, 0.15)
				player.seek(KNEEL_AT, true)
		elif player.assigned_animation == CLIP_KNEEL and player.current_animation_position >= KNEEL_AT:
			player.speed_scale = 1.0
			player.play(reel_clip(player, CLIP_KNEEL, KNEEL_AT, &"daze"), 0.2)
		elif player.assigned_animation == DAZE:
			_lean(0.0, DAZE_ROCK * sin(TAU * into / DAZE_TIME))
	if into >= d.march_broken_time:
		_boss._finish_special()


## A looping sway built on one pose of the clip base (at seconds in), length seconds round: by
## default the stagger, head lolling, body swaying, arms hanging. Kept in this boss's own run-time
## library under name.
static func reel_clip(player: AnimationPlayer, base: StringName, at: float, name: StringName,
		sways: Dictionary = DAZE_SWAY, length: float = DAZE_TIME) -> StringName:
	var clip := StringName("%s/%s" % [WALK_LIBRARY, name])
	if player.has_animation(clip):
		return clip
	var pose := player.get_animation(base)
	var daze := Animation.new()
	daze.length = length
	daze.loop_mode = Animation.LOOP_LINEAR
	for track in pose.get_track_count():
		var path := pose.track_get_path(track)
		match pose.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				var move := daze.add_track(Animation.TYPE_POSITION_3D)
				daze.track_set_path(move, path)
				daze.position_track_insert_key(move, 0.0, pose.position_track_interpolate(track, at))
			Animation.TYPE_ROTATION_3D:
				var turn := daze.add_track(Animation.TYPE_ROTATION_3D)
				daze.track_set_path(turn, path)
				var rest := pose.rotation_track_interpolate(track, at)
				var sway: Array = sways.get(String(path.get_concatenated_subnames()), [Vector3.ZERO, 0.0])
				var swing: Vector3 = sway[0]
				for key in DAZE_KEYS + 1:
					var phase: float = TAU * key / DAZE_KEYS + float(sway[1])
					var off := Vector3(swing.x * sin(phase), swing.y * cos(phase), swing.z * sin(phase))
					daze.rotation_track_insert_key(turn, length * key / DAZE_KEYS,
							rest * Quaternion.from_euler(off * (PI / 180.0)))
	_library(player).add_animation(name, daze)
	return clip


## The clips made at run time for one boss.
static func _library(player: AnimationPlayer) -> AnimationLibrary:
	if not player.has_animation_library(WALK_LIBRARY):
		player.add_animation_library(WALK_LIBRARY, AnimationLibrary.new())
	return player.get_animation_library(WALK_LIBRARY)


# --- The slam ----------------------------------------------------------------------------------

func _wind_slam() -> void:
	var d := _boss.data as BossData
	_enter(Step.SLAM)
	_close_meter()
	_lean(NAN)
	var speed := _boss._combo_speed()
	_spot = _boss.global_position + _boss._combo_forward() * 1.8
	EventBus.telegraph_started.emit(&"stomp", _spot, d.march_slam_radius, d.march_slam_windup / speed)
	_boss.attack_step_started.emit(MARCH_ID, &"MARCH_SLAM_WINDUP", Bulwark.CLIP_SLAM_2H, d.march_slam_windup / speed)
	_boss._play_special_clip(Bulwark.CLIP_SLAM_2H, speed * Bulwark.STOMP_CLIP_IMPACT / maxf(0.1, d.march_slam_windup), 0.15)
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"downswing")


func _tick_slam(into: float) -> void:
	var d := _boss.data as BossData
	if into < d.march_slam_windup:
		return
	if _spot.is_finite():
		var at := _spot
		_spot = Vector3.INF
		EventBus.boss_slam_impacted.emit(at, d.march_slam_radius)
		EventBus.screen_shake_requested.emit(d.stomp_screen_shake, &"stomp")
		EventBus.bulwark_sfx.emit(_boss.get_instance_id(), &"impact")
		var hits: Array[Node3D] = []
		for target in _boss._query_stomp(at, d.march_slam_radius):
			if not target.has_method(&"take_damage") or not _boss._is_target_valid(target):
				continue
			var damage := d.march_slam_damage if target.is_in_group(&"commander") else d.march_slam_structure_damage
			if _boss._apply_combo_hit(target, damage, d.march_slam_knockback):
				hits.append(target)
		_boss.regain_armor(d.march_armor_regain)
		_boss.attack_hit.emit(MARCH_ID, &"MARCH_SLAM", hits)
		# The blow may have ended the move.
		if _boss._special != MARCH:
			return
	if into >= d.march_slam_windup + d.march_slam_recovery:
		_boss._finish_special()


func _enter(next: Step) -> void:
	step = next
	_since = _boss._special_time


func _close_meter() -> void:
	if _meter != null:
		_meter.queue_free()
		_meter = null


## Tips the body forward (and roll degrees sideways); NAN stands it up again.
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


## Legs from the walk, the rest from the guard: the gate stays up as he comes on.
func _walk_clip() -> StringName:
	var player := _boss.anim_player
	if player == null:
		return _boss._walk_clip()
	if player.has_animation(WALK):
		return WALK
	if not player.has_animation(_boss._walk_clip()) or not player.has_animation(Bulwark.CLIP_BLOCKING):
		return _boss._walk_clip()
	var walk := player.get_animation(_boss._walk_clip()).duplicate() as Animation
	for track in range(walk.get_track_count() - 1, -1, -1):
		if not _is_leg(walk.track_get_path(track)):
			walk.remove_track(track)
	var guard := player.get_animation(Bulwark.CLIP_BLOCKING)
	for track in guard.get_track_count():
		if not _is_leg(guard.track_get_path(track)):
			guard.copy_track(track, walk)
	walk.loop_mode = Animation.LOOP_LINEAR
	_library(player).add_animation(&"walk", walk)
	return WALK


static func _is_leg(path: NodePath) -> bool:
	var bone := path.get_concatenated_subnames()
	return LEG_BONES.any(func(leg: String) -> bool: return bone.begins_with(leg))
