extends DemonEliteMove
## It snatches up another Offerling, holds it over its head and hurls it on toward the altar. Cut short, it drops the one it
## holds, stunned. DemonData.elite_count times in its life.

const CARRY_GAP := 0.25
const FLIGHT := 0.6
const ARC := 2.2
const DROP_STUN := 2.0
## An Offerling nearer to its altar than this gets there by itself.
const NEAR_ALTAR := 6.0

var victim: Offerling
var _thrown := 0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flying := false


func _wants() -> bool:
	if _thrown >= data().elite_count:
		return false
	victim = _nearest_other()
	return victim != null


func _nearest_other() -> Offerling:
	var rules := DemonRules.find(unit.get_tree())
	if rules == null:
		return null
	var best: Offerling = null
	var best_gap := data().elite_range
	for node in unit.get_tree().get_nodes_in_group(&"enemy"):
		var other := node as Offerling
		if other == null or other == unit or other.is_elite or other.is_dead or other.spawn_grace or other.is_casting() \
				or other.is_held or other.current_state == Enums.EnemyState.STAGGER:
			continue
		var gap := unit._flat_distance_to(other)
		var altar := rules.nearest_altar(other)
		if gap <= best_gap and altar != null and other._flat_distance_to(altar) > NEAR_ALTAR:
			best = other
			best_gap = gap
	return best


func _begin() -> void:
	_flying = false
	victim.hold_up(true)
	_from = victim.global_position
	unit.play_strike(&"attack", data().elite_windup)
	unit.charge_on("Body", data().elite_windup, 0.9, Vector3.UP * 0.35)


func _run(delta: float) -> void:
	if not is_instance_valid(victim) or victim.is_dead:
		finish()
		return
	if not _flying:
		var up := unit._head_top() * unit.scale.y + CARRY_GAP
		var share := smoothstep(0.0, 0.35, age / data().elite_windup)
		victim.global_position = _from.lerp(unit.global_position, share) + Vector3.UP * up * share
		if age >= data().elite_windup:
			_throw()
		return
	var way := clampf((age - data().elite_windup) / FLIGHT, 0.0, 1.0)
	victim.global_position = _from.lerp(_to, way) + Vector3.UP * sin(way * PI) * ARC
	victim.rotate_y(delta * 9.0)
	if way >= 1.0:
		_land(false)
		finish()


func _throw() -> void:
	_flying = true
	_thrown += 1
	_from = victim.global_position
	_to = _landing()
	face(_to)
	DemonDust.puff_at(unit.get_parent(), feet() + Vector3.UP * 0.15, unit.look_of_fx())


## elite_length metres along its way to the altar, short of the altar itself.
func _landing() -> Vector3:
	var start := feet()
	var altar := DemonRules.find(unit.get_tree()).nearest_altar(victim)
	if altar == null:
		return start
	var path := NavigationServer3D.map_get_path(unit.nav.get_navigation_map(), start, altar.global_position, true)
	var left := minf(data().elite_length, maxf(_length(path) - NEAR_ALTAR * 0.5, 0.0))
	for i in range(1, path.size()):
		var step := (path[i] - path[i - 1]) * Vector3(1.0, 0.0, 1.0)
		if step.length() >= left:
			return (path[i - 1] + step.normalized() * left) * Vector3(1.0, 0.0, 1.0)
		left -= step.length()
	return path[-1] * Vector3(1.0, 0.0, 1.0) if not path.is_empty() else start


static func _length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	return total


func _land(dropped: bool) -> void:
	victim.global_position = (_to if _flying else feet()) + Vector3.UP * 0.02
	victim.hold_up(false)
	DemonDust.puff_at(unit.get_parent(), victim.global_position + Vector3.UP * 0.15, unit.look_of_fx())
	if dropped:
		victim.stun_for(DROP_STUN)


func _cut() -> void:
	if is_instance_valid(victim) and not victim.is_dead:
		_land(not _flying)
