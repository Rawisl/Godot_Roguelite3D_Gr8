class_name BladeRainSkill
extends TimedSkill
## Blade Rain: small swords rise round the caster (the commander's cast), then chase the cursor (on a
## phone an enemy they pick themselves, SkillFxManager._rain_aim) on
## their own while the commander is free, each going for an enemy near it (SkillAreaFx.rain_seek_radius;
## the high tier turns to the enemies nearest the caster at the end), until the chase ends, when
## they fly straight on. The swords
## are moved by the visual effect (SkillAreaFx), so this reads them from it each tick
## (blade_rain_blades) and hits what they touch: an enemy within HIT_RADIUS of a sword's body, only
## while the sword moves at MIN_SPEED or more. While they chase, a sword hits the same enemy at most
## once per hit_interval seconds with damage; once launched, each sword hits each enemy once with
## launch_damage. A sword's hit grows with how fast it flies: times its speed over speed_ref, held
## between speed_mult_min and speed_mult_max (speed_mult()). The high tier ends in a finish instead: each small sword that strikes the floor
## hits the small circle its crack covers with crack_damage, the great sword hits the big circle
## with big_damage, and its air rush pushes everything in that circle away by the circle's radius.
## A cut cast (a dodge) before the great sword is called sends the small swords straight on, with no
## great sword (SkillAreaFx.cut_blade_rain); after that the finish plays on. The caster turns to the
## middle of the swords while they chase. Without the visual effect in the tree nothing is hit.
## The high tier has HIGH_SWORDS small swords HIGH_SWORD_SIZE times as big instead of SWORDS: each
## of them hits with SWORDS / HIGH_SWORDS times the damage of a small sword, so all of them together
## still deal the same, and its reach and the crack it leaves grow with its size.

## Reach of a small sword's body at its plain size; a bigger sword reaches as much further.
const HIT_RADIUS := 0.6
## Small swords on each tier, and how big the high tier's are next to the low tier's (SkillAreaFx's
## rain_count, rain_high_count and rain_high_size take these).
const SWORDS := 12
const HIGH_SWORDS := 5
const HIGH_SWORD_SIZE := 3.0
## Metres a second a small sword must move to hurt.
const MIN_SPEED := 10.0
## Seconds the swords take to rise and line up, and to chase on each tier (SkillAreaFx's
## rain_lift_end, rain_chase_time and rain_high_chase_time take these); the commander is held for them.
const LIFT_TIME := 1.2
const CHASE_TIME := 8.0
const HIGH_CHASE_TIME := 11.0
## Seconds the high tier's finish takes from the great sword's call until it has faded
## (SkillAreaFx.blade_rain_length(true) - great_sword_call() with its default exports).
const FINISH_TIME := 2.27
## Longest it may run if the effect never shows: summon, the high tier's chase, and its finish.
const MAX_TIME := 17.0
## Game seconds the great sword's push out takes.
const PUSH_TIME := 0.3

## "<sword index>:<enemy id>" -> game seconds when that sword may hit that enemy again.
var _next_hit: Dictionary = {}
## "<sword index>:<enemy id>" of the launched swords' hits.
var _launch_hits: Dictionary = {}
## Where each sword was at the last tick, to tell how fast it moves.
var _last_pos: Dictionary = {}
var _cracks_done := 0
var _landed_done := false
var _wave_done := false
var _seen_effect := false
var _capsule: CapsuleShape3D
var _blade_query: HitboxQuery


## Seconds into the cast when the high tier calls its great sword, when nothing cuts the chase short.
static func great_sword_call() -> float:
	return LIFT_TIME + HIGH_CHASE_TIME


## Seconds the caster is held by the skill on that tier: the rise and the chase, and the high tier's finish.
static func held_time(high_tier: bool) -> float:
	return great_sword_call() + FINISH_TIME if high_tier else LIFT_TIME + CHASE_TIME


func effect_length() -> float:
	return held_time(high_tier)


## A dodge, stun or death of the commander (EventBus.skill_cast_interrupted) cuts it; the effect
## decides what is left (cut_blade_rain) and this follows it.
func stops_with_cast() -> bool:
	return true


