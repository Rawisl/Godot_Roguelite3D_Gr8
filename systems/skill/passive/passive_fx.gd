class_name PassiveFx
extends RefCounted
## Small shared pieces of the passive cards: finding enemies round a point. Their looks are in PassiveCardFx.

## Height of the hit volume of a passive card's area: the same as the active skills'.
const HIT_HEIGHT := SkillData.DEFAULT_HIT_HEIGHT


## Live, damageable enemies whose hurt box touches the cylinder of radius round centre.
static func enemies_round(caster: Node3D, centre: Vector3, radius: float) -> Array[Node3D]:
	return SkillGeometry.enemies_in_circle(caster, centre, radius, HIT_HEIGHT, &"passive")
