class_name TimedSkill
extends Node3D
## Base of the skills whose hits come over time after the cast (pulls, delayed blows, dashes). It
## sits beside the caster, ticks on game time (follows x2 / x3, holds while paused) and frees itself
## when _advance says it is over, when the caster is gone or dies, or, for a gathering cast, when
## EventBus.skill_cast_interrupted cuts that skill.

## Every effect made by spawn() is in this group.
const GROUP := &"timed_skill"

var caster: Node3D
var data: SkillData
var level: int = 1
var damage_mult: float = 1.0
var high_tier: bool = false
## Game seconds since the cast.
var elapsed: float = 0.0


var _shape: CylinderShape3D
var _query: HitboxQuery


## Adds skill next to the caster at point, set up for this cast. Null when the caster is gone.
static func spawn(skill: TimedSkill, p_caster: Node3D, p_data: SkillData, p_level: int, p_mult: float,
		point: Vector3, p_high_tier := false) -> TimedSkill:
	if p_caster == null or not is_instance_valid(p_caster) or not p_caster.is_inside_tree() or p_data == null:
		return null
	var parent := p_caster.get_parent()
	if parent == null:
		return null
	skill.caster = p_caster
	skill.data = p_data
	skill.level = p_level
	skill.damage_mult = p_mult
	skill.high_tier = p_high_tier
	skill.name = String(p_data.id).to_pascal_case()
	# Before the new effect takes anything on the caster, the ones still out let go of it.
	for node in p_caster.get_tree().get_nodes_in_group(GROUP):
		var earlier := node as TimedSkill
		if earlier != null and earlier.caster == p_caster and earlier._is_same_effect(skill):
			earlier._on_cast_again()
	skill.add_to_group(GROUP)
	parent.add_child(skill)
	skill.global_position = point
	return skill


func _ready() -> void:
	# Those are signals of the local commander; CoopAllyFx ends the other player's skills.
	if SkillActor.is_shown_only(caster):
		return
	if stops_with_cast():
		EventBus.skill_cast_interrupted.connect(_on_skill_cast_interrupted)
	EventBus.commander_died.connect(_on_commander_died)
	if ends_with_commander():
		EventBus.town_state_changed.connect(_on_town_state_changed)


func _physics_process(delta: float) -> void:
	SkillActor.play(caster, tick.bind(delta))


## delta is game time. Steps the skill from the time before to the time after.
func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree():
		queue_free()
		return
	var from := elapsed
	elapsed += delta
	if not _advance(from, elapsed):
		queue_free()


## Game seconds the effect normally lasts after the cast; SkillRunner adds it to the cooldown.
func effect_length() -> float:
	return 0.0


## True for a skill whose cooldown starts when its effect ends, even when that is before effect_length().
func cooldown_from_end() -> bool:
	return false


## True for a skill whose effect goes when its gathering cast is cut.
func stops_with_cast() -> bool:
	return false


## True for a skill carried on the commander that also goes when the commander enters Commander mode
## (the fortress quarter). Skills that place things on the field leave it false and play on there. The
## commander's death ends every skill.
func ends_with_commander() -> bool:
	return false


## True while a second press of the skill's key does something; repress() is then called.
func accepts_repress() -> bool:
	return false


## The skill's key was pressed again while the effect runs (SkillRunner.press_again).
func repress() -> void:
	pass


## Seconds into the cast from which a cut cast no longer takes the effect away
## (SkillRunner.keep_after); INF when a cut always does.
func keep_after() -> float:
	return SkillRunner.keep_after(data.id, high_tier) if data != null else INF


## True when other is another cast of this very effect. The script counts too: a skill can send out smaller effects
## under its own data (the waves of Phantom Echo), and those are no new cast.
func _is_same_effect(other: TimedSkill) -> bool:
	return data != null and data.id == other.data.id and get_script() == other.get_script()


## Called when the same caster casts this skill again while this effect is still out (the skill was swapped out and
## bought back), just before the new effect starts. A skill that holds something there is only one of on the caster
## lets go of it here without ending it, so that its own end does not take it from the new cast. It can also come
## while this effect is already queued to be freed.
func _on_cast_again() -> void:
	pass


## Called instead of freeing when the cast is cut after keep_after(); the effect plays on.
func _on_cut_kept() -> void:
	pass


## Does what falls between game seconds from (excluded, unless it is 0) and to. False when it is over.
func _advance(_from: float, _to: float) -> bool:
	return false


func _on_commander_died() -> void:
	queue_free()


func _on_town_state_changed(inside: bool) -> void:
	if inside:
		queue_free()


