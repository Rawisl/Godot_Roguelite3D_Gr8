@tool
class_name BossWheelPointer
extends Control
## The iron tongue over the strip of the boss wheel: it hangs from a nail and its tip shows the card the
## wheel stops on. The cards push it aside as they pass (the wheel turns it round its nail).

@export var metal := Color("d9a441"):
	set(value):
		metal = value
		queue_redraw()
@export var ink := Color("140b06")
@export var nail := Color("a39a90")
## From the top of the control to the nail it turns on.
@export var nail_y := 18.0


func _ready() -> void:
	pivot_offset = Vector2(size.x * 0.5, nail_y)


func _draw() -> void:
	var middle := size.x * 0.5
	var half := size.x * 0.5 - 3.0
	var tongue := PackedVector2Array([Vector2(middle - half * 0.72, 3.0), Vector2(middle + half * 0.72, 3.0),
			Vector2(middle + half, nail_y), Vector2(middle + half * 0.62, size.y * 0.58), Vector2(middle, size.y - 3.0),
			Vector2(middle - half * 0.62, size.y * 0.58), Vector2(middle - half, nail_y)])
	var mesh := WoodMesh.new(get_canvas_item())
	var shadow := Transform2D(0.0, Vector2(3.0, 5.0)) * tongue
	mesh.fill(shadow, Color(0.0, 0.0, 0.0, 0.45))
	mesh.outline(tongue, 6.0, ink)
	mesh.shaded(tongue, metal.lightened(0.1), metal.darkened(0.45))
	# The ridge of the blade catches the light on its left side only.
	mesh.shaded(PackedVector2Array([tongue[0], Vector2(middle, 3.0), tongue[4], tongue[5], tongue[6]]),
			Color(1.0, 0.95, 0.8, 0.3), Color(1.0, 0.95, 0.8, 0.06))
	mesh.flush()
	ChestPlate.draw_rivet(get_canvas_item(), Vector2(middle, nail_y), 7.0, nail)
