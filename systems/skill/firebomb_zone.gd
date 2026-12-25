class_name FirebombZone
extends Node3D
## Burning ground left by Firebomb. Once per game second it damages every enemy whose hurt box touches the radius
## with a damage-over-time hit from the caster, so the kill counts for the commander's XP. On the high
## tier each of those ticks also sets the enemy on fire (Enemy.apply_burn): burn_damage spread over
## burn_duration seconds, on top of the zone's own damage, so it keeps burning after it walks out.
## Frees itself after the last tick, or at once when the commander dies. The flames are drawn by the VFX, not by this node.

const SkillHitOrder = preload("res://systems/skill/skill_hit_order.gd")
const TICK_SECONDS := 1.0

var caster: Node3D
var damage_per_tick: float = 0.0
var damage_mult: float = 1.0
var damage_type: Enums.DamageType = Enums.DamageType.MAGIC
var radius: float = 0.0
var hit_height: float = SkillData.DEFAULT_HIT_HEIGHT
var tick_count: int = 0
var ticks_done: int = 0
## High tier: skill percent of fire a tick lays on each enemy, and how long it burns; 0 = none.
var burn_total: float = 0.0
var burn_duration: float = 0.0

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
	if high_tier and data.values.has(&"burn_damage") and data.values.has(&"burn_duration"):
		burn_total = data.get_tier_value(&"burn_damage", level, true)
		burn_duration = data.get_tier_value(&"burn_duration", level, true)
	damage_mult = p_mult
	damage_type = data.damage_type


func _ready() -> void:
	EventBus.commander_died.connect(queue_free)


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time (scaled by TimeManager, stopped by Pause).
func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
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
		enemy.call(&"take_damage", DamageInfo.skill_hit(damage_per_tick, damage_mult, damage_type, source, direction, true).caused_by(&"firebomb"))
		if burn_total > 0.0 and burn_duration > 0.0 and enemy.has_method(&"apply_burn"):
			var fire := DamageInfo.skill_hit(burn_total, damage_mult, damage_type, source, direction, true)
			enemy.call(&"apply_burn", fire.raw, burn_duration, damage_type, source, fire.dealt_mult, &"firebomb")
