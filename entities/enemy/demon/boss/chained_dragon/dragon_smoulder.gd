extends Node3D
## What rises off ground the Chained Dragon's breath has scorched: embers while it burns, dust once it goes cold. It hangs
## on the pool and goes with it. Runs on arena time.

## Game seconds before the end the dust comes up, and seconds from one ember to the next.
const COLD := 1.0
const EVERY := 0.16

var _area: DemonArea
var _look: DemonFxLook
var _left := 0.0
var _next := 0.0
var _cold := false


func burn(area: DemonArea, seconds: float, look: DemonFxLook) -> void:
	_area = area
	_look = look
	_left = seconds


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_left -= delta
	_next -= delta
	var level := get_parent().get_parent()
	if _left <= COLD:
		if not _cold:
			_cold = true
			for i in 3:
				IronDust.puff(level, IronDust.Kind.RISING, _area.point_at((i + 0.5) / 3.0, 0.0), _area.width * 0.6, 6, _look, 1.2)
		return
	if _next <= 0.0:
		_next = EVERY
		AbyssSparks.throw(level, AbyssSparks.Kind.MOTE, _area.point_at(randf(), randf_range(-1.0, 1.0)) + Vector3.UP * 0.1, Vector3.UP, 2, _look, 1.6, 30.0, 0.3)
