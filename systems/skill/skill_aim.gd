class_name SkillAim
extends RefCounted
## How a phone aims a commander skill: how far it reaches, what it covers, where it would land, and
## which enemy a tap picks. The landing point goes through the same clamps the skill itself uses,
## so the marker shows the spot the skill really lands on.

enum Shape { AROUND, POINT, LINE }

## Skills thrown at a spot on the ground.
const POINT_SKILLS := [&"firebomb", &"gravity_well", &"sky_blade", &"lightning_strike", &"torrent", &"celestial_rupture", &"ice_lotus", &"chain_bolt", &"star_shower", &"mirror_array"]
## Skills sent along a way from the commander.
const LINE_SKILLS := [&"sword_wave", &"triple_dash", &"arcane_lance"]

var shape := Shape.AROUND
## Metres from the commander a target may be: the throw range, the length of the line, or the
## radius around the commander.
var reach := 0.0
## Radius of the area at the landing spot (POINT), the half width of the line (LINE), the radius
## around the commander (AROUND).
var area := 0.0
## Metres the skill really goes along its way (LINE), for the marker: a blade flies past its range,
## dashes add up.
var length := 0.0
## A LINE whose marker ends where the aim spot is (the way to it, not the fixed length): the lances end at the cursor.
var follows_spot := false


## The aim of the skill in a slot, null when the slot is empty.
static func of(runner: SkillRunner, slot: int) -> SkillAim:
	var data := runner.get_data(slot) if runner != null else null
	if data == null:
		return null
	var level := runner.get_level(slot)
	var high := runner.is_high_tier(data.id)
	var aim := SkillAim.new()
	match data.id:
		&"firebomb":
			aim.shape = Shape.POINT
			aim.reach = GameConfig.skill_firebomb_cast_range
			aim.area = data.get_tier_value(&"radius", level, high)
		&"gravity_well":
			aim.shape = Shape.POINT
			aim.reach = data.get_value(&"cast_range", level)
			aim.area = data.get_tier_value(&"radius", level, high)
		&"lightning_strike", &"torrent", &"celestial_rupture", &"ice_lotus", &"star_shower":
			aim.shape = Shape.POINT
			aim.reach = data.get_value(&"cast_range", level)
			aim.area = data.get_value(&"radius", level)
		&"chain_bolt":
			# The area is where the first strike picks its enemy round the cursor.
			aim.shape = Shape.POINT
			aim.reach = data.get_value(&"range", level)
			aim.area = data.get_value(&"radius", level)
		&"arcane_lance":
			# The lances end at the cursor (at least ArcaneLanceSkill.MIN_RANGE, at most range from the caster); the marker is as
			# wide as a lance and ends at the aim spot.
			aim.shape = Shape.LINE
			aim.reach = data.get_value(&"range", level)
			aim.area = data.get_value(&"width", level)
			aim.follows_spot = true
		&"spirit_shield":
			# The disc is where its burst reaches when it ends.
			aim.shape = Shape.AROUND
			aim.reach = data.get_value(&"burst_radius", level)
			aim.area = aim.reach
		&"phantom_echo":
			# The disc is how far the phantom's waves reach from the commander.
			aim.shape = Shape.AROUND
			aim.reach = PhantomEchoSkill.OFFSET + PhantomEchoSkill.WAVE_DISTANCE
			aim.area = aim.reach
		&"spirit_talisman":
			# The disc is how far from the commander a swing finds the enemy a talisman goes for; the blast itself is small.
			aim.shape = Shape.AROUND
			aim.reach = SpiritTalismanSkill.AIM_REACH
			aim.area = aim.reach
		&"soul_lantern":
			# The disc is how far from the commander a death gives a soul; the blast is as wide as the souls make it.
			aim.shape = Shape.AROUND
			aim.reach = data.get_value(&"range", level)
			aim.area = aim.reach
		&"after_image":
			# The disc is how far an image's burst reaches round the place the dodge began.
			aim.shape = Shape.AROUND
			aim.reach = data.get_value(&"radius", level)
			aim.area = aim.reach
		&"moon_beat":
			# The disc is the wave on the beat, which goes off round the commander where it stands then.
			aim.shape = Shape.AROUND
			aim.reach = data.get_value(&"radius", level)
			aim.area = aim.reach
		&"star_chart":
			# The disc is the circle of a cast with no star round the commander; with stars the area is the shape between them.
			aim.shape = Shape.AROUND
			aim.reach = data.get_value(&"radius", level)
			aim.area = aim.reach
		&"blood_pact":
			# The disc is the burst, which goes off round the commander where it stands then.
			aim.shape = Shape.AROUND
			aim.reach = data.get_value(&"radius", level)
			aim.area = aim.reach
		&"eclipse":
			# The disc is the ring's start, which follows the commander and closes on it.
			aim.shape = Shape.AROUND
			aim.reach = data.get_value(&"radius", level)
			aim.area = aim.reach
		&"spirit_line":
			# The marker is as wide as the line and ends at the far post, which follows the cursor within range.
			aim.shape = Shape.LINE
			aim.reach = data.get_value(&"range", level)
			aim.area = data.get_value(&"width", level) * 0.5
			aim.follows_spot = true
		&"mirror_array":
			# The marker is the circle the five mirrors will stand on, round the cursor.
			aim.shape = Shape.POINT
			aim.reach = data.get_value(&"cast_range", level)
			aim.area = MirrorArraySkill.PENTAGON_RADIUS
		&"nine_tails":
			# The marker is the circle the fireballs look for enemies in.
			aim.shape = Shape.AROUND
			aim.reach = data.get_value(&"range", level)
			aim.area = aim.reach
		&"fox_fire":
			aim.shape = Shape.AROUND
			aim.reach = data.get_value(&"range", level)
			aim.area = aim.reach
		&"sky_blade":
			aim.shape = Shape.POINT
			aim.reach = SkyLeap.MAX_RANGE
			aim.area = data.get_tier_value(&"radius", level, high)
		&"sword_wave":
			aim.shape = Shape.LINE
			aim.reach = data.get_value(&"range", level)
			aim.area = data.get_tier_value(&"width", level, high) * 0.5
			aim.length = SwordWaveSkill.reach(data.get_tier_value(&"range", level, high))
		&"triple_dash":
			aim.shape = Shape.LINE
			aim.reach = data.get_value(&"reach", level)
			aim.area = 1.0
			for i in TripleDashSkill.DASH_COUNT:
				aim.length += TripleDashSkill.dash_length(i)
		_:
			aim.shape = Shape.AROUND
			aim.reach = data.get_tier_value(&"radius", level, high)
			aim.area = aim.reach
	return aim


