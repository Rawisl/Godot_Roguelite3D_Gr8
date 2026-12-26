class_name ParticleSleeper
extends Node
## Stops the steady particle effects nobody sees, such as the fires of a damaged fortress while the fight is out on
## the lane. The engine does that by itself for GPU particles, but it moves CPU particles wherever they are.
## They go on where they stopped once they are back in view. A one-off burst always plays out, or it would come late.

## Frames between two looks.
@export var look_every := 6
## Metres around an emitter that count as part of it, on top of how far its particles fly.
@export var margin := 2.0

var _emitters: Array[CPUParticles3D] = []
## Those stopped here.
var _asleep: Dictionary[CPUParticles3D, bool] = {}


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().root.find_children("*", "CPUParticles3D", true, false):
		_on_node_added(node)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)
	for emitter in _emitters:
		_wake(emitter)
	_emitters.clear()


func _on_node_added(node: Node) -> void:
	var emitter := node as CPUParticles3D
	if emitter == null or emitter.get_viewport() != get_viewport() or _emitters.has(emitter):
		return
	_emitters.append(emitter)
	emitter.tree_exiting.connect(_forget.bind(emitter), CONNECT_ONE_SHOT)


func _forget(emitter: CPUParticles3D) -> void:
	_wake(emitter)
	_emitters.erase(emitter)


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % look_every != 0:
		return
	var view := CameraView.of(get_viewport())
	for emitter in _emitters:
		if emitter.emitting and not emitter.one_shot and not view.sees(emitter.global_position, margin + reach_of(emitter)):
			_put_to_sleep(emitter)
		else:
			_wake(emitter)


func is_asleep(emitter: CPUParticles3D) -> bool:
	return _asleep.has(emitter)


## How far from its emitter a particle gets at most.
static func reach_of(emitter: CPUParticles3D) -> float:
	var life := emitter.lifetime
	return emitter.initial_velocity_max * life + 0.5 * emitter.gravity.length() * life * life \
			+ maxf(emitter.emission_sphere_radius, emitter.emission_box_extents.length())


func _put_to_sleep(emitter: CPUParticles3D) -> void:
	# One that something else has stopped or runs in a mode of its own is left alone.
	if _asleep.has(emitter) or emitter.process_mode != PROCESS_MODE_INHERIT:
		return
	_asleep[emitter] = true
	emitter.process_mode = PROCESS_MODE_DISABLED


func _wake(emitter: CPUParticles3D) -> void:
	if not _asleep.erase(emitter):
		return
	if is_instance_valid(emitter) and emitter.process_mode == PROCESS_MODE_DISABLED:
		emitter.process_mode = PROCESS_MODE_INHERIT
