class_name NecromancerRules
extends RefCounted

## Pure rules of the Necromancer fight (no scene), so they are testable on their own: the rings of
## the last-stand blast, the front shield's cover, when the big laser may fire, what a summon brings
## and the timing of the two-phantom Centipede combo.

const CLIP_LA1: StringName = &"light_attack_1"
const CLIP_LA2: StringName = &"light_attack_2"
const CLIP_LA3: StringName = &"light_attack_3"


## Damage share at dist from the blast centre: radius split into shares.size() even rings, the
## share of the ring dist falls in; 0 beyond radius.
static func blast_share(dist: float, radius: float, shares: PackedFloat32Array) -> float:
	if shares.is_empty() or radius <= 0.0 or dist > radius:
		return 0.0
	var ring := clampi(int(floor(dist / (radius / shares.size()))), 0, shares.size() - 1)
	return shares[ring]


static func big_laser_ready(time_alive: float, no_hit_time: float, cooldown_left: float, d: NecromancerBossData) -> bool:
	return time_alive >= d.big_laser_unlock_time and no_hit_time >= d.big_laser_no_hit_time and cooldown_left <= 0.0


## How many units one summon brings with alive summons already on the map.
static func summon_count(alive: int, d: NecromancerBossData) -> int:
	return clampi(d.summon_alive_cap - alive, 0, d.summon_max_per_cast)


## count unit ids for a summon in stage phase: a tier by the stage's odds, then one type of it at
## random. roll returns a number in [0, 1).
static func pick_summons(phase: int, count: int, d: NecromancerBossData, roll: Callable) -> Array[StringName]:
	var weights := d.phase1_tier_weights if phase <= 1 else d.phase2_tier_weights
	var tiers: Array = [d.summon_tier_c, d.summon_tier_b, d.summon_tier_a]
	var odds := [weights.x, weights.y, weights.z]
	var total := weights.x + weights.y + weights.z
	var out: Array[StringName] = []
	if total <= 0.0:
		return out
	for i in count:
		var pick := float(roll.call()) * total
		var tier := 0
		while tier < 2 and (pick >= odds[tier] or (tiers[tier] as Array).is_empty()):
			pick -= odds[tier]
			tier += 1
		var pool: Array = tiers[tier]
		if pool.is_empty():
			continue
		out.append(pool[mini(int(float(roll.call()) * pool.size()), pool.size() - 1)])
	return out


## A star keeps homing unless it is inside the star_straight_distance sphere around the commander and
## its heading is within star_straight_angle_deg of the commander.
static func star_homes(dist_to_target: float, angle_to_target_deg: float, d: NecromancerBossData) -> bool:
	return dist_to_target > d.star_straight_distance or angle_to_target_deg > d.star_straight_angle_deg


## The five hits of the phantom combo: {ghost, clip, appear, damage, window}. Phantoms appear
## in a 2-2-1 beat after the windup: hits 1 and 2 combo_pair_inner_delay apart, combo_pair_delay later
## hits 3 and 4 the same way, the fifth combo_heavy_delay after the fourth. Hits 1 to 4
## alternate LA1 and LA2, the fifth is LA3 and hits harder. Each phantom strikes combo_hit_lead after
## it appears and stands at its own spot around the commander (ghost is its index).
static func combo_schedule(d: NecromancerBossData) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	for i in 5:
		var heavy := i == 4
		var clip: StringName = CLIP_LA3 if heavy else (CLIP_LA1 if i % 2 == 0 else CLIP_LA2)
		var inner := d.combo_pair_inner_delay
		var offsets := [0.0, inner, inner + d.combo_pair_delay, inner * 2.0 + d.combo_pair_delay,
				inner * 2.0 + d.combo_pair_delay + d.combo_heavy_delay]
		var appear := d.combo_windup + float(offsets[i])
		var window: Vector2 = d.combo_hit_window_la3 if heavy else (d.combo_hit_window_la1 if clip == CLIP_LA1 else d.combo_hit_window_la2)
		steps.append({
			"ghost": i,
			"clip": clip,
			"appear": appear,
			"damage": d.combo_heavy_damage if heavy else d.combo_light_damage,
			"window": window,
			"speed_mult": _combo_speed_mult(i, d),
			# The second hit of each pair and the heavy one swing square across a running commander's way.
			"block_run": i == 1 or i == 3 or i == 4,
		})
	return steps


## Share of the normal clip speed a combo hit plays at: the first pair slower, the heavy hit slower
## still so its strike lands combo_heavy_extra_lead later.
static func _combo_speed_mult(i: int, d: NecromancerBossData) -> float:
	if i < 2:
		return d.combo_first_pair_speed
	if i == 4:
		return d.combo_hit_lead / maxf(0.01, d.combo_hit_lead + d.combo_heavy_extra_lead)
	return 1.0


## Clip speed that puts the middle of a hit window lead seconds after the clip starts.
static func clip_speed_for(window: Vector2, lead: float) -> float:
	return maxf(0.05, (window.x + window.y) * 0.5 / maxf(0.01, lead))


## Flat spots for count columns inside radius around centre, one every interval seconds, each in the air
## for fall_time: a spot is redrawn (up to tries times) while it is closer than spacing to a column still
## in the air. roll returns a number in [0, 1).
static func column_spots(centre: Vector3, radius: float, count: int, interval: float, fall_time: float,
		spacing: float, roll: Callable, tries: int = 12) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for i in count:
		var spot := centre
		for t in tries:
			var ang := float(roll.call()) * TAU
			var r := radius * sqrt(float(roll.call()))
			spot = centre + Vector3(cos(ang), 0.0, sin(ang)) * r
			var clear := true
			for j in spots.size():
				# Column j is still in the air when column i starts.
				if float(i - j) * interval < fall_time and Vector2(spots[j].x - spot.x, spots[j].z - spot.z).length() < spacing:
					clear = false
					break
			if clear:
				break
		spots.append(spot)
	return spots
