class_name BladeRainSkill
extends TimedSkill
## Blade Rain: small swords rise round the caster, then chase the cursor until the chase ends or a
## click cuts it short (EventBus.skill_release_requested), when they fly straight on. The swords
## are moved by the visual effect (SkillAreaFx), so this reads them from it each tick
## (blade_rain_blades) and hits what they touch: an enemy within HIT_RADIUS of a sword's body.
## While they chase, a sword hits the same enemy at most once per hit_interval seconds with damage;
## once launched, each sword hits each enemy once with launch_damage. The caster turns to the
## middle of the swords while they chase. Without the visual effect in the tree nothing is hit.

const HIT_RADIUS := 0.6
## Seconds the swords take to rise and line up, and to chase (SkillAreaFx's rain_lift_end and
## rain_chase_time); the commander is held for both.
const LIFT_TIME := 1.2
const CHASE_TIME := 5.0
## Longest it may run if the effect never shows: summon, chase and launch.
const MAX_TIME := 8.0

## "<sword index>:<enemy id>" -> game seconds when that sword may hit that enemy again.
var _next_hit: Dictionary = {}
## "<sword index>:<enemy id>" of the launched swords' hits.
var _launch_hits: Dictionary = {}
var _seen_effect := false
var _capsule: CapsuleShape3D
var _blade_query: HitboxQuery


## A dodge, stun or death of the commander (EventBus.skill_cast_interrupted) ends it.
func stops_with_cast() -> bool:
	return true


func _advance(_from: float, to: float) -> bool:
	var fx := _area_fx()
	if fx == null:
		return to < MAX_TIME
	var state: Dictionary = fx.blade_rain_blades(caster)
	var phase: StringName = state.phase
	if phase == &"over":
		# The effect is made in the same frame as the cast; until it shows, wait a little.
		return not _seen_effect and to < 0.2
	_seen_effect = true
	if phase == &"lift":
		return true
	var blades: Array = state.blades
	var chase := phase == &"chase"
	if chase:
		_face_swords(blades)
	for i in blades.size():
		for enemy in _touched(blades[i], float(state.length)):
			var key := "%d:%d" % [i, enemy.get_instance_id()]
			if chase:
				if to < float(_next_hit.get(key, 0.0)):
					continue
				_next_hit[key] = to + value(&"hit_interval")
				hit(enemy, value(&"damage"), blades[i][1])
			elif not _launch_hits.has(key):
				_launch_hits[key] = true
				hit(enemy, value(&"launch_damage"), blades[i][1])
	return true


func _area_fx() -> SkillAreaFx:
	var manager := get_tree().get_first_node_in_group(&"skill_fx") if is_inside_tree() else null
	if manager == null or not manager.has_method(&"area_fx"):
		return null
	return manager.call(&"area_fx") as SkillAreaFx


## Enemies whose hurt box comes within HIT_RADIUS of the sword's body ([middle, tip direction]).
func _touched(blade: Array, length: float) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var world := get_world_3d()
	if world == null:
		return result
	if _blade_query == null:
		_capsule = CapsuleShape3D.new()
		_blade_query = SkillGeometry.make_query(_capsule)
	_capsule.radius = HIT_RADIUS
	_capsule.height = length + 2.0 * HIT_RADIUS
	var tip: Vector3 = blade[1]
	var basis := Basis(Quaternion(Vector3.UP, tip)) if not tip.is_zero_approx() else Basis.IDENTITY
	var hits := _blade_query.hit(world.direct_space_state, Transform3D(basis, blade[0]))
	return SkillGeometry.damageable(hits)


func _face_swords(blades: Array) -> void:
	if blades.is_empty() or not caster.has_method(&"face_skill_toward"):
		return
	var sum := Vector3.ZERO
	for blade: Array in blades:
		sum += blade[0] as Vector3
	caster.call(&"face_skill_toward", sum / float(blades.size()))
