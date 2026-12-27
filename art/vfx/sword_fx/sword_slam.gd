@abstract
class_name SwordSlam
extends SwordFxPart
## What the last blow of an element's sword sets off where the blade meets the ground. It stays where it started
## and plays to its end by itself, whatever the commander does next.

## Seconds that what the next one leaves on the ground stays there, where the weapon's data sets it.
var stays := 0.0

@abstract func launch(from: Vector3, way: Vector3, distance: float, rate: float) -> void


@abstract func is_playing() -> bool


## Where its brightest part is, in the world: the light goes there.
@abstract func front() -> Vector3


## Where the commander stands who brings the blade down at from along flat.
static func standing(from: Vector3, flat: Vector3) -> Vector3:
	var lands: Vector3 = SwordFx.DATA.get_meta(&"floor_point")
	return from - flat * lands.z * 0.6
