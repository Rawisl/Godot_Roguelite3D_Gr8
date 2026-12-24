class_name DemonAltar
extends Node3D
## A fixed altar of the dark point: a low slab with a rune, walked over like the floor. Offerlings
## come to the nearest one, whatever lane they walked in by, to die for a Dark Seal.

const GROUP := &"demon_altar"

## Metres from its middle an offerling kneels at.
@export var reach: float = 1.3


func _enter_tree() -> void:
	add_to_group(GROUP)