## Where the skill lands for a wish point on the ground, through the skill's own clamps. LINE and
## AROUND skills give the far end of their line and the commander's own spot.
func landing(skill_id: StringName, caster: Node3D, wish: Vector3, facing: Vector3) -> Vector3:
	var from := caster.global_position
	match skill_id:
		&"firebomb":
			return FirebombSkill.landing_point(caster, wish, facing)
		&"gravity_well", &"lightning_strike", &"torrent", &"celestial_rupture", &"ice_lotus", &"chain_bolt", &"star_shower", &"mirror_array":
			return GravityWellSkill.well_point(from, wish, reach)
		&"arcane_lance":
			return from + flat_dir(from, wish, facing) * ArcaneLanceSkill.reach_distance(from, wish, reach)
		&"spirit_line":
			return SpiritLineSkill.far_post(from, wish, facing, reach)
		&"sky_blade":
			return SkyLeap.clamp_target(from, wish, facing)
	if shape == Shape.LINE:
		return from + flat_dir(from, wish, facing) * reach
	return from


## Settings key and values of how a skill picks its target by itself (a phone tap, or a PC skill key
## let go without moving the mouse).
const TARGET_SETTING := &"auto_target"
const TARGET_NEAREST := &"nearest"
const TARGET_LOWEST_HP := &"lowest_hp"
const TARGET_LOWEST_SHARE := &"lowest_hp_share"
const TARGET_MODES: Array[StringName] = [TARGET_NEAREST, TARGET_LOWEST_HP, TARGET_LOWEST_SHARE]
## Settings key of how far a skill aims for a push of the phone's skill stick: at 1 the rim of the
## stick is the skill's full reach, at 2 half the push already is. Kept between these bounds.
const SENSITIVITY_SETTING := &"aim_sensitivity"
const SENSITIVITY_MIN := 0.5
const SENSITIVITY_MAX := 2.0


## The aim sensitivity the player chose, 1 until they did.
static func sensitivity() -> float:
	return clampf(float(GameState.get_setting(SENSITIVITY_SETTING, 1.0)), SENSITIVITY_MIN, SENSITIVITY_MAX)


