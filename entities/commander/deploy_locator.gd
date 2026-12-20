class_name DeployLocator
extends Node
## Where the commander lands after a fall or when it leaves the Town, and whether it stands near
## the Fortress for the repair. Child of the commander.

const LAYER_WORLD := 1
const LAYER_STRUCTURE := 4
## Radius of the sphere used to test whether a landing spot is free of walls and structures.
const LANDING_PROBE_RADIUS := 0.4
## Largest distance a candidate may be pulled onto the navmesh and still count as on it.
const NAV_SNAP_TOLERANCE := 0.5
const FALLBACK_RETURN_ZONE_RADIUS := 5.0

var _commander: CharacterBody3D


func _ready() -> void:
	_commander = get_parent() as CharacterBody3D


func _marker(marker_name: StringName) -> Node3D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child(marker_name, true, false) as Node3D


## True when the commander counts as near the Fortress for the repair: inside the ReturnZone
## (or the Town when it can manage), never in the Hazard Trial room.
## The repair, the HUD and the Fortress panel all ask here; nobody measures the zone on their own.
func is_near_fortress() -> bool:
	if _commander == null or _commander.get(&"is_dead") == true:
		return false
	if _commander.has_method(&"is_in_town") and _commander.is_in_town():
		return _commander.town_state.can_manage()
	var hazard: Node = _commander.get(&"hazard_trial_state")
	if hazard != null and hazard.has_method(&"is_in_room") and hazard.call(&"is_in_room"):
		return false
	return _in_return_zone()


func _in_return_zone() -> bool:
	var zone := _marker(&"ReturnZone")
	if zone == null:
		return false
	var radius := FALLBACK_RETURN_ZONE_RADIUS
	var shape_node := zone.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node != null and shape_node.shape is CylinderShape3D:
		radius = (shape_node.shape as CylinderShape3D).radius * zone.global_transform.basis.get_scale().x
	var offset := _commander.global_position - zone.global_position
	return Vector2(offset.x, offset.z).length() <= radius


## Where a recovery lands: the deploy point itself when free, else the first free spot around it.
func find_deploy_position() -> Vector3:
	var default_point := _default_deploy_point()
	var enemies := _enemy_positions()
	var found: Variant = DeployPointFinder.find(
			default_point, _toward_fortress(default_point), enemies,
			_commander.get_stat(&"deploy_clear_radius", 0.8),
			_commander.get_stat(&"deploy_point_search_radius", 4.0),
			_resolve_candidate)
	return default_point if found == null else found


## The free spot nearest to point within search_radius for a commander to stand on, or null: point itself when
## no wall, structure, spawn zone or living enemy holds it. The height of point is not kept: the caller does.
func find_clear_spot(point: Vector3, search_radius: float) -> Variant:
	return DeployPointFinder.find_near(point, _enemy_positions(), _commander.get_stat(&"deploy_clear_radius", 0.8),
			search_radius, _resolve_candidate)


## Ground positions of the living enemies.
func _enemy_positions() -> PackedVector3Array:
	var enemies := PackedVector3Array()
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy is Node3D and not ("is_dead" in enemy and enemy.is_dead):
			enemies.append((enemy as Node3D).global_position)
	return enemies


func _default_deploy_point() -> Vector3:
	var marker := _marker(&"DeployPoint")
	return marker.global_position if marker != null else _commander._spawn_position


func _toward_fortress(origin: Vector3) -> Vector3:
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	if fortress != null:
		return fortress.global_position
	return origin + Vector3.RIGHT


## Snaps a raw candidate onto the navmesh and rejects it inside the spawn zone or a collider.
func _resolve_candidate(candidate: Vector3) -> Variant:
	var point := candidate
	var map := _commander.get_world_3d().navigation_map
	if not NavigationServer3D.map_get_regions(map).is_empty():
		var on_nav := NavigationServer3D.map_get_closest_point(map, candidate)
		if Vector2(on_nav.x - candidate.x, on_nav.z - candidate.z).length() > NAV_SNAP_TOLERANCE:
			return null
		point = on_nav
	for zone in get_tree().get_nodes_in_group(&"spawn_zone"):
		if _inside_box_area(zone as Area3D, point):
			return null
	if _touches_solid(point):
		return null
	return point


func _inside_box_area(area: Area3D, point: Vector3) -> bool:
	if area == null:
		return false
	var shape_node := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null or not (shape_node.shape is BoxShape3D):
		return false
	var local := shape_node.to_local(point)
	var half := (shape_node.shape as BoxShape3D).size * 0.5
	return absf(local.x) <= half.x and absf(local.z) <= half.z


func _touches_solid(point: Vector3) -> bool:
	var probe := SphereShape3D.new()
	probe.radius = LANDING_PROBE_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * (LANDING_PROBE_RADIUS + 0.5))
	query.collision_mask = (1 << (LAYER_WORLD - 1)) | (1 << (LAYER_STRUCTURE - 1))
	var excluded: Array[RID] = [_commander.get_rid()]
	query.exclude = excluded
	return not _commander.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
