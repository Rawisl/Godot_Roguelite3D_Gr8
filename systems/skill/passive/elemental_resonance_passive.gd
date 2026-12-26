class_name ElementalResonancePassive
extends PassiveEffect
## Elemental Resonance: when an enemy is hit by a physical skill and a magic skill within `window` game seconds
## of each other, it resonates: the energy compresses for COMPRESS_TIME seconds, then every enemy within `radius`
## of it takes `burst_damage` percent of the skill base damage as magic, raised like a skill's hit. The same enemy
## cannot resonate again for `cooldown` seconds.
## Looks: no lasting glow on the commander; a skill cast runs a short line of its damage type's colour up the
## blade. A physical skill hit leaves an orange diamond mark on the enemy, a magic one a pink round mark; with both
## a thin line joins them and they pulse in turn, blinking out at the end of the window. Resonating, both flare and
## draw into the middle of the body, then it bursts in pink-white with a ring along the floor and a few shards.

## Seconds the two energies compress before the burst.
const COMPRESS_TIME := 0.15

## Per enemy (instance id): {physical, magic: game time of the last hit of that type (-INF none), rest_until}.
var _marks: Dictionary[int, Dictionary] = {}
var _time := 0.0
## Resonances compressing: {target (untyped: may be freed), at (where it stood), dir, left}.
var _compressing: Array[Dictionary] = []


func on_hit_landed(target: Node3D, info: DamageInfo) -> void:
	if not info.is_skill or not is_instance_valid(target):
		return
	var key := target.get_instance_id()
	var mark: Dictionary = _marks.get(key, {"physical": -INF, "magic": -INF, "rest_until": -INF})
	var magic := info.damage_type == Enums.DamageType.MAGIC
	var mine := "magic" if magic else "physical"
	var other := "physical" if magic else "magic"
	mark[mine] = _time
	_marks[key] = mark
	if _time < float(mark.rest_until):
		return
	var look := fx()
	if look != null:
		look.resonance_mark(target, magic, value(&"window"))
	if _time - float(mark[other]) > value(&"window"):
		return
	mark.physical = -INF
	mark.magic = -INF
	mark.rest_until = _time + value(&"cooldown")
	_compressing.append({"target": target, "at": target.global_position, "dir": info.hit_direction, "left": COMPRESS_TIME})
	if look != null:
		look.resonance_compress(target, COMPRESS_TIME)


func on_skill_cast(skill_id: StringName, _origin: Vector3) -> void:
	var look := fx()
	if look == null:
		return
	for skill in SkillRunner.SKILLS:
		if skill.id == skill_id:
			look.resonance_cast(skill.damage_type == Enums.DamageType.MAGIC)
			return


## Bursts round target now. Returns the enemies hit.
func burst(target: Node3D, direction: Vector3) -> Array[Node3D]:
	return burst_at(target.global_position, direction)


## The burst at centre. Returns the enemies hit.
func burst_at(centre: Vector3, direction: Vector3) -> Array[Node3D]:
	var who := caster()
	if who == null:
		return []
	var info := skill_hit_info(value(&"burst_damage"), Enums.DamageType.MAGIC, direction)
	info.is_area = true
	var radius := value(&"radius")
	var hit := hit_circle(centre, radius, info)
	var look := fx()
	if look != null:
		look.resonance_burst(centre, radius, hit)
	EventBus.sfx_requested.emit(&"enemy_explode", centre, -1)
	return hit


func on_commander_died() -> void:
	_marks.clear()
	_compressing.clear()


func on_removed() -> void:
	_marks.clear()
	_compressing.clear()
	var look := fx()
	if look != null:
		look.resonance_clear()


func _physics_process(delta: float) -> void:
	_time += delta
	for i in range(_compressing.size() - 1, -1, -1):
		_compressing[i].left = float(_compressing[i].left) - delta
		if float(_compressing[i].left) > 0.0:
			continue
		var pending: Dictionary = _compressing[i]
		_compressing.remove_at(i)
		# The enemy may have died or been freed while it compressed: the burst stays where it stood.
		var target = pending.target
		var centre: Vector3 = target.global_position if is_instance_valid(target) else pending.at
		burst_at(centre, pending.dir)
	# Drop marks nobody can use any more, once a second.
	if fmod(_time, 1.0) >= delta:
		return
	var stale := value(&"window") + value(&"cooldown")
	for key in _marks.keys():
		var mark: Dictionary = _marks[key]
		if _time - maxf(float(mark.physical), float(mark.magic)) > stale and _time >= float(mark.rest_until):
			_marks.erase(key)
