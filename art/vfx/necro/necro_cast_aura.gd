class_name NecroCastAura
extends Node3D
## What shows that the boss is casting: a rune circle turning under its feet and motes drawn up into
## it, from the start of a move until it is over. A child of the boss; no gameplay.

const FADE_IN := 0.18
const FADE_OUT := 0.25
const RADIUS := 1.9

var _circle: MeshInstance3D
var _motes: CPUParticles3D
var _on := false
var _shown := 0.0
var _build := 1.0
var _t := 0.0


func _init() -> void:
	name = "CastAura"
	_circle = NecroFx.ground(NecroFx.SIGIL, RADIUS)
	_circle.position.y = 0.06
	add_child(_circle)
	_motes = NecroFx.particles(NecroFx.shard(), NecroFx.solid(&"crystal"), 14, 0.9, 0.22)
	NecroFx.from_ring(_motes, RADIUS * 0.85, 1.6, 2.6)
	_motes.emitting = false
	add_child(_motes)
	visible = false
	set_process(false)


## Shows it; the circle draws itself over build seconds (the move's windup).
func begin(build: float) -> void:
	_on = true
	_build = maxf(0.1, build)
	_t = 0.0
	visible = true
	_motes.emitting = true
	_apply()
	set_process(true)


func end() -> void:
	_on = false
	if _motes != null:
		_motes.emitting = false


func is_on() -> bool:
	return _on


func _process(delta: float) -> void:
	_t += delta
	_shown = move_toward(_shown, 1.0 if _on else 0.0, delta / (FADE_IN if _on else FADE_OUT))
	_apply()
	if not _on and _shown <= 0.0:
		visible = false
		set_process(false)


func _apply() -> void:
	NecroFx.set_param(_circle, &"fade", _shown)
	NecroFx.set_param(_circle, &"progress", clampf(_t / _build, 0.05, 1.0))
