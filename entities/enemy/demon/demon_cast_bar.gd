class_name DemonCastBar
extends MeshInstance3D
## The channel bar over a demon's head. It shows in the dark too: whoever sees it fill can still stop it.


func _init() -> void:
	add_to_group(DarkVeil.SHOWN_GROUP)
	add_to_group(HitReactionManager.NO_FLASH_GROUP)


## share runs from 0 to 1 over the channel.
func show_progress(share: float) -> void:
	ShaderParams.set_param(self, &"progress", clampf(share, 0.0, 1.0))
