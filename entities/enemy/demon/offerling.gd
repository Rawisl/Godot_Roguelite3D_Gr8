class_name Offerling
extends DemonEnemy
## Cheap, in packs, and never fights: it walks to the nearest altar, kneels and dies
## there for a Dark Seal. Killed on the way it is worth nothing to its side.

var _altar: Node3D


func _run_errand(_delta: float) -> bool:
	var rules := DemonRules.find(get_tree())
	if rules == null:
		return false
	if not is_instance_valid(_altar) or _altar.is_queued_for_deletion():
		_altar = rules.nearest_altar(self)
	if _altar == null:
		return false
	if walk_to(_altar.global_position, _kneel_distance()):
		start_cast()
	return true


func _kneel_distance() -> float:
	var fixed := _altar as DemonAltar
	return fixed.reach if fixed != null else demon().altar_touch


func _on_cast_done() -> void:
	var rules := DemonRules.find(get_tree())
	if rules == null or not is_instance_valid(_altar):
		return
	rules.add_seal()
	cull(&"OFFERED")


func _execute_attack_action() -> void:
	pass
