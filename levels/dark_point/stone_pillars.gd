class_name StonePillars
extends Node3D
## The stone pillars of the dark point: brings one down when a blow is strong enough for it. Its body goes, so nothing is
## stopped by it or safe behind it any more, the model falls over the way of the blow and a stump stays. The navmesh keeps
## its hole, so units still walk round the stump.
## The models are drawn by the KitPieces under this node, many in one call; a fallen one is taken out of its call.

const FIELD := &"stone_pillars"
## The bodies: cylinders among the rocks of the level.
const GROUP := &"stone_pillar"
const PillarFall := preload("res://levels/dark_point/pillar_fall.gd")
## How far a model may stand from the middle of its body.
const SAME_PLACE := 0.6
## Share of a pillar's width that hides somebody behind it.
const HIDES := 0.95

## What is left standing, a model of the kit, and its size.
@export var stump_piece: StringName = &"ENV_09_Low_Pillar"
@export var stump_size: float = 0.8

## Fallen bodies, each with [pieces, index, stump].
var _fallen: Dictionary[CollisionShape3D, Array] = {}


func _ready() -> void:
	add_to_group(FIELD)


static func find(tree: SceneTree) -> StonePillars:
	return tree.get_first_node_in_group(FIELD) as StonePillars


static func radius_of(pillar: Node3D) -> float:
	var shape := (pillar as CollisionShape3D).shape as CylinderShape3D if pillar is CollisionShape3D else null
	return shape.radius if shape != null else 1.0


## The standing pillars a blow touches, the nearest to where it starts first.
static func struck_by(tree: SceneTree, area: DemonArea) -> Array[Node3D]:
	var struck: Array[Node3D] = []
	for node in tree.get_nodes_in_group(GROUP):
		var pillar := node as Node3D
		if pillar != null and area.touches(pillar.global_position, radius_of(pillar)):
			struck.append(pillar)
	struck.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return area.origin.distance_squared_to(a.global_position) < area.origin.distance_squared_to(b.global_position))
	return struck


## The standing pillar between two places, the nearest to the second; null when there is none.
static func between(tree: SceneTree, from: Vector3, to: Vector3) -> Node3D:
	var start := Vector2(from.x, from.z)
	var end := Vector2(to.x, to.z)
	var best: Node3D = null
	var least := INF
	for node in tree.get_nodes_in_group(GROUP):
		var pillar := node as Node3D
		if pillar == null:
			continue
		var at := Vector2(pillar.global_position.x, pillar.global_position.z)
		var on_way := Geometry2D.get_closest_point_to_segment(at, start, end)
		if on_way.distance_to(at) <= radius_of(pillar) * HIDES and at.distance_to(end) < least:
			best = pillar
			least = at.distance_to(end)
	return best


func stands(pillar: Node3D) -> bool:
	return is_instance_valid(pillar) and pillar.is_in_group(GROUP)


## Brings a pillar down along the way of the blow. False when it lies already.
func topple(pillar: Node3D, way: Vector3, look: DemonFxLook) -> bool:
	var body := pillar as CollisionShape3D
	if not stands(body):
		return false
	body.remove_from_group(GROUP)
	# It may be a blow in the middle of a physics step.
	body.set_deferred(&"disabled", true)
	var pieces: KitPieces
	var index := -1
	for child in get_children():
		pieces = child as KitPieces
		index = _index_at(pieces, body.global_position)
		if index >= 0:
			break
	if index < 0:
		_fallen[body] = [null, -1, null]
		return true
	var place := pieces.global_transform * pieces.place(index)
	pieces.multimesh.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 5.0))
	var stump := MeshInstance3D.new()
	stump.name = "Stump"
	stump.mesh = KitPieces.mesh_of(stump_piece)
	stump.material_override = pieces.material
	add_child(stump)
	stump.global_transform = Transform3D(place.basis.scaled(Vector3.ONE * stump_size), place.origin)
	var fall := PillarFall.new()
	get_parent().add_child(fall)
	fall.start(pieces.multimesh.mesh, pieces.material, place, way, look)
	_fallen[body] = [pieces, index, stump]
	return true


## Stands all of them up again.
func restore() -> void:
	for body: CollisionShape3D in _fallen:
		body.add_to_group(GROUP)
		body.set_deferred(&"disabled", false)
		var facts: Array = _fallen[body]
		var pieces := facts[0] as KitPieces
		if pieces == null:
			continue
		pieces.multimesh.set_instance_transform(facts[1], pieces.place(facts[1]))
		(facts[2] as Node).queue_free()
	_fallen.clear()


func _index_at(pieces: KitPieces, point: Vector3) -> int:
	if pieces == null or pieces.multimesh == null:
		return -1
	for i in pieces.multimesh.instance_count:
		var way := pieces.to_global(pieces.place(i).origin) - point
		if Vector2(way.x, way.z).length() <= SAME_PLACE:
			return i
	return -1
