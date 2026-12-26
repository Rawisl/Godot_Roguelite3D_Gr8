extends DemonEliteMove
## It tears a wide gate across the lane and another nearer to the barrier. Whatever walks into the first comes out of the
## second; the commander may go through either of them.

const GATE := "res://entities/enemy/demon/elite/demon_gate.tscn"
const AHEAD := 2.5

var _pair: Array[DemonGate] = []


func _wants() -> bool:
	return (unit as PortalWarden).has_opened() and unit.get_tree().get_nodes_in_group(DemonGate.GROUP).is_empty() \
			and hero_within(data().elite_range) != null and _lane_room() > 0.0


## Metres of the lane left for the far gate, once the near one and the ground before the barrier are taken off.
func _lane_room() -> float:
	var lane := unit._get_lane()
	if lane == null:
		return 0.0
	return minf(data().elite_length, _barrier_offset(lane) - _offset(lane) - AHEAD) if _barrier_offset(lane) - _offset(lane) - AHEAD >= data().elite_length * 0.6 else 0.0


func _offset(lane: Path3D) -> float:
	return lane.curve.get_closest_offset(lane.to_local(unit.global_position))


## How far along the lane is the last point elite_radius metres off the barrier.
func _barrier_offset(lane: Path3D) -> float:
	var fortress := unit.get_tree().get_first_node_in_group(&"fortress") as Node3D
	var least := Enemy._ring_radius(fortress) + data().elite_radius
	var at := lane.curve.get_baked_length()
	while fortress != null and at > 0.0 and PillarStalker._flat_between(lane.to_global(lane.curve.sample_baked(at)), fortress.global_position) < least:
		at -= 1.0
	return at


func _begin() -> void:
	var lane := unit._get_lane()
	var near := _offset(lane) + AHEAD
	_pair.clear()
	for offset: float in [near, near + _lane_room()]:
		var gate := put_down(GATE, lane.to_global(lane.curve.sample_baked(offset))) as DemonGate
		var way := lane.to_global(lane.curve.sample_baked(offset + 0.5)) - lane.to_global(lane.curve.sample_baked(offset - 0.5))
		gate.open(way, data().elite_width, data().elite_windup, data().elite_life, unit.look_of_fx())
		_pair.append(gate)
	_pair[0].lead_to(_pair[1])
	face(_pair[0].global_position)
	unit.hold_clip(&"cast", data().elite_windup)
	unit.charge_on("ArmL", data().elite_windup, 0.9, PortalWarden.HAND_L)
	unit.charge_on("ArmR", data().elite_windup, 0.9, PortalWarden.HAND_R)


func _run(_delta: float) -> void:
	if age >= data().elite_windup:
		EventBus.sfx_requested.emit(&"film_portal", unit.global_position, -1)
		finish()


func _cut() -> void:
	unit._drop_charges()
	_shut()


func _shut() -> void:
	for gate in _pair:
		if is_instance_valid(gate):
			gate.shut()
	_pair.clear()


## Killed, it takes its gates with it.
func end() -> void:
	_shut()
