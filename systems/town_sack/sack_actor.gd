class_name SackActor
extends RefCounted
## One body the sack drives: a real enemy, soldier or townsperson taken from wherever it stands, or a
## reinforcement. It works through a list of steps, and never jumps: every step starts from where the
## last one left the body.

## A waypoint this near counts as reached.
const NEAR := 0.12
const TURN := 10.0
## A walker that gets no nearer its waypoint for this long takes it as reached: somebody is on it.
const STUCK := 0.6

var node: Node3D
var anim: AnimationPlayer
var child := false
var soldier := false
## Taken down: it lies where it fell.
var down := false
## A raider's clips to run and to strike with, tried in order; TownSack fills them per unit.
var run_clips: Array = []
var strike_clips: Array = []
var steps: Array[Dictionary] = []

var _elapsed := 0.0
## Closest yet to the waypoint walked to, and how long since that improved.
var _closest := INF
var _stalled := 0.0
var _clip := &""
var _loops := false
## The clip has to start over even if it is already playing.
var _fresh := true


func _init(body: Node3D, player: AnimationPlayer) -> void:
	node = body
	anim = player
	if anim != null:
		anim.process_mode = Node.PROCESS_MODE_ALWAYS
		# Imported clips do not all loop by themselves.
		anim.animation_finished.connect(func(clip: StringName) -> void:
			if _loops and clip == _clip:
				anim.play(clip))


func busy() -> bool:
	return not steps.is_empty()


## Stands for `seconds`, keeping whatever it was doing.
func wait(seconds: float) -> void:
	steps.append({"do": &"wait", "for": seconds})


## Walks or runs through the points; `clips` are tried in order.
func go(points: Array[Vector3], speed: float, clips: Array, backwards := false) -> void:
	steps.append({"do": &"go", "to": points.duplicate(), "speed": speed, "clips": clips, "back": backwards})


func face(point: Vector3) -> void:
	steps.append({"do": &"face", "at": point, "for": 0.3})


## Plays a clip once over `seconds`, sliding by `slide` meanwhile.
func act(clips: Array, seconds: float, slide := Vector3.ZERO) -> void:
	steps.append({"do": &"act", "clips": clips, "for": seconds, "slide": slide})


## A clip that goes on until something else is asked.
func loop(clips: Array) -> void:
	steps.append({"do": &"loop", "clips": clips})


func then(call: Callable) -> void:
	steps.append({"do": &"then", "call": call})


func drop_everything() -> void:
	steps.clear()
	_elapsed = 0.0
	_closest = INF
	_stalled = 0.0


func advance(delta: float) -> void:
	if anim != null:
		anim.active = true
	var left := delta
	while not steps.is_empty():
		var step := steps[0]
		match step.do:
			&"then":
				steps.pop_front()
				(step.call as Callable).call()
				continue
			&"loop":
				_play(step.clips, true)
				steps.pop_front()
				continue
			&"act":
				if _elapsed == 0.0:
					_fresh = true
					_play(step.clips, false)
				var took := minf(left, float(step["for"]) - _elapsed)
				node.global_position += (step.slide as Vector3) * (took / maxf(float(step["for"]), 0.01))
			&"face":
				_turn(step.at - node.global_position, left)
			&"go":
				left = _walk(step, left)
				if not (step.to as Array).is_empty():
					return
				steps.pop_front()
				_elapsed = 0.0
				continue
		var remaining := float(step["for"]) - _elapsed
		if left < remaining:
			_elapsed += left
			return
		left -= remaining
		steps.pop_front()
		_elapsed = 0.0


## Returns the time left over once the last point is reached.
func _walk(step: Dictionary, delta: float) -> float:
	var points: Array = step.to
	var speed: float = step.speed
	_play(step.clips, true)
	var budget := speed * delta
	while not points.is_empty():
		var to: Vector3 = points[0] - node.global_position
		to.y = 0.0
		var gap := to.length()
		if gap > NEAR:
			_turn(-to if step.back else to, delta)
		if gap < _closest - 0.05:
			_closest = gap
			_stalled = 0.0
		elif gap > budget:
			_stalled += delta
		if gap <= budget or _stalled > STUCK:
			if gap <= budget:
				node.global_position += to
				budget -= gap
			points.pop_front()
			_closest = INF
			_stalled = 0.0
			continue
		if gap > 0.001:
			node.global_position += to / gap * budget
		return 0.0
	return budget / maxf(speed, 0.01)


func _turn(toward: Vector3, delta: float) -> void:
	if Vector2(toward.x, toward.z).length_squared() < 0.0001:
		return
	node.global_rotation.y = lerp_angle(node.global_rotation.y, atan2(toward.x, toward.z), 1.0 - exp(-TURN * delta))


func _play(clips: Array, looping: bool) -> void:
	if anim == null:
		return
	for clip: StringName in clips:
		if anim.has_animation(clip):
			var same := clip == _clip and anim.current_animation == clip and not _fresh
			_clip = clip
			_loops = looping
			if not same:
				anim.speed_scale = 1.0
				if _fresh:
					anim.stop(true)
				anim.play(clip, 0.2)
			_fresh = false
			return
