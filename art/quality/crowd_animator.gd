class_name CrowdAnimator
extends Node
## Spreads the poses of a crowd over the frames. A skeleton that moves has its whole mesh skinned again by the
## renderer, and on the web that is most of what a frame with 70 units costs. A regular unit's pose moves on:
## - never while it is out of view, hidden, or held still (frozen, or stopped by a hit);
## - every far_wait frames when it is small on screen, every mid_wait frames when it is closer;
## - every acting_wait frames when it stands next to the commander or plays a clip that does not loop (a swing, a
##   skill, its death), and every frame when both are true, so a blow to dodge is always shown in full.
## Bosses and the commander keep the engine's own pace, and so does every unit in a scene without this node.
## Only the picture waits: the time a clip did not show is added up and played at its next pose, and a clip that
## does not loop still ends when it should, as some units wait for that.

## Metres around the commander in which a unit counts as next to them.
@export var near_hero := 5.0
## Metres from the camera past which a unit counts as far.
@export var far_distance := 42.0
@export var acting_wait := 2
@export var mid_wait := 3
@export var far_wait := 4
## Most poses in one frame; what is over it waits for the next. Blows next to the commander are never put off.
@export var poses_max := 28
## Metres a unit's body reaches from its middle, so one at the edge of the screen counts as in view.
@export var body_reach := 2.5

## Poses moved on in the last frame, for tests and measuring.
var poses := 0

var _clips: Array[Clip] = []
## Where the next frame starts, so the same units are not put off every time.
var _first := 0


## One AnimationPlayer of a unit. A rider has two: its own and the horse's.
class Clip extends RefCounted:
	var unit: Enemy
	var player: AnimationPlayer
	var playing := &""
	var loops := true
	var length := 0.0
	## Seconds of the clip not shown yet.
	var owed := 0.0
	## Frames since the last pose.
	var waited := 0
	## Due now, however short it has waited: a new clip shows without delay.
	var is_fresh := false
	## Where the last pose left the clip; anywhere else means a script has moved it.
	var left_at := -1.0

	## Adds a frame to what is owed. A clip started or moved by a script owes nothing from before that.
	func tick(delta: float) -> void:
		if player.assigned_animation != playing:
			playing = player.assigned_animation
			var clip := player.get_animation(playing)
			loops = clip.loop_mode != Animation.LOOP_NONE
			length = clip.length
			_start_over()
		elif player.current_animation_position != left_at:
			_start_over()
		owed += delta * player.speed_scale
		waited += 1

	func _start_over() -> void:
		owed = 0.0
		left_at = player.current_animation_position
		is_fresh = true

	## owed is below 0 for a clip played backwards, which ends at its start.
	func has_ended() -> bool:
		if loops:
			return false
		return -owed >= left_at if owed < 0.0 else owed >= length - left_at

	func pose() -> void:
		player.advance(owed / player.speed_scale)
		owed = 0.0
		waited = 0
		is_fresh = false
		left_at = player.current_animation_position if player.is_playing() else -1.0


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	for unit in get_tree().get_nodes_in_group(&"enemy"):
		_on_node_added(unit)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)
	for clip in _clips:
		_let_go(clip)
	_clips.clear()


func _on_node_added(node: Node) -> void:
	if node is Enemy:
		# Once it is ready: some models are put together in _ready.
		_watch.call_deferred(node)


func _watch(node: Variant) -> void:
	if not is_instance_valid(node) or not is_inside_tree():
		return
	var unit := node as Enemy
	if unit == null or not unit.is_inside_tree() or unit.is_boss() or unit.get_viewport() != get_viewport() \
			or _clips.any(func(clip: Clip) -> bool: return clip.unit == unit):
		return
	for player: AnimationPlayer in unit.find_children("*", "AnimationPlayer", true, false):
		var root := player.get_node_or_null(player.root_node)
		if root == null or root.find_children("*", "Skeleton3D", true, false).is_empty():
			continue
		var clip := Clip.new()
		clip.unit = unit
		clip.player = player
		# Units that came out together do not all move on in the same frame.
		clip.waited = _clips.size() % far_wait
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_clips.append(clip)
	if not unit.tree_exiting.is_connected(_forget):
		unit.tree_exiting.connect(_forget.bind(unit), CONNECT_ONE_SHOT)


## A unit taken out of the tree and put back in comes through _on_node_added again.
func _forget(unit: Enemy) -> void:
	for clip in _clips:
		if clip.unit == unit:
			_let_go(clip)
	_clips = _clips.filter(func(clip: Clip) -> bool: return clip.unit != unit)


func _let_go(clip: Clip) -> void:
	if is_instance_valid(clip.player):
		clip.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


func _process(delta: float) -> void:
	poses = 0
	if _clips.is_empty():
		return
	var view := CameraView.of(get_viewport())
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	var put_off := -1
	# A pose may end a clip, and whoever hears of that may take a unit out of the tree.
	var clips := _clips
	for i in clips.size():
		var at := (_first + i) % clips.size()
		var clip := clips[at]
		if not is_instance_valid(clip.player) or not clip.player.can_process() or not clip.player.is_playing():
			continue
		clip.tick(delta)
		if clip.player.speed_scale == 0.0:
			continue
		var wait := _wait_of(clip, view, hero)
		if wait == 0:
			if not clip.has_ended():
				continue
		elif clip.waited < wait and not clip.is_fresh:
			continue
		elif wait > 1 and poses >= poses_max:
			if put_off < 0:
				put_off = at
			continue
		clip.pose()
		poses += 1
	_first = maxi(put_off, 0)


## Frames between two poses of the clip now; 0 while nobody can see it.
func _wait_of(clip: Clip, view: CameraView, hero: Node3D) -> int:
	if not view.has_camera:
		return 1
	var at := clip.unit.global_position
	if not clip.unit.is_visible_in_tree() or not view.sees(at + Vector3.UP, body_reach):
		return 0
	var is_near := hero != null and at.distance_squared_to(hero.global_position) <= near_hero * near_hero
	if not clip.loops:
		return 1 if is_near else acting_wait
	if is_near:
		return acting_wait
	return far_wait if at.distance_squared_to(view.eye) > far_distance * far_distance else mid_wait