## The enemy a skill aims at by itself, among those within reach; null when none is. By the
## auto_target setting: the nearest (in front of the commander first), the one with the least HP,
## or the one with the smallest share of its HP left; a tie goes to the nearer one.
func pick_target(caster: Node3D, facing: Vector3) -> Node3D:
	return pick_among(_in_reach(caster), caster.global_position, facing)


## pick_target held to the enemies within radius of point on the ground (the PC cursor): the nearest
## to point, or the weakest there, by the auto_target setting; null when none stands that close.
func pick_target_near(caster: Node3D, point: Vector3, radius: float) -> Node3D:
	var near := _in_reach(caster).filter(func(enemy: Node3D) -> bool:
		var at := hit_point(enemy, point)
		return Vector2(at.x - point.x, at.z - point.z).length() <= radius)
	return pick_among(near, point, Vector3.ZERO)


## The enemy among enemies that the auto_target setting picks for something at from facing that way
## (pick_target, and the phone's attack button); null when enemies is empty.
static func pick_among(enemies: Array, from: Vector3, facing: Vector3) -> Node3D:
	var mode: StringName = StringName(str(GameState.get_setting(TARGET_SETTING, TARGET_NEAREST)))
	if mode != TARGET_NEAREST:
		return _pick_weakest(enemies, from, mode == TARGET_LOWEST_SHARE)
	var ahead := Vector3(facing.x, 0.0, facing.z)
	var best_front: Node3D = null
	var best_back: Node3D = null
	var front_d := INF
	var back_d := INF
	for enemy: Node3D in enemies:
		var offset := _flat_offset(enemy, from)
		var d := offset.length()
		if ahead.is_zero_approx() or offset.dot(ahead) >= 0.0:
			if d < front_d:
				front_d = d
				best_front = enemy
		elif d < back_d:
			back_d = d
			best_back = enemy
	return best_front if best_front != null else best_back


## From from to a target on the ground plane: to its centre, or for a Hazard pillar to the side a cut lands on.
static func _flat_offset(target: Node3D, from: Vector3) -> Vector3:
	var at := (target as HazardPillar).get_flat_hit_point(from) if target is HazardPillar else target.global_position
	return Vector3(at.x - from.x, 0.0, at.z - from.z)


## Where a swing from from lands on a target the commander can cut: an Enemy or a Hazard pillar, the
## two kinds pick_among returns. Its centre for anything else.
static func hit_point(target: Node3D, from: Vector3) -> Vector3:
	if target is Enemy:
		return (target as Enemy).get_flat_hit_point(from)
	if target is HazardPillar:
		return (target as HazardPillar).get_flat_hit_point(from)
	return target.global_position


## The enemy among enemies with the least HP, or the smallest share of it.
static func _pick_weakest(enemies: Array, from: Vector3, by_share: bool) -> Node3D:
	var best: Node3D = null
	var best_hp := INF
	var best_d := INF
	for enemy: Node3D in enemies:
		var health := enemy.get(&"health") as HealthComponent
		# A Hazard pillar has no HP: one cut breaks it, so it is the weakest there is.
		var hp := 0.0
		if health != null:
			hp = float(health.hp)
			if by_share:
				hp /= maxf(float(health.max_hp), 1.0)
		elif not enemy is HazardPillar:
			continue
		var d := _flat_offset(enemy, from).length()
		if hp < best_hp or (is_equal_approx(hp, best_hp) and d < best_d):
			best = enemy
			best_hp = hp
			best_d = d
	return best


## Enemies that can be hit and stand within reach of the caster, on the ground plane.
func _in_reach(caster: Node3D) -> Array[Node3D]:
	var from := caster.global_position
	var found: Array[Node3D] = []
	for node in caster.get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if enemy.has_method(&"can_be_targeted") and not enemy.call(&"can_be_targeted"):
			continue
		if not Enemy.is_seen(enemy):
			continue
		if Vector2(enemy.global_position.x - from.x, enemy.global_position.z - from.z).length() <= reach:
			found.append(enemy)
	# In the Hazard room the pillars to cut are targets too.
	if caster.has_method(&"is_in_hazard_room") and caster.call(&"is_in_hazard_room"):
		found.append_array(HazardPillar.standing(caster.get_tree(), from, reach))
	return found


static func flat_dir(from: Vector3, to: Vector3, fallback: Vector3) -> Vector3:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if flat.length_squared() > 0.0001:
		return flat.normalized()
	var back := Vector3(fallback.x, 0.0, fallback.z)
	return back.normalized() if back.length_squared() > 0.0001 else Vector3.FORWARD
