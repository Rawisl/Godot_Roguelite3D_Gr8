class_name BattleSide
extends RefCounted
## Who fights whom. Nearly every unit is wild: its foes are the commander and the units that fight for the
## commander for a few seconds (HeroAlly). The foes of those allies are the wild units.
## An ally is in ALLY_GROUP and not in the group "enemy", and its hurt box lies on the commander's layer, so
## towers, skills and the sword leave it alone and the enemy's blows and shots find it.

const ALLY_GROUP := &"hero_ally"


## True for the commander and for the units that fight for it.
static func is_hero_side(node: Variant) -> bool:
	if not is_instance_valid(node) or not node is Node:
		return false
	return (node as Node).is_in_group(&"commander") or (node as Node).is_in_group(ALLY_GROUP)


## True when node is a unit that fights for the commander. What a unit leaves in the world (a pool, a bomb)
## asks this as it is made, since the unit may be gone by the time it hurts.
static func is_ally(node: Variant) -> bool:
	return is_instance_valid(node) and node is Enemy and (node as Enemy).is_ally


## True when a unit, an ally or a wild one, fights target the way a wild unit fights the commander: on foot,
## with a warning and a chance to miss, not as a building.
static func is_foe(target: Variant, for_ally: bool) -> bool:
	if not for_ally:
		return is_hero_side(target)
	return is_instance_valid(target) and target is Enemy and (target as Enemy).is_in_group(&"enemy")


## Everyone a unit of that side may hurt on foot, wherever they stand.
static func foes(tree: SceneTree, for_ally: bool) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if tree == null:
		return found
	if for_ally:
		for node in tree.get_nodes_in_group(&"enemy"):
			var unit := node as Enemy
			if unit != null and not unit.is_dead and unit.can_be_targeted():
				found.append(unit)
		return found
	# A player's machine only shows what the units of the server do.
	if CoopMode.is_client():
		return found
	for hero in Heroes.all(tree):
		found.append(hero as Node3D)
	for unit in Enemy.allies:
		if is_instance_valid(unit) and not unit.is_dead:
			found.append(unit)
	return found


## The physics layers a blow of that side looks for: mask is a wild unit's. An ally hurts no building.
static func hit_mask(mask: int, for_ally: bool) -> int:
	return HitboxQuery.ENEMY_HURT_LAYER if for_ally else mask
