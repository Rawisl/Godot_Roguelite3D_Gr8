class_name GroundTiles
extends MeshInstance3D
## A wide flat floor (a PlaneMesh) that cuts itself into tiles when the level starts. It looks the same: its shader
## goes by the place in the world. Every pixel of a mesh works out every lamp that touches the box of that mesh, so
## one plane under a whole map paid everywhere for each brazier, tower and spell on it, however small its light; a tile
## pays for those that reach it.

## Side of a tile in metres.
@export var tile := 28.0
## Part of the floor cut into tiles, x and z in its own space, where the lamps and the fights are. What lies round it
## stays in long strips, so the far ground costs few draws. Empty cuts all of it.
@export var tiled := Rect2()


func _ready() -> void:
	var plane := mesh as PlaneMesh
	if plane == null:
		return
	var whole := Rect2(-plane.size * 0.5, plane.size)
	var inner := whole.intersection(tiled) if tiled.has_area() else whole
	var columns := _cuts(whole.position.x, whole.end.x, inner.position.x, inner.end.x)
	var rows := _cuts(whole.position.y, whole.end.y, inner.position.y, inner.end.y)
	for i in columns.size() - 1:
		for j in rows.size() - 1:
			_add_tile(Rect2(columns[i], rows[j], columns[i + 1] - columns[i], rows[j + 1] - rows[j]), plane)
	# The whole plane stays for the shadow alone, in one draw: it darkens the foot of what stands on it a little, and
	# without that the picture changes.
	if cast_shadow == SHADOW_CASTING_SETTING_OFF:
		mesh = null
	else:
		cast_shadow = SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Where the floor is cut along one side of it.
func _cuts(from: float, to: float, inner_from: float, inner_to: float) -> PackedFloat32Array:
	var cuts := PackedFloat32Array()
	if inner_from > from:
		cuts.append(from)
	var count := maxi(1, roundi((inner_to - inner_from) / tile))
	for i in count + 1:
		cuts.append(lerpf(inner_from, inner_to, float(i) / count))
	if inner_to < to:
		cuts.append(to)
	return cuts


func _add_tile(area: Rect2, plane: PlaneMesh) -> void:
	var piece := PlaneMesh.new()
	piece.size = area.size
	piece.material = plane.material
	var part := MeshInstance3D.new()
	part.mesh = piece
	part.material_override = material_override
	part.position = Vector3(area.get_center().x, 0.0, area.get_center().y)
	part.layers = layers
	part.cast_shadow = SHADOW_CASTING_SETTING_OFF
	add_child(part)
