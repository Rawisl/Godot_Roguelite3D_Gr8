class_name DemonRigModel
extends DemonModel
## Moves a demon that is one skin over a skeleton, by the clips that came with it: idle, walk, attack (a plain hit or
## shot), blow (the blow of its kind), cast (a channel, over and over) and stagger. A clip follows the unit and never leads
## it: a wind-up is as far along as the unit's own, so the hand lands as the hit does, whatever the wind-up lasts.
## Clips move only while they are seen: not in the dark, not outside the view.

## Seconds one clip takes to pass into the next.
const PASS := 0.14
const PASS_SLOW := 0.24
## Metres a demon may lie outside the view and still move, for its arms and its shadow.
const VIEW_MARGIN := 3.0
## A wind-up this far along when it ends has landed; one that ends before was cut short.
const LANDED := 0.85
## Metres a second below which it stands.
const STANDS := 0.15

## Metres it covers in one round of its walk clip, and the seconds at which the hits of its clips land.
@export var walk_length: float = 1.5
@export var attack_strike: float = 0.45
@export var blow_strike: float = 0.8

var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _anchors: Dictionary[int, BoneAttachment3D] = {}
var _clip: StringName = &""
var _at := 0.0
var _long := 0.0
var _loops := false
## Seconds of the clip not shown yet, while it was out of view.
var _owed := 0.0
var _was_winding := false
## A clip the unit asked for (play_move): its speed, and how long it holds.
var _move: StringName = &""
var _move_speed := 1.0
var _move_left := 0.0
## Where the model still lies from its place, and the seconds left of the way.
var _slide := Vector3.ZERO
var _slide_time := 0.0
var _slide_left := 0.0

## Kept from its place for as long as the unit says, on top of a slide.
var lean := Vector3.ZERO:
	set(value):
		lean = value
		_put()

static var _view_frame := -1
static var _view: Array[Plane] = []


func _ready() -> void:
	_unit = _find_unit()
	_clock = randf() * TAU
	_player = find_child("AnimationPlayer") as AnimationPlayer
	_skeleton = find_child("Skeleton3D") as Skeleton3D
	if _player == null:
		return
	# Enemy drives a player of that name by the clips of the skeleton army.
	_player.name = "DemonClips"
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_play(&"idle", 0.0)
	# Not every demon of a pack in step.
	_step(randf() * _long)


func _process(delta: float) -> void:
	if _unit != null:
		delta *= TimeManager.arena_scale_for(_unit)
	_tick_slide(delta)
	if _player == null or (_unit != null and (_unit.is_dead or _unit.frozen_timer > 0.0)):
		return
	_clock += delta
	if hover != 0.0 or hover_drift != 0.0:
		_skeleton.get_parent_node_3d().position.y = hover + sin(_clock * 2.0) * hover_drift
	_step(_follow(delta))


#region Which clip, and how far
## Takes up the clip that fits what the unit does and returns the seconds it goes on by.
func _follow(delta: float) -> float:
	if _unit == null:
		return delta
	if _move != &"":
		_move_left -= delta
		if (_at < _long if not _loops else _move_left > 0.0) and _move_goes_on():
			return delta * _move_speed
		_move = &""
	var strike := 0.0
	var share := -1.0
	var clip: StringName = &"blow"
	if _unit.is_blowing():
		strike = blow_strike
		share = _unit.blow_share()
	else:
		clip = &"attack"
		strike = attack_strike
		share = _unit.attack_share()
	if share >= 0.0 and has_clip(clip):
		if _is_past_wind_up():
			return delta
		if not _was_winding or _clip != clip:
			_play(clip, PASS)
		_was_winding = true
		return maxf(share * strike - _at, 0.0)
	if _was_winding:
		_was_winding = false
		strike = blow_strike if _clip == &"blow" else attack_strike
		if _at >= strike * LANDED:
			# On to the hit itself in the frame it is dealt.
			return maxf(strike - _at, 0.0) + delta
		_at = _long
	var speed := Vector2(_unit.velocity.x, _unit.velocity.z).length()
	if (_clip == &"attack" or _clip == &"blow") and _at < _long and speed < STANDS and not _unit.is_casting():
		if _unit.current_state != Enums.EnemyState.STAGGER:
			return delta
	if _unit.current_state == Enums.EnemyState.STAGGER and has_clip(&"stagger"):
		if _clip != &"stagger":
			_play(&"stagger", 0.05)
		return delta
	if _unit.is_casting() and has_clip(&"cast"):
		_turn_to(&"cast", 0.3)
		return delta
	if speed > STANDS:
		_turn_to(&"walk", PASS_SLOW)
		return delta * speed * _long / maxf(walk_length * _size(), 0.01)
	_turn_to(&"idle", PASS_SLOW)
	return delta


## True while the wind-up is over and the unit still counts its blow, as a leech in its leap.
func _is_past_wind_up() -> bool:
	return false


