class_name WardTotem
extends EliteProp
## The crest a Ward Bearer has planted. It keeps effects off the demons round it as the bearer does, and makes them hit
## harder. Broken, it stuns every one of them.

const BEARER: DemonData = preload("res://data/enemies/ward_bearer.tres")
const RENEW_INTERVAL := 0.25
const HOLD := 0.4
const RISE := 0.25

var bearer: WardBearer
var _renew := 0.0


func _ready() -> void:
	super()
	life = _numbers().elite_life
	var ring := get_node(^"AuraRing") as Node3D
	ring.scale = Vector3(reach() * 2.0, 1.0, reach() * 2.0)
	broken.connect(_stun_round)


func reach() -> float:
	return _numbers().aura_radius * _numbers().elite_scale


## Its copy in a co-op run has no bearer of its own.
func _numbers() -> DemonData:
	return bearer.demon() if bearer != null else BEARER


func _tick_prop(delta: float) -> void:
	if not is_instance_valid(bearer) or bearer.is_dead:
		cull(&"OWNER_GONE")
		return
	# Up out of the ground in the blink the bearer lets go of it.
	(get_node(^"Model") as Node3D).position.y = -2.2 * (1.0 - smoothstep(0.0, RISE, age))
	_renew -= delta
	if _renew > 0.0:
		return
	_renew = RENEW_INTERVAL
	for unit in demons_round():
		unit.hold_effect_ward(HOLD)
		unit.hold_fury(bearer.demon().elite_share, HOLD)


func demons_round() -> Array[DemonEnemy]:
	var found: Array[DemonEnemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as DemonEnemy
		if unit != null and not unit is DemonProp and not unit.is_dead and _flat_distance_to(unit) <= reach():
			found.append(unit)
	return found


func _stun_round() -> void:
	if not is_instance_valid(bearer):
		return
	for unit in demons_round():
		unit.stun_for(bearer.demon().elite_seconds)
	DemonImpact.play(get_parent(), DemonArea.circle(global_position, reach()), look_of_fx(), 1.0)
