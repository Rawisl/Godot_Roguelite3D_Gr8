class_name ManaLeechModel
extends DemonModel
## The Mana Leech: its sac swells with every drink it takes and slowly runs empty again.

const FULL := &"blend_shapes/Full"

## Seconds the sac takes to fill, and to empty.
@export var fill_time: float = 0.2
@export var empty_time: float = 5.0

var _full := 0.0
var _filling := false


func set_full(on: bool) -> void:
	_filling = on


func _process(delta: float) -> void:
	super(delta)
	if _unit != null and (_unit.is_dead or _unit.frozen_timer > 0.0):
		return
	_full = move_toward(_full, 1.0 if _filling else 0.0, delta / maxf(fill_time if _filling else empty_time, 0.01))
	if _full >= 1.0:
		_filling = false
	_body.set(FULL, _full)
