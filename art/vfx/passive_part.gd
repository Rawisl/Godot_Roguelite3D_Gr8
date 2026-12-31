class_name PassivePart
extends Node3D
## One kind of thing a passive card keeps in the world: the shards, the souls, the blades and so on, each a class of its own.
## PassiveProps makes them and calls tick() once a frame with game time. All the pieces of a part are one draw call.

var props: PassiveProps
var _batch: PassiveBatch


## Takes everything it shows away at once.
func clear() -> void:
	if _batch != null:
		_batch.queue_free()
		_batch = null


func tick(_delta: float) -> void:
	pass


## The batch to draw this frame's pieces into.
func _begin(shape: Mesh, material: ShaderMaterial) -> PassiveBatch:
	if _batch == null:
		_batch = PassiveBatch.make(self, shape, material)
	_batch.start(props.clock)
	return _batch


## How much of the way to go this frame at rate a second, whatever the frame's length.
static func soft(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


## 0 to 1, a little past it, and back.
static func springy(share: float) -> float:
	var left := clampf(share, 0.0, 1.0) - 1.0
	return 1.0 + 2.7 * left * left * left + 1.7 * left * left


## Upright along axis, turned round it by turn and size big.
static func along(axis: Vector3, turn: float, size: float) -> Basis:
	return (PassiveCardFx._basis_along(axis.normalized()) * Basis(Vector3.UP, turn)).scaled_local(Vector3.ONE * size)
