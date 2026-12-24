extends Node3D
## Lifts the model it hangs on out of the ground, then is gone: hands and head first, a moment to draw breath, then the
## rest of it. Only the model moves, never the body of the unit.

## How far it is up at the breath, and the shares of its time the breath begins and ends at.
const BREATH := 0.55
const BREATH_FROM := 0.35
const BREATH_TO := 0.52

var _model: Node3D
var _height := 0.0
var _depth := 0.0
var _seconds := 1.0
var _age := 0.0


static func lift(model: Node3D, depth: float, seconds: float) -> void:
	var riser := new()
	riser.name = "Riser"
	riser._model = model
	riser._height = model.position.y
	riser._depth = depth
	riser._seconds = maxf(seconds, 0.05)
	model.position.y -= depth
	model.add_child(riser)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	var share := minf(_age / _seconds, 1.0)
	var up := BREATH * ease(clampf(share / BREATH_FROM, 0.0, 1.0), 0.4)
	up += (1.0 - BREATH) * smoothstep(BREATH_TO, 1.0, share)
	_model.position.y = _height - _depth * (1.0 - up)
	if share >= 1.0:
		queue_free()
