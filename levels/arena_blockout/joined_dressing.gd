extends Node3D
## Joins the small still things under it (bushes, loose stones, debris) into one mesh for each material and cell when
## the level starts, so they cost a few draws instead of some for every little heap. They stay single in the scene, to be
## moved about. What has a script, a collision body on its mesh or a look nothing near it shares stays its own node.

## Side of a cell in metres. The camera sees about 25 metres across.
@export var cell_size := 30.0


func _ready() -> void:
	StaticMeshMerger.merge_section(self, [], cell_size)
