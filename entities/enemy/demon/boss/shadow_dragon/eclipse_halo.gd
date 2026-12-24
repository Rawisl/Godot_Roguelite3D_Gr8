class_name EclipseHalo
extends ShadowStain
## The edge of the light the eclipse has left the commander: a pale rim that trembles as if something pressed on it. When the
## eclipse is over it flies apart into the pieces it was made of.

const BREAK_TIME := 0.7
## How much wider the pieces are by the time they are gone.
const FLIES := 1.9
## How much its edge swells and shrinks.
const TREMBLE := 0.02

## Whose eclipse it is.
var dragon: ShadowDragon

var _reach := 4.0
var _broken := -1.0


## Lies round someone until the eclipse of a dragon ends.
func ring(who: Node3D, of: ShadowDragon, radius: float) -> void:
	follows = who
	dragon = of
	_reach = radius
	# The ring that closed there is what it takes over from.
	_age = SPREAD_TIME
	spread(radius, INF)


func _tick(delta: float) -> void:
	if _broken < 0.0:
		_radius = _reach * (1.0 + TREMBLE * (sin(_age * 7.0) + 0.6 * sin(_age * 11.3)))
		if not is_instance_valid(dragon) or dragon.is_dead or dragon.eclipse_left <= 0.0:
			_broken = 0.0
		return
	_broken += delta
	var share := _broken / BREAK_TIME
	if share >= 1.0:
		queue_free()
		return
	_radius = _reach * lerpf(1.0, FLIES, 1.0 - (1.0 - share) * (1.0 - share))
	ShaderParams.set_param(self, &"built", 1.0 - share)
	ShaderParams.set_param(self, &"fade", 1.0 - share * share)