## Damage of one small sword for key: the high tier's fewer swords share the low tier's total.
## How many times a key's value one sword of the tier hits for: the high tier's few big swords each
## carry SWORDS / HIGH_SWORDS small swords' worth of the sword keys. Texts show a sword's real hit.
static func sword_scale(key: StringName, high: bool) -> float:
	if not high or not key in [&"damage", &"launch_damage", &"crack_damage"]:
		return 1.0
	return float(SWORDS) / float(HIGH_SWORDS)


func sword_damage(key: StringName) -> float:
	var base := _value_or(key, &"launch_damage") if key == &"crack_damage" else value(key)
	return base * sword_scale(key, high_tier)


## Damage factor of a sword flying at speed metres a second; 1 when the skill has no speed_ref.
func speed_mult(speed: float) -> float:
	if not data.values.has(&"speed_ref") or value(&"speed_ref") <= 0.0:
		return 1.0
	return clampf(speed / value(&"speed_ref"), value(&"speed_mult_min"), value(&"speed_mult_max"))


func _on_skill_cast_interrupted(_skill_id: StringName) -> void:
	pass


func _advance(from: float, to: float) -> bool:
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
	if phase == &"finale":
		_finale(state)
		return true
	var blades: Array = state.blades
	var chase := phase == &"chase"
	if chase:
		_face_swords(blades)
	var step := maxf(to - from, 0.0001)
	for i in blades.size():
		var at: Vector3 = blades[i][0]
		var speed: float = at.distance_to(_last_pos[i]) / step if _last_pos.has(i) else 0.0
		_last_pos[i] = at
		if speed < MIN_SPEED:
			continue
		var fast := speed_mult(speed)
		for enemy in _touched(blades[i], float(state.length), HIT_RADIUS * float(state.get("size", 1.0))):
			var key := "%d:%d" % [i, enemy.get_instance_id()]
			if chase:
				if to < float(_next_hit.get(key, 0.0)):
					continue
				_next_hit[key] = to + value(&"hit_interval")
				hit(enemy, sword_damage(&"damage") * fast, blades[i][1])
				fx.blade_rain_impact(caster, _hit_point(enemy), blades[i][1])
			elif not _launch_hits.has(key):
				_launch_hits[key] = true
				hit(enemy, sword_damage(&"launch_damage") * fast, blades[i][1])
				fx.blade_rain_impact(caster, _hit_point(enemy), blades[i][1])
	return true


## The high tier's finish: each new crack hits its small circle, then the great sword its big one,
## then its air rush pushes the big circle clear.
func _finale(state: Dictionary) -> void:
	var cracks: Array = state.get("cracks", [])
	while _cracks_done < cracks.size():
		var spot: Vector3 = cracks[_cracks_done]
		_cracks_done += 1
		for enemy in targets_in_circle(spot, float(state.crack_radius)):
			hit(enemy, sword_damage(&"crack_damage"), TimedSkill.flat_dir(spot, enemy))
	var centre: Vector3 = state.get("centre", global_position)
	var big := float(state.big_radius)
	if state.get("landed", false) and not _landed_done:
		_landed_done = true
		for enemy in targets_in_circle(centre, big):
			hit(enemy, _value_or(&"big_damage", &"launch_damage"), TimedSkill.flat_dir(centre, enemy), true)
	if state.get("wave", false) and not _wave_done:
		_wave_done = true
		TimedSkill.push_out(targets_in_circle(centre, big), centre, big, PUSH_TIME)


func _value_or(key: StringName, fallback: StringName) -> float:
	return value(key) if data.values.has(key) else value(fallback)


## Where a hit enemy shows its spark: about chest height.
static func _hit_point(enemy: Node3D) -> Vector3:
	return enemy.global_position + Vector3.UP * 0.9


func _area_fx() -> SkillAreaFx:
	var manager := get_tree().get_first_node_in_group(&"skill_fx") if is_inside_tree() else null
	if manager == null or not manager.has_method(&"area_fx"):
		return null
	return manager.call(&"area_fx") as SkillAreaFx


## Enemies whose hurt box comes within reach of the sword's body ([middle, tip direction]).
func _touched(blade: Array, length: float, reach: float) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var world := get_world_3d()
	if world == null:
		return result
	if _blade_query == null:
		_capsule = CapsuleShape3D.new()
		_blade_query = SkillGeometry.make_query(_capsule, &"blade_rain")
	_capsule.radius = reach
	_capsule.height = length + 2.0 * reach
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
