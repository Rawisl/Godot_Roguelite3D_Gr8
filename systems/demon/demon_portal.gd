class_name DemonPortal
extends Node3D
## A portal opened by a Portal Warden. Part of the next wave comes out of it (WaveManager asks the nodes
## of this group) instead of walking in from the spawn zone; it closes once that wave is cleared.
## Shows in the dark like everything a wave brings that is no unit.

const GROUP := &"wave_portal"
## Game seconds a portal nobody channelled takes to open, the pulse to run once round its rim after that, and the
## portal to close.
const OPEN_TIME := 0.5
const PULSE_TIME := 0.8
const SHUT_TIME := 0.4

## Its colours.
@export var look: DemonFxLook

var lane: Path3D
## The wave that comes out of it.
var wave := 0
## Chance that a group of that wave does.
var share := 0.5
var _age := 0.0
## What its light turns by.
var _clock := 0.0
## Game seconds until it is gone, below 0 while it stands.
var _shut_left := -1.0

@onready var _face := %Face as MeshInstance3D


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	EventBus.wave_cleared.connect(_on_wave_cleared)
	if look != null:
		look.paint(_face)
	_show()


## The gate a warden's channel tore: the same size, in the same place, turned the same way.
func face_of(at: Vector3) -> Transform3D:
	var face := get_node(^"Face") as Node3D
	return Transform3D(face.basis, at + face.position)


func face_size() -> Vector2:
	return ((get_node(^"Face") as MeshInstance3D).mesh as QuadMesh).size


## Takes the place of that gate, wide open already and its light where it was.
func take_over(clock: float) -> void:
	_age = OPEN_TIME
	_clock = clock
	_show()


## What its light turns by.
func light_clock() -> float:
	return _clock


## It closes back into a crack.
func close() -> void:
	EventBus.wave_cleared.disconnect(_on_wave_cleared)
	remove_from_group(GROUP)
	_shut_left = SHUT_TIME


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_clock += delta
	if _shut_left >= 0.0:
		_shut_left -= delta
		if _shut_left <= 0.0:
			queue_free()
			return
	_show()


## It tears open, then a pulse runs round the rim. It closes back into a crack.
func _show() -> void:
	var open := minf(_age / OPEN_TIME, 1.0)
	if _shut_left >= 0.0:
		open = _shut_left / SHUT_TIME
	ShaderParams.set_param(_face, &"share", open)
	ShaderParams.set_param(_face, &"fade", minf(open * 5.0, 1.0))
	ShaderParams.set_param(_face, &"clock", _clock)
	ShaderParams.set_param(_face, &"pulse", clampf((_age - OPEN_TIME) / PULSE_TIME, 0.0, 1.0))


func serves(wave_num: int) -> bool:
	return wave_num == wave and not is_queued_for_deletion()


func _on_wave_cleared(cleared: int) -> void:
	if cleared >= wave:
		close()
