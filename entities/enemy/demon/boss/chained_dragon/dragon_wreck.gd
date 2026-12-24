extends Node3D
## The anchor of the Chained Dragon once the chain has torn off it: it shudders, is wrenched half out of the ground the way
## the chain pulled, lies there and sinks. Only a picture. Runs on arena time.

const FALL := 0.42
const LIE := 2.6
const SINK := 0.7
const FALLEN_DEG := 76.0

var _model: Node3D
var _age := 0.0


## Takes the anchor's model over where it stands. Its z is the way the chain pulled.
static func topple(parent: Node, model: Node3D) -> void:
	var wreck := new()
	wreck._model = model
	parent.add_child(wreck)
	wreck.global_transform = model.global_transform.orthonormalized()
	model.reparent(wreck)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= FALL + LIE + SINK:
		queue_free()
		return
	var share := minf(_age / FALL, 1.0)
	# It sticks for an instant, then goes over all at once and rocks.
	var over := share * share * share if _age < FALL else 1.0 + 0.07 * sin((_age - FALL) * 16.0) * exp(-(_age - FALL) * 5.0)
	var sunk := clampf((_age - FALL - LIE) / SINK, 0.0, 1.0)
	_model.rotation = Vector3(deg_to_rad(FALLEN_DEG) * over, 0.0, sin(_age * 70.0) * 0.05 * (1.0 - share))
	_model.position = Vector3(0.0, 0.35 * over - sunk * 1.2, 0.0)
