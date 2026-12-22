class_name PortalWarden
extends DemonEnemy
## Walks some way down its lane, stops and opens a portal: part of the next wave then comes out there
## instead of at the spawn zone. Its channel bar shows how long is left to kill or stagger it. With the
## portal open it marches on, and its blow tears a rift under a target some way off that pulls the commander in.

var _done := false


func _may_blow() -> bool:
	return _done and super()


func _run_errand(_delta: float) -> bool:
	if _done:
		return false
	var rules := DemonRules.find(get_tree())
	var lane := _get_lane()
	if rules == null or lane == null or rules.has_portal(lane, spawn_wave + 1):
		_done = true
		return false
	var spot := lane.to_global(lane.curve.sample_baked(lane.curve.get_baked_length() * demon().portal_lane_share))
	if walk_to(spot):
		start_cast()
	return true


func _on_cast_done() -> void:
	_done = true
	var rules := DemonRules.find(get_tree())
	if rules != null:
		rules.open_portal(_get_lane(), global_position, spawn_wave)
