class_name HurtPart
extends Resource

## One box of a boss's hurt area, in the boss's own space at the rest pose (the centipede gives
## it at model_scale 1). A part with a bone name follows that bone during animations.
@export var size: Vector3 = Vector3.ONE
@export var center: Vector3 = Vector3.ZERO
@export var bone: StringName = &""
