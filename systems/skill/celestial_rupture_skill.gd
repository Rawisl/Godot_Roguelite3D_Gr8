class_name CelestialRuptureSkill
extends TimedSkill
## Celestial Rupture: the caster marks a point of the ground within cast_range of it (the cursor, kept in
## reach). A magic circle of the skill's radius shows there; FIRST_HIT seconds after the cast a column of energy falls
## on its centre and bursts three times, GAP_1 and then GAP_2 seconds apart. Each burst is a hit box of its own: every enemy
## inside the circle takes the share of the skill's damage in HIT_SHARES, the last burst (the strike, DELAY after the
## cast) the biggest, so the three together are damage. The cast cannot be cut once it has begun: the bursts always land.
## The cracks it leaves are the VFX's only. A single tier skill.

## Game seconds from the cast to the first burst, from it to the second, and from the second to the third.
const FIRST_HIT := 0.4
const GAP_1 := 0.4
const GAP_2 := 0.6
## Game seconds from the cast to each burst; the last is the strike.
const HIT_TIMES: Array[float] = [FIRST_HIT, FIRST_HIT + GAP_1, FIRST_HIT + GAP_1 + GAP_2]
## Share of the damage each burst deals (they add up to 1): heavier each time.
const HIT_SHARES: Array[float] = [0.2, 0.3, 0.5]
## Game seconds from the cast to the strike.
const DELAY := FIRST_HIT + GAP_1 + GAP_2
## Game seconds the caster stays rooted after the first burst (the hand coming down, back to the stance).
const RECOVERY := 0.5

var _hits_done := 0


## Where the strike falls for a caster at caster_at aiming at cursor, kept within range_m of it.
static func strike_point(caster_at: Vector3, cursor: Vector3, range_m: float) -> Vector3:
	return GravityWellSkill.well_point(caster_at, cursor, range_m)


func _advance(_from: float, to: float) -> bool:
	while _hits_done < HIT_TIMES.size() and to >= HIT_TIMES[_hits_done]:
		var last := _hits_done == HIT_TIMES.size() - 1
		EventBus.skill_moment.emit(data.id, &"strike" if last else &"pulse", global_position)
		for enemy in targets_in_circle(global_position, value(&"radius")):
			hit(enemy, value(&"damage") * HIT_SHARES[_hits_done], TimedSkill.flat_dir(global_position, enemy), true)
		_hits_done += 1
	return _hits_done < HIT_TIMES.size()
