class_name BladeBreaker
extends DemonEnemy
## Armoured in jagged iron: every sword hit on it wears the commander's weapon down. Skills and towers
## cost nothing, and the base sword has no durability to lose.
## Its blow is a heavy chop down a strip of ground: one that draws blood wears the weapon further.


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var dealt := super(damage_input, p_damage_type)
	if dealt > 0 and damage_input is DamageInfo and _is_sword_hit(damage_input):
		_wear_weapon(demon().weapon_wear)
	return dealt


func _is_sword_hit(info: DamageInfo) -> bool:
	return info.is_from_commander() and not info.is_skill and not info.is_weapon_effect and not info.is_dot


func _after_blow(_hits: Array[Node3D], bled: Node3D) -> void:
	if bled != null:
		_wear_weapon(demon().blow_wear)


func _wear_weapon(times: int) -> void:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state == null:
		return
	for i in times:
		run_state.wear_equipped_weapon()
