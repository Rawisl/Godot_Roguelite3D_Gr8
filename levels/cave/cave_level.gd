extends Node3D
## Runs the game on the underground map. The level follows the arena level's contract (spawn zones,
## lane curves, markers, town area, Fortress, wall slots, two navmeshes), so the run's own systems
## work here unchanged. Scenery and camp are built in code; this adds the floors, the edges, the
## Fortress's gate and damage effects. Waves come from the demon gate and the broods it drops.

const Kit := preload("res://levels/cave/cave_kit.gd")
const SceneryScript := preload("res://levels/cave/cave_scenery.gd")
const CampScript := preload("res://levels/cave/cave_camp.gd")
const Turrets := preload("res://levels/cave/cave_turrets.gd")
const BroodDirector := preload("res://levels/cave/brood_director.gd")
## How far in from the rock's edge the invisible walls stand.
const EDGE_INSET := 1.2
## Smoke and fire on the cave's own wall, as [damage stage, place in the wall model's space, size]:
## on the broken stretches and the corners of the platforms, never in the air above them.
const SMOKE_SPOTS := [
	[1, Vector3(0.3, 0.6, -13.0), 0.9],
	[1, Vector3(0.3, 0.6, 14.0), 0.8],
]
const FIRE_SPOTS := [
	[2, Vector3(0.4, 0.6, -13.0), 1.0],
	[2, Vector3(0.5, 0.5, 14.0), 1.1],
	[2, Vector3(0.5, 0.5, -18.5), 1.0],
	[2, Vector3(-2.4, 3.9, -10.9), 0.9],
	[3, Vector3(1.4, 0.4, -18.0), 1.3],
	[3, Vector3(0.5, 0.5, 19.0), 1.3],
	[3, Vector3(0.4, 0.5, -22.3), 1.1],
	[3, Vector3(-2.4, 6.2, -6.1), 1.2],
	[3, Vector3(-2.4, 6.2, 6.1), 1.2],
	[3, Vector3(0.2, 0.3, 3.0), 0.9],
]
## Where the enemies' floor stops, just inside the wall: they never get behind it.
const NAV_WEST := -17.4

@onready var _arena: Node3D = $Arena
@onready var _scenery: Node3D = %Scenery
@onready var _camp: Node3D = %Camp


