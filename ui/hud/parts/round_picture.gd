class_name RoundPicture
extends Control
## A picture cut to a disc. The disc is a shape with the picture on it, so it takes one draw call; a parent that clips
## its children would draw them on a layer of its own first, every frame, which a phone pays for dearly.

@export var texture: Texture2D:
	set(value):
		if value == texture:
			return
		texture = value
		queue_redraw()
@export var corners := 64


func _draw() -> void:
	if texture == null:
		return
	var uvs := PackedVector2Array()
	for i in corners:
		uvs.append(Vector2(0.5, 0.5) + Vector2.from_angle(TAU * i / corners) * 0.5)
	draw_colored_polygon(SkillRound.circle_points(size, 0.0, corners), Color.WHITE, uvs, texture)
