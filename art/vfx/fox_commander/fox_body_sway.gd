class_name FoxBodySway
extends FoxPoseLayer
## Loosens the fox up on top of its run and idle clips, which hold the hips and the tail stiff: a bounce with every
## step, hips and shoulders that turn against each other, a wider swing of arms and legs, a lean into turns
## and into the start and stop of a run, a head that looks ahead of the body, and a tail that trails behind. It reads the
## clip's own time, so it stays in step at any speed. Other clips (swings, skills, death) are left as they are;
## there only the tail still trails behind a turn.
## How much of it there is in a run is the carry of the sword in hand (FoxCarry).
## Angles are in degrees, around the fox's own axes.

@export var run_clips: Array[StringName] = [&"move/Running_A"]
@export var idle_clips: Array[StringName] = [&"general/Idle_A"]
## Clips whose tail is already moved by the clip, or that must stay still.
@export var tail_clips: Array[StringName] = [&"move/Fox_Walk", &"general/Death_A", &"general/Defeat_Kneel",
	&"general/Defeat_Kneel_Loop", &"menu/Sit_Swing", &"menu/Sit_JumpDown", &"melee/Melee_2H_Attack_Spinning"]
## Seconds the added movement takes to come and go when the clip changes.
@export var fade_time := 0.18
@export var change_time := 0.25

@export_group("Idle")
## Breaths a second.
@export var breath_rate := 0.36
@export var breath := 1.8
@export var idle_tail_swing := 13.0

@export_group("Turns")
## Lean for every radian a second of turning at full run, and the most it leans.
@export var turn_lean := 2.6
@export var turn_lean_max := 15.0
## Lean for every metre a second gained or lost at the start and the end of a run, and the most of it.
@export var start_lean := 2.4
@export var start_lean_max := 13.0
## Tail drag for every radian a second of turning, and the most of it.
@export var tail_drag := 6.0
@export var tail_drag_max := 42.0
## Most the head and shoulders turn towards look_dir; further round than look_limit they look ahead again.
@export var look_max := 50.0
@export var look_limit := 115.0
## Speed at which the lean of a turn is full, in metres a second.
@export var full_speed := 6.0

## Where the fox looks, flat on the ground; zero looks straight ahead. Set by its owner every tick.
var look_dir := Vector3.ZERO
## How the sword in hand is carried. Set by its owner; the steps change over to a new one within change_time.
var carry := FoxCarry.new()

const ROOT := &"root"
const HIPS := &"hips"
const SPINE := &"spine"
const HEAD := &"head"
const ARM_L := &"upper_arm.L"
const ARM_R := &"upper_arm.R"
const HAND_R := &"hand.R"
const LEG_L := &"thigh.L"
const LEG_R := &"thigh.R"
const TAIL_1 := &"tail.1"
const TAIL_2 := &"tail.2"
const STEP_VALUES: Array[StringName] = [&"bounce", &"landing_dip", &"landing_nod", &"hip_turn", &"shoulder_turn", &"hip_tip",
	&"left_arm_swing", &"right_arm_swing", &"wrist_lift", &"leg_swing", &"tail_swing", &"tail_lift"]
const BONES: Array[StringName] = [ROOT, HIPS, SPINE, HEAD, ARM_L, ARM_R, HAND_R, LEG_L, LEG_R, TAIL_1, TAIL_2]
## Share of a loop between the start of the run clip and the left foot at its furthest forward.
const LEFT_FOOT_FORWARD := -0.03
## A jump further than this in one tick is a placement, not a move.
const PLACED_FROM := 1.5

## The steps as they are now, on their way to those of carry.
var _steps := FoxCarry.new()
var _run := 0.0
var _idle := 0.0
var _tail := 0.0
var _phase := 0.0
var _phase_rate := 0.0
var _time := 0.0
var _last_place := Vector3.INF
var _last_yaw := 0.0
var _slow_speed := 0.0
var _lean := Spring.new(10.0, 0.6)
var _pitch := Spring.new(10.0, 0.5)
var _look := Spring.new(9.0, 0.95)
var _drag := Spring.new(9.0, 0.4)
var _drag_end := Spring.new(8.0, 0.35)


