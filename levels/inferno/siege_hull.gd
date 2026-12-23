extends "res://levels/inferno/siege_machine.gd"
## What shots hit while a stone thrower is the demons'. It draws nothing: the engine standing there
## is the thrower's own (siege_catapult.gd), which breaks when this dies.


func _on_died() -> void:
	if is_dead:
		return
	super()
	break_apart(null)
