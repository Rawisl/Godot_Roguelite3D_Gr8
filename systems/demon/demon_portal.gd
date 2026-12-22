class_name DemonPortal
extends Node3D
## A portal opened by a Portal Warden. Part of the next wave comes out of it (WaveManager asks the nodes
## of this group) instead of walking in from the spawn zone; it closes once that wave is cleared.
## Shows in the dark like everything a wave brings that is no unit.

const GROUP := &"wave_portal"

var lane: Path3D
## The wave that comes out of it.
var wave := 0
## Chance that a group of that wave does.
var share := 0.5


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	EventBus.wave_cleared.connect(_on_wave_cleared)
	scale = Vector3.ONE * 0.05
	create_tween().tween_property(self, ^"scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func serves(wave_num: int) -> bool:
	return wave_num == wave and not is_queued_for_deletion()


func _on_wave_cleared(cleared: int) -> void:
	if cleared < wave:
		return
	EventBus.wave_cleared.disconnect(_on_wave_cleared)
	remove_from_group(GROUP)
	var shut := create_tween()
	shut.tween_property(self, ^"scale", Vector3.ONE * 0.05, 0.4)
	shut.tween_callback(queue_free)
