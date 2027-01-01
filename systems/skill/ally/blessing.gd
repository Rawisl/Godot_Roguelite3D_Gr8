class_name Blessing
extends RefCounted
## What the Healer's blessing (BlessingSkill) does for one it covers, the commander or an ally hero: more damage dealt, and
## a layer of points that takes blows in place of its HP. True damage goes past the layer.

var damage_bonus := 0.0
var ward := 0


func start(p_damage_bonus: float, points: int) -> void:
	damage_bonus = p_damage_bonus
	ward = points


func end() -> void:
	damage_bonus = 0.0
	ward = 0


## Factor on the damage its holder deals.
func dealt_mult() -> float:
	return 1.0 + damage_bonus


## What is left of a hit after the layer took its part.
func soak(amount: int, holder: Node3D) -> int:
	var taken := mini(ward, maxi(amount, 0))
	if taken <= 0:
		return amount
	ward -= taken
	EventBus.ward_soaked.emit(holder, taken)
	return amount - taken
