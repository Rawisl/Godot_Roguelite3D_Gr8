class_name RangeRing
extends MeshInstance3D
## Flat ring at a tower's attack range, drawn over walls. With a tower scene it also shows a
## translucent ghost of that tower on the slot: white when the build is allowed, red when it would
## seal the path. The ghost keeps the meshes only; no script, collision or animation runs from it.

const RING_MATERIAL := preload("res://art/materials/range_ring.tres")
const GHOST_MATERIAL := preload("res://art/materials/range_ring_ghost.tres")

@export var color: Color = Color(1, 1, 1, 0.6)
## Shown when a build would seal the path (ghost preview in the forbidden colour). Palette `danger`.
@export var blocked_color: Color = Color("#FF2D2D", 0.6)
## Palette `build_ring` (#FFFFFF 60% alpha) for the ghost of an allowed build, and `danger` when blocked.
@export var ghost_color: Color = Color(1, 1, 1, 0.4)
@export var ghost_blocked_color: Color = Color("#FF2D2D", 0.45)
@export var width: float = 0.12

## Palette `min_range_zone` and `min_range_edge`: the disc and rim of the zone a tower cannot hit.
const ZONE_MATERIAL := preload("res://art/materials/min_range_zone.tres")
const EDGE_MATERIAL := preload("res://art/materials/min_range_edge.tres")

var _ghost: Node3D = null
var _dead_disc: MeshInstance3D = null
var _dead_edge: MeshInstance3D = null

func _ready() -> void:
	visible = false
	mesh = TorusMesh.new()
	var mat := RING_MATERIAL.duplicate() as StandardMaterial3D
	mat.albedo_color = color
	material_override = mat
	_dead_disc = _make_dead_part(CylinderMesh.new(), ZONE_MATERIAL)
	_dead_edge = _make_dead_part(TorusMesh.new(), EDGE_MATERIAL)

## A radius of 0 or less hides the ring itself and still shows the ghost. A min_radius above 0 and
## below the radius also draws the dead zone inside: the disc and rim where the tower cannot hit.
func show_at(pos: Vector3, radius: float, blocked: bool = false, tower_scene: PackedScene = null, min_radius: float = 0.0) -> void:
	visible = radius > 0.0
	if visible:
		var torus := mesh as TorusMesh
		torus.outer_radius = radius
		torus.inner_radius = clampf(radius - width, 0.01, radius)
		(material_override as StandardMaterial3D).albedo_color = blocked_color if blocked else color
		global_position = pos + Vector3.UP * 0.05
		scale = Vector3(1.0, 0.05, 1.0)
	_show_dead_zone(min_radius if visible else 0.0, radius)
	_show_ghost(pos, blocked, tower_scene)

func hide_ring() -> void:
	visible = false
	_show_dead_zone(0.0, 0.0)
	_clear_ghost()

func _make_dead_part(part_mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = part_mesh
	node.material_override = material
	node.visible = false
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _show_dead_zone(min_radius: float, radius: float) -> void:
	var on := min_radius > 0.0 and min_radius < radius
	_dead_disc.visible = on
	_dead_edge.visible = on
	if not on:
		return
	var disc := _dead_disc.mesh as CylinderMesh
	disc.top_radius = min_radius
	disc.bottom_radius = min_radius
	disc.height = 1.0
	disc.rings = 1
	var edge := _dead_edge.mesh as TorusMesh
	edge.outer_radius = min_radius
	edge.inner_radius = clampf(min_radius - width, 0.01, min_radius)

func _show_ghost(pos: Vector3, blocked: bool, tower_scene: PackedScene) -> void:
	_clear_ghost()
	if tower_scene == null or get_parent() == null:
		return
	var ghost := tower_scene.instantiate() as Node3D
	if ghost == null:
		return
	# A level may show its towers differently: it dresses the ghost while its scripts are still on.
	get_tree().call_group(&"tower_preview_dresser", &"dress_tower_preview", ghost)
	_strip_logic(ghost)
	var mat := GHOST_MATERIAL.duplicate() as StandardMaterial3D
	mat.albedo_color = ghost_blocked_color if blocked else ghost_color
	for node in ghost.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = mat
	get_parent().add_child(ghost)
	ghost.global_position = pos
	_ghost = ghost

func _clear_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null

## Removes everything that would act on its own: scripts, collisions, avoidance obstacles and autoplay.
func _strip_logic(root: Node3D) -> void:
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	for node in nodes:
		node.set_script(null)
		if node is CollisionObject3D:
			(node as CollisionObject3D).collision_layer = 0
			(node as CollisionObject3D).collision_mask = 0
		if node is NavigationObstacle3D:
			(node as NavigationObstacle3D).avoidance_enabled = false
		if node is AnimationPlayer:
			(node as AnimationPlayer).autoplay = ""
	root.process_mode = Node.PROCESS_MODE_DISABLED
