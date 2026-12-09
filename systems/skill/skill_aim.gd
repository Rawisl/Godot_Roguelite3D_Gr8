class_name SkillAim
extends RefCounted
## How a phone aims a commander skill: how far it reaches, what it covers, where it would land, and
## which enemy a tap picks. The landing point goes through the same clamps the skill itself uses,
## so the marker shows the spot the skill really lands on.

enum Shape { AROUND, POINT, LINE }

## Skills thrown at a spot on the ground.
const POINT_SKILLS := [&"firebomb", &"gravity_well", &"sky_blade"]
## Skills sent along a way from the commander.
const LINE_SKILLS := [&"sword_wave", &"triple_dash"]

var shape := Shape.AROUND
## Metres from the commander a target may be: the throw range, the length of the line, or the
## radius around the commander.
var reach := 0.0
## Radius of the area at the landing spot (POINT), the half width of the line (LINE), the radius
## around the commander (AROUND).
var area := 0.0


## The aim of the skill in a slot, null when the slot is empty.
static func of(runner: SkillRunner, slot: int) -> SkillAim:
	var data := runner.get_data(slot) if runner != null else null
	if data == null:
		return null
	var level := runner.get_level(slot)
	var high := runner.is_high_tier(data.id)
	var aim := SkillAim.new()
	var radius := data.get_value(&"radius", level)
	match data.id:
		&"firebomb":
			aim.shape = Shape.POINT
			aim.reach = GameConfig.skill_firebomb_cast_range
			aim.area = radius * (FirebombSkill.HIGH_RADIUS_SCALE if high else 1.0)
		&"gravity_well":
			aim.shape = Shape.POINT
			aim.reach = data.get_value(&"cast_range", level)
			aim.area = radius
		&"sky_blade":
			aim.shape = Shape.POINT
			aim.reach = SkyLeap.MAX_RANGE
			aim.area = radius
		&"sword_wave":
			aim.shape = Shape.LINE
			aim.reach = data.get_value(&"range", level)
			aim.area = data.get_value(&"width", level) * 0.5
		&"triple_dash":
			aim.shape = Shape.LINE
			aim.reach = data.get_value(&"reach", level)
			aim.area = 1.0
		_:
			aim.shape = Shape.AROUND
			aim.reach = radius
			aim.area = radius
	return aim


## Where the skill lands for a wish point on the ground, through the skill's own clamps. LINE and
## AROUND skills give the far end of their line and the commander's own spot.
func landing(skill_id: StringName, caster: Node3D, wish: Vector3, facing: Vector3) -> Vector3:
	var from := caster.global_position
	match skill_id:
		&"firebomb":
			return FirebombSkill.landing_point(caster, wish, facing)
		&"gravity_well":
			return GravityWellSkill.well_point(from, wish, reach)
		&"sky_blade":
			return SkyLeap.clamp_target(from, wish, facing)
	if shape == Shape.LINE:
		return from + flat_dir(from, wish, facing) * reach
	return from


## The enemy a tap aims at: the nearest one within reach in front of the commander, else the
## nearest one within reach behind it; null when none is in reach.
func pick_target(caster: Node3D, facing: Vector3) -> Node3D:
	var from := caster.global_position
	var ahead := Vector3(facing.x, 0.0, facing.z)
	var best_front: Node3D = null
	var best_back: Node3D = null
	var front_d := INF
	var back_d := INF
	for node in caster.get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if enemy.has_method(&"can_be_targeted") and not enemy.call(&"can_be_targeted"):
			continue
		var offset := Vector3(enemy.global_position.x - from.x, 0.0, enemy.global_position.z - from.z)
		var d := offset.length()
		if d > reach:
			continue
		if ahead.is_zero_approx() or offset.dot(ahead) >= 0.0:
			if d < front_d:
				front_d = d
				best_front = enemy
		elif d < back_d:
			back_d = d
			best_back = enemy
	return best_front if best_front != null else best_back


static func flat_dir(from: Vector3, to: Vector3, fallback: Vector3) -> Vector3:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if flat.length_squared() > 0.0001:
		return flat.normalized()
	var back := Vector3(fallback.x, 0.0, fallback.z)
	return back.normalized() if back.length_squared() > 0.0001 else Vector3.FORWARD
