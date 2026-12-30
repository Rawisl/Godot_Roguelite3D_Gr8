class_name AllyStall
extends Node3D
## The small stall of the fortress quarter where the allies of the run gain their levels: the same scene on every map,
## named by TownArea.ally_stall. Its front looks along +Z, with the spot it is used from before it.

## Over the canopy in place of its own colours, for a map with other ones. Empty keeps them.
@export var canopy_material: Material

@onready var _spot: Marker3D = %Spot
@onready var _shape: CollisionShape3D = %Shape


func _ready() -> void:
	if canopy_material != null:
		models()[0].material_override = canopy_material


## Where the commander stands to use it.
func spot() -> Marker3D:
	return _spot


## What the commander and the people of the quarter walk round.
func shape() -> CollisionShape3D:
	return _shape


## What a click opens it by, the canopy its beacon floats over first.
func models() -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	found.assign(find_children("*", "MeshInstance3D", true, false))
	return found
