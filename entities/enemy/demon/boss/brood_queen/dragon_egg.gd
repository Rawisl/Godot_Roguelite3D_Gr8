class_name DragonEgg
extends DemonProp
## A dragon's egg: broken in time it is gone, else a whelp comes out of it when its life is up and fights for the
## wave.

signal hatched(whelp: Enemy)

@export var whelp: PackedScene

## The boss that laid it; set before it is placed.
var layer: DemonBoss


func _ready() -> void:
	super()
	expired.connect(_hatch)


func _hatch() -> void:
	if not is_instance_valid(layer) or layer.is_dead:
		return
	hatched.emit(layer.raise(whelp, global_position))
