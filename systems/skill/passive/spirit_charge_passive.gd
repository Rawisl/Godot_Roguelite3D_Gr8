class_name SpiritChargePassive
extends PassiveEffect
## Spirit Swords, the answer to big units with much HP: each plain swing sticks a ghost sword in every enemy it hits,
## kept `sword_time` seconds from the last one. At `swords` of them they all burst for `burst_damage` percent of a
## sword hit, plus `hp_share` of the enemy's max HP for each sword (`boss_hp_share` on a boss), and break its poise,
## once every `break_rest` seconds. A hit of an active skill bursts the swords there are, for their part of the damage.
## Looks: the swords dive into the enemy and stay there; as they burst they are torn out, whirl round it and stab through it from all
## sides, with a cut of light for each and a wave over the floor (PassiveStuckSwords).

const AURA_STRENGTH := 0.7
const AURA_PRIORITY := 30
## Seconds a copy sticks nothing in a unit whose swords have just burst: the server sends the hit that made them burst
## after the word of the burst.
const COPY_LAG := 0.1

## Per enemy (instance id): {target, swords, left (seconds they stay), rest (seconds before it breaks again),
## lag (a copy: seconds left of COPY_LAG)}.
var _stuck: Dictionary[int, Dictionary] = {}


func on_level_changed() -> void:
	var look := fx()
	if look != null:
		look.set_aura_source(data.id, look.charge_color, AURA_STRENGTH, AURA_PRIORITY)


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	for target in targets:
		if is_instance_valid(target) and target is Enemy and not (target as Enemy).is_dead:
			stick(target)


func swords_in(target: Node3D) -> int:
	return int(_stuck.get(target.get_instance_id(), {}).get("swords", 0))


func stick(enemy: Enemy) -> void:
	var key := enemy.get_instance_id()
	var entry: Dictionary = _stuck.get(key, {"target": enemy, "swords": 0, "left": 0.0, "rest": 0.0})
	if float(entry.get("lag", 0.0)) > 0.0:
		return
	entry.swords = int(entry.swords) + 1
	entry.left = value(&"sword_time")
	_stuck[key] = entry
	var look := fx()
	if look != null:
		look.props.stuck.stick(enemy, int(entry.swords) - 1)
		look.spirit_step(enemy.global_position + Vector3.UP, int(entry.swords))
	# A copy waits for the word to burst.
	if int(entry.swords) >= int(value(&"swords")) and not is_copy():
		burst(enemy, int(entry.swords))


func on_copy_hit(unit: Node3D) -> void:
	var enemy := unit as Enemy
	if enemy != null and not enemy.is_dead:
		stick(enemy)


func on_hit_landed(target: Node3D, info: DamageInfo) -> void:
	if info.is_skill and not info.is_dot and is_instance_valid(target) and target is Enemy and swords_in(target) > 0:
		burst(target, swords_in(target))


## Bursts the count swords stuck in enemy.
func burst(enemy: Enemy, count: int) -> void:
	if enemy == null or count <= 0:
		return
	tell(&"burst", [enemy, count])
	var key := enemy.get_instance_id()
	var entry: Dictionary = _stuck.get(key, {"target": enemy, "swords": 0, "left": 0.0, "rest": 0.0})
	entry.swords = 0
	entry.left = 0.0
	if is_copy():
		entry.lag = COPY_LAG
		_stuck[key] = entry
	var most := maxi(int(value(&"swords")), 1)
	# A copy that joined late may have fewer stuck than burst.
	count = mini(count, most)
	var look := fx()
	if look != null:
		look.props.stuck.burst(enemy)
		look.spirit_burst(enemy.global_position + Vector3.UP, count, look.props.stuck.burst_time, way_to(enemy))
	sound(&"sword_hit_armor", enemy.global_position)
	if is_copy() or enemy.is_dead:
		return
	var way := way_to(enemy)
	var info := sword_hit_info(value(&"burst_damage") * count / most, way)
	var share := value(&"boss_hp_share") if enemy.is_boss() else value(&"hp_share")
	info.raw += enemy.health.max_hp * share * count / maxf(info.dealt_mult, 0.001)
	enemy.take_damage(info)
	if count < most or float(entry.rest) > 0.0 or enemy.is_dead:
		return
	if enemy.break_poise(way, 0.0):
		entry.rest = value(&"break_rest")
		counter_foe(enemy)


func on_removed() -> void:
	super()
	var look := fx()
	if look != null:
		for entry: Dictionary in _stuck.values():
			look.props.stuck.drop(entry.target)
	_stuck.clear()


func _physics_process(delta: float) -> void:
	for key in _stuck.keys():
		var entry: Dictionary = _stuck[key]
		entry.left = float(entry.left) - delta
		entry.rest = maxf(0.0, float(entry.rest) - delta)
		entry.lag = maxf(0.0, float(entry.get("lag", 0.0)) - delta)
		# Untyped: the enemy may have been freed since.
		var target = entry.target
		var gone: bool = not is_instance_valid(target) or target.is_dead
		if float(entry.left) > 0.0 and not gone:
			continue
		if int(entry.swords) > 0 and fx() != null:
			fx().props.stuck.drop(target)
		entry.swords = 0
		if gone or (float(entry.rest) <= 0.0 and float(entry.lag) <= 0.0):
			_stuck.erase(key)
