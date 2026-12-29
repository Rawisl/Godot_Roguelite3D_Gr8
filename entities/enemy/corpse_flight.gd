class_name CorpseFlight
extends RefCounted
## Throws the body of an enemy along the blow that struck it down: it turns to face the blow, slides away easing out and
## hops while its death clip plays. Only the look of it: the unit is dead, counted and paid by then, and its body touches
## nothing. It stops short of walls and buildings and stays where there is no floor to land on.

const CONFIG: KillFeelConfig = preload("res://data/config/kill_feel.tres")
## Physics layers a body does not fly through: world, structure and the town gate.
const WALLS := 1 | 8 | 256
const FLOOR := 1
## Metres over the floor the way ahead is felt at, and kept free before a wall.
const FEEL_HEIGHT := 0.7
const CLEARANCE := 0.45
## Shorter flights are left out.
const LEAST := 0.3
## Metres up and down from the unit's feet a floor is looked for where it lands.
const STEP_UP := 1.0
const STEP_DOWN := 1.2


## True when the body flies off.
static func start(unit: Enemy, blow: DamageInfo) -> bool:
	if blow == null or not unit.is_inside_tree():
		return false
	var way := way_of(unit, blow)
	var metres := CONFIG.metres_of(blow) * randf_range(1.0 - CONFIG.scatter, 1.0 + CONFIG.scatter)
	if unit.data != null and unit.data.sword_nudge <= 0.0:
		metres *= CONFIG.heavy_share
	if way.is_zero_approx() or metres < LEAST:
		return false
	var from := unit.global_position
	var to: Variant = _landing(unit, from, way, metres)
	if to == null:
		return false
	unit.rotation.y = atan2(-way.x, -way.z)
	unit.create_tween().tween_property(unit, ^"global_position", to, CONFIG.time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var model := unit.get_node_or_null(^"Model") as Node3D
	if model != null:
		var rest := model.position.y
		var hop := unit.create_tween()
		hop.tween_property(model, ^"position:y", rest + hop_of(from.distance_to(to)), CONFIG.time * 0.4) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(model, ^"position:y", rest, CONFIG.time * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return true


static func hop_of(metres: float) -> float:
	return minf(metres * CONFIG.hop_share, CONFIG.hop_most)


## Flat way of the blow; away from who dealt it when the hit has none.
static func way_of(unit: Node3D, blow: DamageInfo) -> Vector3:
	var way := Vector3(blow.hit_direction.x, 0.0, blow.hit_direction.z)
	if way.length_squared() < 0.0001 and is_instance_valid(blow.source) and blow.source is Node3D:
		way = unit.global_position - (blow.source as Node3D).global_position
		way.y = 0.0
	return way.normalized() if way.length_squared() > 0.0001 else Vector3.ZERO


## Where a body thrown metres along way comes to lie, null when it cannot go.
static func _landing(unit: Enemy, from: Vector3, way: Vector3, metres: float) -> Variant:
	var space := unit.get_world_3d().direct_space_state
	var eye := from + Vector3.UP * FEEL_HEIGHT
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + way * (metres + CLEARANCE), WALLS))
	if not wall.is_empty():
		metres = minf(metres, eye.distance_to(wall.position) - CLEARANCE)
	if metres < LEAST:
		return null
	var over := from + way * metres
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(over + Vector3.UP * STEP_UP, over + Vector3.DOWN * STEP_DOWN, FLOOR))
	return ground.position if not ground.is_empty() else null