## A value pulled to its target like a weight on a spring: rate is how fast, damping below 1 lets it overshoot.
class Spring:
	var at := 0.0
	var speed := 0.0
	var rate: float
	var damping: float

	func _init(new_rate: float, new_damping: float) -> void:
		rate = new_rate
		damping = new_damping

	func step(target: float, delta: float) -> void:
		speed += ((target - at) * rate * rate - 2.0 * damping * rate * speed) * delta
		at += speed * delta

	func stop() -> void:
		at = 0.0
		speed = 0.0


func _bones() -> Array[StringName]:
	return BONES


## How much of the run's and of the idle's movement is on, 0 to 1.
func run_weight() -> float:
	return _run


## Radians into its steps, 0 with the left foot at its furthest forward.
func step_angle() -> float:
	return (_phase - LEFT_FOOT_FORWARD) * TAU


## Degrees whatever hangs loose behind the fox swings out in a turn, as the tail does.
func trailing() -> float:
	return _drag.at


func idle_weight() -> float:
	return _idle


func _process(delta: float) -> void:
	_time += delta
	if _player == null:
		return
	var change := 1.0 - exp(-3.0 * delta / maxf(change_time, 0.01))
	for value in STEP_VALUES:
		_steps.set(value, lerpf(_steps.get(value), carry.get(value), change))
	var clip := _player.assigned_animation
	var step := delta / maxf(fade_time, 0.01)
	_run = move_toward(_run, 1.0 if run_clips.has(clip) else 0.0, step)
	_idle = move_toward(_idle, 1.0 if idle_clips.has(clip) else 0.0, step)
	_tail = move_toward(_tail, 0.0 if tail_clips.has(clip) else 1.0, step)
	if run_clips.has(clip) and _player.is_playing():
		var length := maxf(_player.current_animation_length, 0.01)
		_phase = _player.current_animation_position / length
		_phase_rate = _player.get_playing_speed() / length
	elif _run > 0.0:
		# The clip is gone; the steps run on while they fade.
		_phase += _phase_rate * delta