func _ready() -> void:
	add_to_group(&"tower_preview_dresser")
	_scenery.build()
	_camp.with_keeper = false
	_camp.build()
	Kit.paint_glows([_scenery, _camp])
	_floors()
	_man_the_camp()
	# The fortress entity keeps its hit box but the camp's wall is what you see.
	(%Fortress.get_node(^"Model") as Node3D).visible = false
	# Named as the arena's: the defeat and victory films look the Fortress up by this name.
	var model: Node3D = _camp.fortress_model
	model.name = "Fortress"
	model.reparent(_arena)
	model.add_to_group(&"fortress_model")
	var damage := FortressDamageFx.new()
	damage.name = "FortressDamageFx"
	_dress_damage(damage)
	_arena.add_child(damage)
	damage.setup(model)
	var slots: Array[Vector3] = _camp.slots()
	for i in slots.size():
		(%Slots.get_node("W%d" % (i + 1)) as Node3D).global_position = slots[i] + Vector3.UP * 0.06
	# Only the top of a tower is built here: the platform is the rest of it.
	for slot: Node in %Slots.find_children("*", "Slot", true, false):
		var anchor := (slot as Slot).anchor
		anchor.child_entered_tree.connect(_on_tower_placed, CONNECT_DEFERRED)
	_add_director()
	# The Hazard Trial room sits outside the cavern; hide the cavern while it is in use.
	EventBus.hazard_trial_entered.connect(func(_wave: int, _types: Array) -> void: _arena.visible = false)
	EventBus.hazard_trial_exited.connect(func(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void: _arena.visible = true)


# What another underground level changes.

## The walkable ground's edge, as (x, z).
func _outline() -> Array[Vector2]:
	return SceneryScript.OUTLINE


## Ground inside the edge that no enemy walks on.
func _holes() -> Array[PackedVector2Array]:
	return []


## What the wall sheds and where it burns. Set before the effects are built.
func _dress_damage(damage: FortressDamageFx) -> void:
	damage.timber = true
	damage.smoke_spots = SMOKE_SPOTS
	damage.fire_spots = FIRE_SPOTS
	# Past the rubble footing, or the fallen blocks lie hidden inside it.
	damage.block_reach = Vector2(1.6, 3.4)


## Height of the invisible walls along the edge. The chase camera stops at them too.
func _edge_height() -> float:
	return 6.0


func _add_director() -> void:
	var broods := BroodDirector.new()
	broods.name = "BroodDirector"
	add_child(broods)


## Puts the camp's people in the town. What the commander bumps into in the camp is built in code, so
## its boxes are copied to where the people's walking (TownPaths) and the sack look for obstacles.
func _man_the_camp() -> void:
	var area := $TownArea as TownArea
	var solid := Node3D.new()
	solid.name = "Obstacles"
	area.add_child(solid)
	for found: Node in _camp.find_children("*", "CollisionShape3D", true, false):
		var shape := found as CollisionShape3D
		var copy := CollisionShape3D.new()
		copy.shape = shape.shape
		solid.add_child(copy)
		copy.global_transform = shape.global_transform
	var folk := CaveFolk.new()
	folk.name = "Townsfolk"
	area.add_child(folk)


## The hover preview of a tower is cut down like the tower it stands for.
func dress_tower_preview(ghost: Node3D) -> void:
	_on_tower_placed(ghost)


func _on_tower_placed(tower: Node) -> void:
	for model in tower.find_children("*", "Node3D", true, false):
		if model is TurretTowerModel:
			Turrets.strip(model)


func _floors() -> void:
	# Under everything, for the commander; the edge walls keep it on the rock.
	var ground := StaticBody3D.new()
	ground.collision_mask = 0
	var box := BoxShape3D.new()
	box.size = Vector3(112.0, 1.0, 64.0)
	_add_shape(ground, box, Vector3(-3.0, -0.5, 0.0))
	add_child(ground)

	var rim: PackedVector2Array = Geometry2D.offset_polygon(PackedVector2Array(_outline()), -EDGE_INSET)[0]
	var edges := StaticBody3D.new()
	edges.collision_mask = 0
	for i in rim.size():
		var from := rim[i]
		var to := rim[(i + 1) % rim.size()]
		var wall := BoxShape3D.new()
		wall.size = Vector3(from.distance_to(to) + 0.4, _edge_height(), 0.4)
		var middle := (from + to) * 0.5
		var shape := _add_shape(edges, wall, Vector3(middle.x, _edge_height() * 0.5, middle.y))
		shape.rotation.y = -(to - from).angle()
	add_child(edges)

	# The navmesh's floor: the rock from the wall to the demon gate. Part of the bake's source.
	var east := PackedVector2Array([Vector2(NAV_WEST, -40.0), Vector2(60.0, -40.0), Vector2(60.0, 40.0),
			Vector2(NAV_WEST, 40.0)])
	var field: PackedVector2Array = Geometry2D.intersect_polygons(rim, east)[0]
	var faces := PackedVector3Array()
	for piece: PackedVector2Array in _cut_holes(field):
		var indices := Geometry2D.triangulate_polygon(piece)
		for i in range(0, indices.size(), 3):
			var a := piece[indices[i]]
			var b := piece[indices[i + 1]]
			var c := piece[indices[i + 2]]
			# Wound clockwise seen from above, so the face looks up.
			if (b - a).cross(c - a) < 0.0:
				var swap := b
				b = c
				c = swap
			for point: Vector2 in [a, b, c]:
				faces.append(Vector3(point.x, 0.0, point.y))
	var mesh := ConcavePolygonShape3D.new()
	mesh.set_faces(faces)
	var floor_body := StaticBody3D.new()
	floor_body.name = "NavFloor"
	floor_body.collision_mask = 0
	_add_shape(floor_body, mesh, Vector3.ZERO)
	%Geometry.add_child(floor_body)


## The floor in pieces with the holes taken out. A polygon cannot be triangulated with a hole inside
## it, so each piece is first halved through the hole's middle.
func _cut_holes(field: PackedVector2Array) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = [field]
	for hole in _holes():
		var middle := 0.0
		for point in hole:
			middle += point.x / hole.size()
		var next: Array[PackedVector2Array] = []
		for piece in pieces:
			for side: float in [-200.0, 200.0]:
				var half := PackedVector2Array([Vector2(middle, -100.0), Vector2(middle + side, -100.0),
						Vector2(middle + side, 100.0), Vector2(middle, 100.0)])
				for part in Geometry2D.intersect_polygons(piece, half):
					next.append_array(Geometry2D.clip_polygons(part, hole))
		pieces = next
	return pieces


func _add_shape(body: StaticBody3D, shape: Shape3D, at: Vector3) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = at
	body.add_child(node)
	return node
