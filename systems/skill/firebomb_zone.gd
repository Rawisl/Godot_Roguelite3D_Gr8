class_name FirebombZone
extends Node3D
## Burning ground left by Firebomb. Once per game second it damages every enemy whose hurt box touches the radius
## with a damage-over-time hit from the caster, so the kill counts for the commander's XP.
## Frees itself after the last tick. The flames are drawn by the VFX, not by this node.

const SkillHitOrder = preload("res://systems/skill/skill_hit_order.gd")
const TICK_SECONDS := 1.0

var caster: Node3D
var damage_per_tick: float = 0.0
var damage_mult: float = 1.0
var damage_type: Enums.DamageType = Enums.DamageType.BLAST
var radius: float = 0.0
var hit_height: float = SkillData.DEFAULT_HIT_HEIGHT
var tick_count: int = 0
var ticks_done: int = 0

var _clock: float = 0.0
var _shape: CylinderShape3D
var _query: HitboxQuery


## Call before adding the zone to the tree. duration is in game seconds, one tick per second.
func setup(p_caster: Node3D, data: SkillData, level: int, p_mult: float, high_tier := false) -> void:
	caster = p_caster
	damage_per_tick = data.get_tier_value(&"dps", level, high_tier)
	radius = data.get_tier_value(&"radius", level, high_tier)
	hit_height = data.hit_height
	tick_count = maxi(1, roundi(data.get_tier_value(&"duration", level, high_tier) / TICK_SECONDS))
	damage_mult = p_mult
	damage_type = data.damage_type


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	_clock += delta
	while _clock >= TICK_SECONDS and ticks_done < tick_count:
		_clock -= TICK_SECONDS
		ticks_done += 1
		_burn()
	if ticks_done >= tick_count and not is_queued_for_deletion():
		queue_free()


func _burn() -> void:
	var source: Node3D = caster if caster != null and is_instance_valid(caster) else null
	var world := get_world_3d()
	if world == null:
		return
	if _query == null:
		_shape = SkillGeometry.make_cylinder(radius, hit_height)
		_query = SkillGeometry.make_query(_shape, &"firebomb")
	# Radius and height are plain fields, so rewrite the cached shape before every tick.
	SkillGeometry.set_cylinder(_shape, radius, hit_height)
	var found := _query.hit(world.direct_space_state, SkillGeometry.standing_transform(global_position, hit_height))
	for enemy in SkillGeometry.damageable(SkillHitOrder.order(found, source, SkillHitOrder.caster_aim(source))):
		var offset := enemy.global_position - global_position
		offset.y = 0.0
		var direction := offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD
		enemy.call(&"take_damage", DamageInfo.skill_hit(damage_per_tick, damage_mult, damage_type, source, direction, true))