func _physics_process(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or delta <= 0.0:
		return
	var place := skeleton.global_position
	var front := skeleton.global_basis.z
	var yaw := atan2(front.x, front.z)
	if not _last_place.is_finite() or place.distance_to(_last_place) > PLACED_FROM:
		_last_place = place
		_last_yaw = yaw
		_slow_speed = 0.0
		for spring: Spring in [_lean, _pitch, _look, _drag, _drag_end]:
			spring.stop()
		return
	var moved := (place - _last_place) / delta
	_last_place = place
	var turning := clampf(angle_difference(_last_yaw, yaw) / delta, -14.0, 14.0)
	_last_yaw = yaw
	var ahead := Vector3(sin(yaw), 0.0, cos(yaw))
	var speed := clampf(moved.dot(ahead), -full_speed, full_speed)
	_slow_speed = lerpf(_slow_speed, speed, 1.0 - exp(-5.0 * delta))
	_lean.step(clampf(-turning * turn_lean * absf(speed) / full_speed, -turn_lean_max, turn_lean_max), delta)
	_pitch.step(clampf((speed - _slow_speed) * start_lean, -start_lean_max, start_lean_max), delta)
	_drag.step(clampf(-turning * tail_drag, -tail_drag_max, tail_drag_max), delta)
	_drag_end.step(_drag.at, delta)
	_look.step(_look_angle(yaw), delta)


## Rocks the body back on its heels, as it lands from a leap facing the way it went: degrees a second.
func brake(speed: float) -> void:
	_pitch.speed -= speed


## Degrees from the way the body faces to look_dir, within what the neck can do.
func _look_angle(yaw: float) -> float:
	if look_dir.is_zero_approx():
		return 0.0
	var angle := rad_to_deg(angle_difference(yaw, atan2(look_dir.x, look_dir.z)))
	return clampf(angle, -look_max, look_max) if absf(angle) <= look_limit else 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _ids.is_empty():
		return
	var free := maxf(_run, _idle)
	if free <= 0.0 and _tail <= 0.0:
		return
	if free > 0.0:
		_pose_body(skeleton, free)
	if _tail > 0.0:
		_pose_tail(skeleton)


func _pose_body(skeleton: Skeleton3D, free: float) -> void:
	# stride is 1 with the left foot at its furthest forward, -1 with the right one; load is 1 in the middle of
	# a landing and -1 between two steps.
	var step := (_phase - LEFT_FOOT_FORWARD) * TAU
	var stride := cos(step) * _run
	var carried_left := sin(step) * _run
	var load := -cos(step * 2.0)
	var late_load := -cos(step * 2.0 - 0.7)
	var breathing := sin(_time * breath_rate * TAU) * breath * _idle
	var late_breathing := sin(_time * breath_rate * TAU - 0.9) * breath * _idle

	# The whole body leans around the ground between the feet; half of the lean is in the chest.
	var lean := _lean.at * free
	_turn(skeleton, ROOT, Vector3(0.0, 0.0, lean * 0.55))
	_shift(skeleton, ROOT, _steps.bounce * (0.5 - 0.5 * load) * _run + absf(sin(deg_to_rad(lean * 0.55))) * 0.12)

	var hips := Vector3(0.0, -_steps.hip_turn * stride, _steps.hip_tip * carried_left)
	_turn(skeleton, HIPS, hips)
	# The legs hang straight under hips that turn.
	_turn(skeleton, LEG_L, Vector3(-_steps.leg_swing * stride, 0.0, 0.0) - hips)
	_turn(skeleton, LEG_R, Vector3(_steps.leg_swing * stride, 0.0, 0.0) - hips)

	var look := _look.at * free
	var pitch := _pitch.at * free
	var chest := Vector3(pitch + _steps.landing_nod * late_load * _run - breathing,
			_steps.shoulder_turn * stride + look * 0.35, lean * 0.45 - _steps.hip_tip * 1.3 * carried_left)
	_turn(skeleton, SPINE, chest)
	_shift(skeleton, SPINE, -_steps.landing_dip * (0.5 + 0.5 * load) * _run)
	# The head stays level and looks where the fox goes.
	_turn(skeleton, HEAD, Vector3(-pitch * 0.6 - _steps.landing_nod * 0.8 * load * _run + late_breathing * 0.8,
			-(_steps.shoulder_turn - _steps.hip_turn) * stride + look * 0.65, -lean * 0.6 + _steps.hip_tip * 0.3 * carried_left))
	_shift(skeleton, HEAD, -_steps.landing_dip * 0.7 * (0.5 + 0.5 * late_load) * _run)

	_turn(skeleton, ARM_L, Vector3(_steps.left_arm_swing * stride + pitch - late_breathing, 0.0, -late_breathing))
	_turn(skeleton, ARM_R, Vector3(-_steps.right_arm_swing * stride + pitch - late_breathing, 0.0, late_breathing))
	# The wrist takes back the nod of the chest. Its turn is around the arm as it is posed now, not at rest.
	_axes[HAND_R] = skeleton.get_bone_global_pose(skeleton.get_bone_parent(_ids[HAND_R])).basis.get_rotation_quaternion() \
			if _ids[HAND_R] >= 0 else Quaternion.IDENTITY
	_turn(skeleton, HAND_R, Vector3(-chest.x * 0.7 - _steps.wrist_lift * (0.5 - 0.5 * stride) * _run, 0.0, 0.0))


func _pose_tail(skeleton: Skeleton3D) -> void:
	var step := (_phase - LEFT_FOOT_FORWARD) * TAU
	var wag := _time * breath_rate * 1.35 * TAU
	var side := _steps.tail_swing * sin(step - 0.6) * _run + idle_tail_swing * sin(wag) * _idle
	var late_side := _steps.tail_swing * 1.4 * sin(step - 1.7) * _run + idle_tail_swing * 1.5 * sin(wag - 1.0) * _idle
	var lift := _steps.tail_lift * cos(step * 2.0 - 0.9) * _run + idle_tail_swing * 0.25 * sin(wag * 2.0 - 0.6) * _idle
	var late_lift := _steps.tail_lift * 1.3 * cos(step * 2.0 - 2.0) * _run
	_turn(skeleton, TAIL_1, Vector3(lift - _pitch.at * 0.8, side + _drag.at, 0.0) * _tail)
	_turn(skeleton, TAIL_2, Vector3(late_lift - _pitch.at, late_side + _drag_end.at, 0.0) * _tail)
