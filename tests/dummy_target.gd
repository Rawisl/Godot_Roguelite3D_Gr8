extends CharacterBody3D

var hp: int = 40
var max_hp: int = 40


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> void:
	var amount: int = 0
	var damage_type: Enums.DamageType = p_damage_type
	if damage_input is DamageInfo:
		amount = damage_input.amount
		damage_type = damage_input.damage_type
	elif damage_input is int:
		amount = damage_input

	var prev_hp := hp
	hp = maxi(0, hp - amount)

	var type_str := Enums.damage_type_key(damage_type)

	print("[HIT] %s trúng đòn! Sát thương: %d | Loại: %s | HP: %d/%d" % [
		name, amount, type_str, hp, max_hp
	])
