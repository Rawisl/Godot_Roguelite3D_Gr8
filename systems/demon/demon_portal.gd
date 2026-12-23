class_name DemonPortal
extends Node3D
## A portal opened by a Portal Warden. Part of the next wave comes out of it (WaveManager asks the nodes
## of this group) instead of walking in from the spawn zone; it closes once that wave is cleared.
## Shows in the dark like everything a wave brings that is no unit.

const GROUP := &"wave_portal"
## Game seconds it takes to open, and the pulse to run once round its rim after that.
const OPEN_TIME := 0.5
const PULSE_TIME := 0.8
## Its size as it takes over from the rift of the warden.
const OPEN_FROM := 0.35

var lane: Path3D
## The wave that comes out of it.
var wave := 0
## Chance that a group of that wave does.
var share := 0.5
var _age := 0.0
var _shutting := false

@onready var _face := %Face as MeshInstance3D


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	EventBus.wave_cleared.connect(_on_wave_cleared)
	_show()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	_show()


## It swells past its size and settles, then a pulse runs round the rim and the light calms down.
func _show() -> void:
	ShaderParams.set_param(_face, &"clock", _age)
	ShaderParams.set_param(_face, &"pulse", clampf((_age - OPEN_TIME) / PULSE_TIME, 0.0, 1.0))
	if _shutting:
		return
	var size: float = Tween.interpolate_value(OPEN_FROM, 1.0 - OPEN_FROM, minf(_age, OPEN_TIME), OPEN_TIME, Tween.TRANS_BACK, Tween.EASE_OUT)
	scale = Vector3.ONE * size


func serves(wave_num: int) -> bool:
	return wave_num == wave and not is_queued_for_deletion()


func _on_wave_cleared(cleared: int) -> void:
	if cleared < wave:
		return
	EventBus.wave_cleared.disconnect(_on_wave_cleared)
	remove_from_group(GROUP)
	_shutting = true
	var shut := create_tween()
	shut.tween_property(self, ^"scale", Vector3.ONE * 0.05, 0.4)
	shut.tween_callback(queue_free)