func _on_skill_cast_interrupted(skill_id: StringName) -> void:
	if data == null or skill_id != data.id:
		return
	if elapsed >= keep_after():
		_on_cut_kept()
		return
	queue_free()


## True when the moment at (seconds after the cast) falls in this step.
static func crossed(from: float, to: float, at: float) -> bool:
	return to >= at and (from < at or (from == 0.0 and at == 0.0))


## The skill's value for key on this cast's tier (SkillData.get_tier_value).
func value(key: StringName) -> float:
	return data.get_tier_value(key, level, high_tier)


## Live, damageable enemies whose hurt box touches the circle of radius round centre, nearest first.
func targets_in_circle(centre: Vector3, radius: float) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var world := get_world_3d()
	if world == null or radius <= 0.0:
		return result
	if _query == null:
		_shape = SkillGeometry.make_cylinder(radius, data.hit_height)
		_query = SkillGeometry.make_query(_shape, data.id)
	SkillGeometry.set_cylinder(_shape, radius, data.hit_height)
	var hits := _query.hit(world.direct_space_state, SkillGeometry.standing_transform(centre, data.hit_height))
	return SkillGeometry.damageable(hits)


## A skill hit of base_damage on enemy, pushed the way dir points. A heavy hit's damage number stays longer and bigger.
func hit(enemy: Node3D, base_damage: float, dir: Vector3, heavy := false) -> void:
	var info := DamageInfo.skill_hit(base_damage, damage_mult, data.damage_type, caster, dir, false, data.id)
	info.heavy_number = heavy
	enemy.call(&"take_damage", info)


## The way the caster's model faces, flat; its aim when it has no model.
func model_facing() -> Vector3:
	if caster.has_method(&"model_facing"):
		return caster.model_facing()
	var aim: Variant = caster.get(&"aim_dir")
	var flat := Vector3(aim.x, 0.0, aim.z) if aim is Vector3 else Vector3.ZERO
	return flat.normalized() if not flat.is_zero_approx() else Vector3.FORWARD


## current swung round the vertical toward goal, closing the gap at rate turn over delta seconds.
static func eased_facing(current: Vector3, goal: Vector3, turn: float, delta: float) -> Vector3:
	var yaw := lerp_angle(atan2(current.x, current.z), atan2(goal.x, goal.z), 1.0 - exp(-turn * delta))
	return Vector3(sin(yaw), 0.0, cos(yaw))


## Ground-plane direction from centre to the enemy, forward when they overlap.
static func flat_dir(centre: Vector3, enemy: Node3D) -> Vector3:
	var offset := enemy.global_position - centre
	offset.y = 0.0
	return offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD


## Slides every enemy in targets straight away from centre by out_radius metres (the skill's radius,
## wherever the enemy stands in it), over duration seconds. Enemies that cannot be moved stay.
static func push_out(targets: Array[Node3D], centre: Vector3, out_radius: float, duration: float) -> void:
	for enemy in targets:
		if not enemy.has_method(&"apply_skill_slide"):
			continue
		var offset := enemy.global_position - centre
		offset.y = 0.0
		var distance := offset.length()
		if out_radius <= 0.0:
			continue
		var dir := offset / distance if distance > 0.01 else Vector3.FORWARD
		enemy.call(&"apply_skill_slide", dir * out_radius, duration)


## Calls step after seconds of game time, unless node is gone or dead by then.
static func later(node: Node, seconds: float, step: Callable) -> void:
	if node == null or not node.is_inside_tree():
		return
	var ref: WeakRef = weakref(node)
	var other: WeakRef = weakref(SkillActor.current) if SkillActor.current != null else null
	node.get_tree().create_timer(seconds, false).timeout.connect(func() -> void:
		var alive: Object = ref.get_ref()
		if alive == null or not (alive as Node).is_inside_tree() or alive.get(&"is_dead") == true:
			return
		if other == null:
			step.call()
		elif other.get_ref() != null:
			SkillActor.play(other.get_ref(), step))


## Slides every enemy in targets step metres towards centre over duration seconds, stopping
## stop_at metres short of it; meanwhile they take no steps of their own. Enemies that cannot be
## moved are left where they are.
static func pull_towards(targets: Array[Node3D], centre: Vector3, step: float, duration: float, stop_at := 0.5) -> void:
	for enemy in targets:
		if not enemy.has_method(&"apply_skill_slide"):
			continue
		var offset := centre - enemy.global_position
		offset.y = 0.0
		var room := offset.length() - stop_at
		if room <= 0.0:
			continue
		enemy.call(&"apply_skill_slide", offset.normalized() * minf(step, room), duration, true)