## False once the unit has moved on from what it asked for. Override.
func _move_goes_on() -> bool:
	return _unit == null or _unit.current_state != Enums.EnemyState.STAGGER


func _turn_to(clip: StringName, pass_time: float) -> void:
	if _clip != clip:
		_play(clip, pass_time)


func _size() -> float:
	return _skeleton.global_basis.get_scale().x


## Plays a clip once in that many game seconds, over whatever else it would show.
func play_move(clip: StringName, seconds: float) -> void:
	if not has_clip(clip):
		return
	_was_winding = false
	_play(clip, 0.05)
	_move = clip
	_move_speed = _long / maxf(seconds, 0.05)


## Plays a clip once so that its hit lands in that many game seconds.
func play_strike(clip: StringName, seconds: float) -> void:
	play_move(clip, seconds)
	if _move == clip:
		_move_speed = (blow_strike if clip == &"blow" else attack_strike) / maxf(seconds, 0.05)


## Plays a clip over and over for that many game seconds.
func hold_clip(clip: StringName, seconds: float) -> void:
	play_move(clip, seconds)
	_move_speed = 1.0
	_move_left = seconds


func has_clip(clip: StringName) -> bool:
	return _player != null and _player.has_animation(clip)


func _play(clip: StringName, pass_time: float) -> void:
	if not has_clip(clip):
		return
	_clip = clip
	_at = 0.0
	_owed = 0.0
	var animation := _player.get_animation(clip)
	_long = animation.length
	_loops = animation.loop_mode != Animation.LOOP_NONE
	_player.play(clip, pass_time)
	_player.seek(0.0)


func _step(seconds: float) -> void:
	_at += seconds
	_owed += seconds
	if _loops:
		_at = fmod(_at, _long)
	if _owed <= 0.0 or (_unit != null and _unit.in_dark) or not _is_in_view():
		return
	_player.advance(_owed)
	_owed = 0.0


func _is_in_view() -> bool:
	if not is_inside_tree():
		return false
	var frame := Engine.get_process_frames()
	if frame != _view_frame:
		_view_frame = frame
		var camera := get_viewport().get_camera_3d()
		_view = camera.get_frustum().slice(2) if camera != null else ([] as Array[Plane])
	var margin := VIEW_MARGIN * _size()
	for side in _view:
		if side.distance_to(_skeleton.global_position) > margin:
			return false
	return true
#endregion


#region Its place
## Starts the model that far from its place, in the unit's own space, and brings it there in that many game seconds.
func slide_from(offset: Vector3, seconds: float) -> void:
	_slide = offset
	_slide_time = maxf(seconds, 0.01)
	_slide_left = _slide_time
	_put()


func _tick_slide(delta: float) -> void:
	if _slide_left <= 0.0:
		return
	_slide_left = maxf(0.0, _slide_left - delta)
	_put()


func _put() -> void:
	position = lean + (_slide * (_slide_left / _slide_time) if _slide_left > 0.0 else Vector3.ZERO)
#endregion


#region Its parts
## A place on a part of the body that effects can hang on, and where on it: offset is from the joint of the part as the body
## rests. It goes on the nearest bone down that part, so a light in the hand stays in the hand when the elbow bends.
## Returns [node, offset on it], or an empty array without that part.
func anchor_at(part_name: String, offset: Vector3) -> Array:
	var part := _skeleton.find_bone(part_name) if _skeleton != null else -1
	if part < 0:
		return []
	var spot := _skeleton.get_bone_global_rest(part).origin + offset
	var best := part
	var best_gap := INF
	for bone in _part_bones(part_name, part):
		var gap := _skeleton.get_bone_global_rest(bone).origin.distance_to(spot)
		if gap < best_gap:
			best = bone
			best_gap = gap
	return [_anchor(best), spot - _skeleton.get_bone_global_rest(best).origin]


func _part_bones(part_name: String, part: int) -> PackedInt32Array:
	var bones := PackedInt32Array([part])
	var limb := part_name.begins_with("Arm") or part_name.begins_with("Leg")
	for bone in _skeleton.get_bone_count():
		var above := _skeleton.get_bone_parent(bone)
		if not above in bones or bone == part:
			continue
		var bone_name := _skeleton.get_bone_name(bone)
		# The trunk ends where head and limbs begin.
		if limb or not (bone_name == "Head" or bone_name.begins_with("Arm") or bone_name.begins_with("Leg") or bone_name.begins_with("Hind")):
			bones.append(bone)
	return bones


func _anchor(bone: int) -> BoneAttachment3D:
	if not _anchors.has(bone):
		var anchor := BoneAttachment3D.new()
		anchor.name = "On" + _skeleton.get_bone_name(bone)
		_skeleton.add_child(anchor)
		anchor.bone_name = _skeleton.get_bone_name(bone)
		_anchors[bone] = anchor
	return _anchors[bone]
#endregion
