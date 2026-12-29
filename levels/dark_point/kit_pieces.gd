@tool
class_name KitPieces
extends MultiMeshInstance3D
## Draws one model of the dark point kit wherever it stands on the map, all in one draw call. No collision: the bodies
## of the level carry that.
## The pieces are laid out again each time the scene opens, in the editor too, and never saved with it: a saved MultiMesh
## makes the engine complain whenever the scene is loaded over itself.

const KIT := preload("res://contents/assets/environment/dark_point/dark_point_kit.glb")
const MATERIAL := preload("res://art/materials/dark_point_stone.tres")
## Numbers that say where one piece stands: its basis row by row, then its origin.
const STRIDE := 12

## The file the model is in.
@export var kit: PackedScene = KIT
## What it is drawn with.
@export var material: Material = MATERIAL
## Name of the model in the kit.
@export var piece: StringName
@export var places: PackedFloat32Array
## How bright and of what tone each piece stands; none leaves them as they were modelled.
@export var tints: PackedColorArray
## Metres it drifts up and down, and the seconds one round of it takes.
@export var drift: float = 0.0
@export var drift_time: float = 5.0

var _drifted := 0.0


## The mesh of a model of a kit, null when there is none of that name.
static func mesh_of(called: StringName, from: PackedScene = KIT) -> Mesh:
	var kit := from.get_state()
	for i in kit.get_node_count():
		if kit.get_node_name(i) != called:
			continue
		for k in kit.get_node_property_count(i):
			if kit.get_node_property_name(i, k) == &"mesh":
				return kit.get_node_property_value(i, k) as Mesh
	push_error("The dark point kit has no model named %s" % called)
	return null


func _validate_property(property: Dictionary) -> void:
	if property.name == "multimesh" or property.name == "material_override":
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _ready() -> void:
	material_override = material
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.use_colors = not tints.is_empty()
	pieces.mesh = mesh_of(piece, kit)
	pieces.instance_count = floori(places.size() / float(STRIDE))
	for i in pieces.instance_count:
		pieces.set_instance_transform(i, place(i))
		if pieces.use_colors:
			pieces.set_instance_color(i, tints[i])
	multimesh = pieces
	set_process(drift > 0.0 and not Engine.is_editor_hint() and GameState.get_setting(&"reduced_motion", false) != true)


func _process(delta: float) -> void:
	_drifted = fmod(_drifted + delta / drift_time, 1.0)
	position.y = sin(_drifted * TAU) * drift


## The box round all the pieces, in the space of this node. get_aabb() asks the renderer for it, and there is none on a
## headless run.
func box() -> AABB:
	var whole := AABB()
	for i in multimesh.instance_count:
		var one := place(i) * multimesh.mesh.get_aabb()
		whole = one if i == 0 else whole.merge(one)
	return whole


func place(i: int) -> Transform3D:
	var n := places.slice(i * STRIDE, (i + 1) * STRIDE)
	return Transform3D(Basis(Vector3(n[0], n[3], n[6]), Vector3(n[1], n[4], n[7]), Vector3(n[2], n[5], n[8])), Vector3(n[9], n[10], n[11]))
