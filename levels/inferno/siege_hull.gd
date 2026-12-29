extends "res://levels/inferno/siege_machine.gd"
## What shots hit while a stone thrower is the demons'. It draws nothing: the engine standing there
## is the thrower's own (siege_catapult.gd), which breaks when this dies. It is a hit box and nothing
## else: it never walks, falls, slides or collides its way off the engine.

## Where the engine stands.
var _home := Vector3.ZERO


func _ready() -> void:
	if data == null:
		data = preload("res://levels/inferno/siege_catapult_data.tres")
	super()
	_home = global_position


## Only what a target needs: no body movement, or the engine's own solid frame, standing where this
## does, squeezes it out on top, and a sword's nudge carries it off.
func _physics_process(delta: float) -> void:
	if is_dead:
		return
	delta *= TimeManager.arena_scale_for(self)
	_tick_invuln(delta)
	_update_timers(delta)
	# Whatever else moved it is undone.
	global_position = _home


## The end of a co-op client's copy.
func fall_here() -> void:
	break_apart(null)


func _on_died() -> void:
	if is_dead:
		return
	super()
	break_apart(null)
