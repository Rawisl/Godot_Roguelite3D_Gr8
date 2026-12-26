class_name EliteProp
extends DemonProp
## Something an elite sets down for the commander to break: towers neither aim at it nor chip it.


func is_hidden_from_towers() -> bool:
	return true


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var info := damage_input as DamageInfo
	if info == null or not info.is_from_commander():
		return 0
	return super(damage_input, p_damage_type)
